import { execFile } from 'node:child_process';
import { mkdir, readFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { promisify } from 'node:util';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import pg from 'pg';
import { startDev } from '../../tools/dev.mjs';

process.env.PLAYWRIGHT_BROWSERS_PATH ||= resolve('.tools/playwright');
const { chromium } = await import('playwright');
const runFile = promisify(execFile);

test('the fifth black star is awarded and restored from PostgreSQL', { timeout: 120000 }, async () => {
  const dev = await startDev({ temporary: true, quiet: true });
  let browser, pool;
  try {
    browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader'] });
    const page = await browser.newPage({ viewport: { width: 1280, height: 800 }, locale: 'fr-FR' });
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(dev.origin);
    await page.locator('[name=name]').fill('BlackStarTester');
    await page.locator('[name=password]').fill('black-star-test-password');
    await page.getByRole('button', { name: 'Créer un compte' }).click();
    await page.waitForFunction(() => window.MonsterHotel?.info().online && !MonsterHotel.info().playing);
    const player = await page.evaluate(async () => (await (await fetch('/api/session')).json()).player);

    const fixturePath = join(dev.databaseDir, 'endgame-fixture.json');
    await runFile('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command',
      '. ./scripts/InitEnv.ps1; haxe build-tests.hxml -main tests.EndgameTest; exit $LASTEXITCODE'],
      { env: { ...process.env, MH_ENDGAME_FIXTURE: fixturePath } });
    const { state, command } = JSON.parse(await readFile(fixturePath, 'utf8'));
    assert.equal(state.level, 24);
    const inspector = state.clients.find(c => c.id === command.args[0]);
    assert.equal(inspector.type.tag, 'C_Inspector');
    assert.equal(inspector.done, false);
    pool = new pg.Pool({ host: '127.0.0.1', port: dev.pgPort, user: 'monster', password: 'local-dev-only', database: 'postgres' });
    await pool.query('UPDATE hotels SET state=$2::jsonb, revision=revision+1 WHERE player_id=$1', [player.id, JSON.stringify(state)]);

    const screenshots = 'out/web-tests/screenshots';
    await mkdir(screenshots, { recursive: true });
    async function captureRoof(level, stars) {
      await page.waitForFunction(expected => {
        const info = window.MonsterHotel?.info();
        return info?.level === expected && !info.playing;
      }, level);
      const before = await page.evaluate(() => MonsterHotel.geometry().roofStars);
      assert.equal(before.length, stars, `black stars on level ${level} roof`);
      await page.evaluate(() => {
        const row = MonsterHotel.geometry().roofStars;
        const x = row.reduce((sum, star) => sum + star.world.x, 0) / row.length;
        MonsterHotel.frameHotel(x, row[0].world.y, 1);
      });
      const framed = await page.evaluate(() => MonsterHotel.geometry().roofStars);
      const canvas = await page.locator('canvas').boundingBox();
      assert.ok(framed.every(star => star.center.x > 0 && star.center.x < canvas.width
        && star.center.y > 0 && star.center.y < canvas.height), 'the full row of stars is on-screen');
      await page.screenshot({ path: join(screenshots, `black-stars-level-${level}.png`) });
    }
    await page.reload();
    await captureRoof(24, 4);

    const resultPromise = page.waitForResponse(response => response.url().endsWith('/api/commands')
      && response.request().method() === 'POST' && response.request().postDataJSON().command.tag === command.tag);
    await page.evaluate(action => MonsterHotel.command(action), command);
    const result = await (await resultPromise).json();
    assert.equal(result.ok, true, JSON.stringify(result.error));
    assert.equal(result.state.level, 25);
    assert.ok(result.effects.some(effect => effect.tag === 'BossResult' && effect.args[0] === true));
    assert.ok(result.effects.some(effect => effect.tag === 'LevelUp'));

    const { rows: [persisted] } = await pool.query('SELECT state, revision FROM hotels WHERE player_id=$1', [player.id]);
    assert.equal(persisted.state.level, 25);
    assert.ok(Number(persisted.revision) >= result.revision);
    await page.reload();
    await captureRoof(25, 5);
    assert.deepEqual(errors, []);
  } finally {
    if (browser) await browser.close();
    if (pool) await pool.end();
    await dev.stop();
  }
});
