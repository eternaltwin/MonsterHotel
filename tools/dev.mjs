import { mkdir, mkdtemp, access } from 'node:fs/promises';
import { resolve, join } from 'node:path';
import { createRequire, syncBuiltinESMExports } from 'node:module';
import { fileURLToPath } from 'node:url';
import net from 'node:net';
const root = fileURLToPath(new URL('..', import.meta.url));
const require = createRequire(import.meta.url);
const child = require('node:child_process');
const os = require('node:os');
if (process.platform === 'win32') {
  const spawn = child.spawn;
  child.spawn = (file, args, options = {}) => spawn(file, args, { ...options, windowsHide: true });
  // embedded-postgres only checks uid; Windows has no Unix account uid.
  os.userInfo = () => ({ uid: -1 });
  syncBuiltinESMExports();
}
const { default: EmbeddedPostgres } = await import('embedded-postgres');
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
async function freePort() {
  const socket = net.createServer();
  await new Promise((resolve, reject) => socket.once('error', reject).listen(0, '127.0.0.1', resolve));
  const port = socket.address().port;
  await new Promise(resolve => socket.close(resolve));
  return port;
}
function childExit(process) {
  return process.exitCode !== null || process.signalCode !== null ? Promise.resolve() : new Promise(resolve => process.once('exit', resolve));
}
export async function startDev({ temporary = false, port, pgPort, databaseDir, quiet = false } = {}) {
  await mkdir(join(root, 'out', 'web-tests'), { recursive: true });
  const dir = databaseDir ? resolve(databaseDir) : temporary
    ? await mkdtemp(join(root, 'out', 'web-tests', 'pg-')) : join(root, 'out', 'dev-postgres');
  const dbPort = pgPort || (temporary ? await freePort() : Number(process.env.MH_PG_PORT || 55432));
  const webPort = port || (temporary ? await freePort() : Number(process.env.MH_PORT || 3000));
  const origin = `http://127.0.0.1:${webPort}`;
  const cluster = new EmbeddedPostgres({ databaseDir: dir, user: 'monster', password: 'local-dev-only', port: dbPort,
    persistent: true, createPostgresUser: false, initdbFlags: ['--encoding=UTF8'], postgresFlags: ['-h', '127.0.0.1'],
    onLog: quiet ? () => {} : message => process.stdout.write(String(message)),
    onError: message => process.stderr.write(String(message)) });
  if (process.platform === 'win32') cluster.stop = async function () {
    if (!this.process) return;
    const exited = childExit(this.process);
    const executable = join(root, 'node_modules', '@embedded-postgres', 'windows-x64', 'native', 'bin', 'pg_ctl.exe');
    const control = child.spawn(executable, ['stop', '-D', dir, '-m', 'fast', '-w'], { stdio: 'ignore', windowsHide: true });
    await new Promise((resolve, reject) => { control.once('error', reject); control.once('exit', code => code === 0 ? resolve() : reject(new Error(`pg_ctl stop failed: ${code}`))); });
    await exited;
    this.process = undefined;
  };
  let runtime, started = false, stopped = false, output = '';
  async function stop() {
    if (stopped) return;
    stopped = true;
    if (runtime) { const exited = childExit(runtime); runtime.kill(); await exited; }
    if (started) await cluster.stop();
  }
  try {
    try { await access(join(dir, 'PG_VERSION')); } catch { await cluster.initialise(); }
    await cluster.start(); started = true;
    runtime = child.spawn(process.execPath, ['backend/main.mjs'], { cwd: root, windowsHide: true, stdio: ['ignore', 'pipe', 'pipe'], env: {
      ...process.env, DATABASE_URL: `postgres://monster:local-dev-only@127.0.0.1:${dbPort}/postgres`, MH_ORIGIN: origin, MH_HOST: '127.0.0.1', MH_PORT: String(webPort), NODE_ENV: 'development'
    }});
    for (const stream of [runtime.stdout, runtime.stderr]) stream.on('data', bytes => {
      output = (output + bytes).slice(-8192);
      if (!quiet) process.stdout.write(bytes);
    });
    for (let i = 0; i < 300; i++) {
      if (runtime.exitCode !== null) throw new Error(`Backend exited: ${output}`);
      try { if ((await fetch(`${origin}/api/health`)).ok) return { origin, pgPort: dbPort, databaseDir: dir, stop }; } catch {}
      await sleep(100);
    }
    throw new Error(`Backend startup timed out: ${output}`);
  } catch (error) { await stop(); throw error; }
}
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const dev = await startDev();
  console.log(`\nOpen ${dev.origin} (database: ${dev.databaseDir}). Ctrl+C stops the server.`);
  for (const signal of ['SIGINT', 'SIGTERM']) process.once(signal, async () => { await dev.stop(); process.exit(0); });
}
