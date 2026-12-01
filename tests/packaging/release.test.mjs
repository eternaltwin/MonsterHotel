import assert from 'node:assert/strict';
import { cp, mkdir, mkdtemp, readFile, readdir, rm, stat, writeFile } from 'node:fs/promises';
import { createRequire, syncBuiltinESMExports } from 'node:module';
import net from 'node:net';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { test } from 'node:test';
import { setTimeout as delay } from 'node:timers/promises';
import { promisify } from 'node:util';

const require = createRequire(import.meta.url);
const child = require('node:child_process');
const execFile = promisify(child.execFile);
const windows = process.platform === 'win32';
if (windows) {
  const spawn = child.spawn;
  child.spawn = (file, args, options = {}) => spawn(file, args, { ...options, windowsHide: true });
  require('node:os').userInfo = () => ({ uid: -1 });
  syncBuiltinESMExports();
}

async function freePort() {
  const socket = net.createServer();
  await new Promise((ready, reject) => socket.once('error', reject).listen(0, '127.0.0.1', ready));
  const { port } = socket.address();
  await new Promise(ready => socket.close(ready));
  return port;
}

test('the release build preserves files added manually to public', async t => {
  const path = 'public/release-test-manual.txt';
  await writeFile(path, 'keep this file', { flag: 'wx' });
  t.after(() => rm(path));
  await assert.rejects(
    execFile(process.execPath, ['tools/build.mjs']),
    /Move the untracked release entry public\/release-test-manual.txt/
  );
  assert.equal(await readFile(path, 'utf8'), 'keep this file');
});

test('a release starts from public and dist with only production dependencies', { timeout: 120000 }, async t => {
  assert.deepEqual((await readdir('public')).sort(), ['audio', 'game.js', 'index.html', 'online.css', 'online.js', 'res.pak']);
  const release = await mkdtemp(join(tmpdir(), 'monster-hotel-release-'));
  t.after(() => rm(release, { recursive: true, force: true, maxRetries: 5, retryDelay: 150 }));
  await cp('public', join(release, 'public'), { recursive: true });
  await cp('dist', join(release, 'dist'), { recursive: true });
  await cp('package.json', join(release, 'package.json'));
  const manifest = JSON.parse(await readFile(join(release, 'package.json'), 'utf8'));
  const [node, ...startArgs] = manifest.scripts.start.split(' ');
  assert.equal(node, 'node');
  const lock = JSON.parse(await readFile('package-lock.json', 'utf8'));
  for (const [path, metadata] of Object.entries(lock.packages)) {
    if (!path || metadata.dev) continue;
    const target = join(release, path);
    await mkdir(dirname(target), { recursive: true });
    try {
      await cp(path, target, { recursive: true });
    } catch (error) {
      if (!metadata.optional || error.code !== 'ENOENT') throw error;
    }
  }

  const { default: EmbeddedPostgres } = await import('embedded-postgres');
  const dbPort = await freePort();
  const databaseDir = join(release, 'db-test');
  const cluster = new EmbeddedPostgres({
    databaseDir, user: 'monster', password: 'local-test-only', port: dbPort,
    persistent: true, createPostgresUser: false, initdbFlags: ['--encoding=UTF8'],
    postgresFlags: ['-h', '127.0.0.1'], onLog: () => {}, onError: () => {}
  });
  await cluster.initialise();
  await cluster.start();

  async function startRuntime(t, publicOrigin) {
    const port = await freePort();
    const local = `http://127.0.0.1:${port}`;
    const origin = publicOrigin ?? local;
    const runtime = child.spawn(process.execPath, startArgs, {
      cwd: release, stdio: ['ignore', 'pipe', 'pipe'],
      env: { ...process.env, NODE_ENV: publicOrigin ? 'production' : 'development', MH_HOST: '127.0.0.1', MH_PORT: String(port),
        MH_ORIGIN: origin, DATABASE_URL: `postgres://monster:local-test-only@127.0.0.1:${dbPort}/postgres` }
    });
    const exited = new Promise(ready => runtime.once('close', ready));
    t.after(async () => {
      runtime.kill();
      await exited;
    });
    let output = '';
    runtime.on('error', error => { output += String(error); });
    for (const stream of [runtime.stdout, runtime.stderr]) stream.on('data', chunk => output += chunk);
    let health;
    for (let attempt = 0; attempt < 100; attempt++) {
      if (runtime.exitCode !== null) break;
      try { health = await fetch(`${local}/api/health`); break; } catch { await delay(100); }
    }
    assert.equal(health?.status, 200, output);
    assert.deepEqual(await health.json(), { ok: true, contractVersion: 1, dataVersion: 44 });
    return { local, origin };
  }

  try {
    await t.test('concurrent deployment migrations apply the schema once', async () => {
      const [node, ...args] = manifest.scripts['katal:migrate'].split(' ');
      assert.equal(node, 'node');
      const env = { ...process.env, DATABASE_URL: `postgres://monster:local-test-only@127.0.0.1:${dbPort}/postgres` };
      delete env.MH_ORIGIN;
      const run = () => execFile(process.execPath, args, { cwd: release, env, timeout: 15000 });
      const results = await Promise.all([run(), run()]);
      assert.deepEqual(results.map(result => result.stdout.trim()).sort(), ['Applied migrations: 2', 'Database schema is up to date']);
    });

    await t.test('the HTTPS origin enables Secure cookies and all release assets are served', async t => {
      const { local, origin } = await startRuntime(t, 'https://monster-hotel.example');
      for (const path of ['/', '/game.js', '/online.css', '/online.js', '/res.pak', '/audio/ambiant.wav']) {
        const response = await fetch(local + path);
        assert.equal(response.status, 200, path);
        const asset = path === '/' ? '/index.html' : path;
        assert.equal((await response.arrayBuffer()).byteLength, (await stat('public' + asset)).size, asset);
      }
      const registration = await fetch(local + '/api/auth/register', {
        method: 'POST', headers: { origin, 'content-type': 'application/json' },
        body: JSON.stringify({ name: 'ReleaseSmoke', password: 'production-smoke-password' })
      });
      assert.equal(registration.status, 200);
      const cookie = registration.headers.get('set-cookie');
      assert.match(cookie, /; Secure/);
      const hotel = await fetch(local + '/api/hotel', { headers: { cookie: cookie.split(';')[0] } });
      assert.equal(hotel.status, 200);
      const snapshot = await hotel.json();
      assert.equal(snapshot.state.lastRealTime, snapshot.serverTime);
      assert.ok(Array.isArray(snapshot.state.rooms));
    });

    await t.test('Chromium opens a connected hotel without webtest hooks', async t => {
      const { local } = await startRuntime(t);
      process.env.PLAYWRIGHT_BROWSERS_PATH ||= resolve('.tools/playwright');
      const { chromium } = await import('playwright');
      const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader'] });
      t.after(() => browser.close());
      const page = await browser.newPage({ locale: 'fr-FR' });
      const errors = [];
      page.on('pageerror', error => errors.push(error.message));
      const document = await page.goto(local);
      assert.equal(document.status(), 200);
      await page.locator('[name=name]').fill('ReleaseBrowser');
      await page.locator('[name=password]').fill('production-smoke-password');
      const [registration, hotel] = await Promise.all([
        page.waitForResponse(local + '/api/auth/register'),
        page.waitForResponse(local + '/api/hotel'),
        page.getByRole('button', { name: 'Créer un compte' }).click()
      ]);
      assert.equal(registration.status(), 200);
      assert.equal((await registration.json()).player.name, 'ReleaseBrowser');
      assert.equal(hotel.status(), 200);
      await page.waitForFunction(() => {
        const info = window.MonsterHotel?.info();
        return info?.online && info.level >= 0 && !info.playing;
      }, null, { timeout: 60000 });
      const hooks = await page.evaluate(() => ['command', 'snapshot', 'geometry', 'introGeometry', 'frameHotel']
        .filter(name => name in window.MonsterHotel));
      assert.deepEqual(hooks, []);
      assert.deepEqual(errors, []);
    });
  } finally {
    if (windows) {
      const ctl = resolve('node_modules/@embedded-postgres/windows-x64/native/bin/pg_ctl.exe');
      await execFile(ctl, ['stop', '-D', databaseDir, '-m', 'fast', '-w'], { windowsHide: true });
    } else {
      await cluster.stop();
    }
  }
});
