import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {createRequire} from 'node:module';
import pg from 'pg';
import {startDev} from '../../tools/dev.mjs';

process.env.PLAYWRIGHT_BROWSERS_PATH ||= resolve('.tools/playwright');
const {chromium} = await import('playwright');
const core = createRequire(import.meta.url)('../../out/server/core.cjs').MonsterHotelCore;
core.init(await readFile('res/data/data.cdb', 'utf8'));

test('a refused tutorial start releases input and can be retried after synchronization', {timeout:120000}, async () => {
 const game = await readFile('out/web/game.js');
 const dev = await startDev({temporary:true, quiet:true});
 let browser, pool;
 try {
  pool = new pg.Pool({host:'127.0.0.1', port:dev.pgPort, user:'monster', password:'local-dev-only', database:'postgres'});
  browser = await chromium.launch({args:['--enable-unsafe-swiftshader']});
  const page = await browser.newPage({viewport:{width:390,height:844}, locale:'fr-FR'});
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  // Hold a private copy of the existing webtest build even if another build runs.
  await page.route('**/game.js', route => route.fulfill({contentType:'text/javascript', body:game}));
  await page.goto(dev.origin);
  await page.locator('[name=name]').fill('TutorialRefusal');
  await page.locator('[name=password]').fill('tutorial-password-123');
  await page.getByRole('button',{name:'Créer un compte'}).click();
  await page.waitForFunction(() => window.MonsterHotel?.info().online, null, {timeout:60000});
  const player = await page.evaluate(async () => (await (await fetch('/api/session')).json()).player);
  const now = Date.now();
  const prepared = core.execute(core.newHotel(now), now, {tag:'DoPrepareHotel',args:[0]});
  assert.equal(prepared.ok, true);
  prepared.state.flags.push('f_build');
  await pool.query('UPDATE hotels SET state=$2::jsonb,revision=revision+1 WHERE player_id=$1', [player.id,JSON.stringify(prepared.state)]);

  let refused = false;
  await page.route('**/api/commands', async route => {
   const body = route.request().postDataJSON();
   if (!refused && body.command.tag === 'DoBeginTutorial' && body.command.args[0] === 'client1') {
    refused = true;
    await route.fulfill({status:200, contentType:'application/json', body:JSON.stringify({ok:false,state:null,effects:[],error:'invalid_command_or_state',revision:body.revision,contractVersion:1,dataVersion:44})});
   } else await route.continue();
  });
  const rejection = page.waitForResponse(response => response.url().endsWith('/api/commands') && response.request().postDataJSON().command.tag === 'DoBeginTutorial');
  await page.reload();
  assert.equal((await (await rejection).json()).ok, false);
  await page.waitForFunction(() => MonsterHotel.info().online && !MonsterHotel.info().playing, null, {timeout:30000});
  assert.equal(await page.evaluate(() => MonsterHotel.geometry().tutorial.id), null, 'refused start cancels the active tutorial');

  const build = await page.evaluate(() => MonsterHotel.geometry().hudButtons.find(button => button.id === 'build').center);
  await page.mouse.click(build.x, build.y);
  await page.waitForFunction(() => MonsterHotel.geometry().menus.some(menu => menu.name === 'BuildMenu'), null, {timeout:5000});
  await page.getByRole('button',{name:'Synchroniser'}).click();
  await page.waitForFunction(() => MonsterHotel.info().online && !MonsterHotel.info().playing, null, {timeout:30000});
  await page.waitForFunction(() => MonsterHotel.snapshot().flags.includes('server_tutorial_client1'), null, {timeout:30000});
  assert.equal(await page.evaluate(() => MonsterHotel.geometry().tutorial.id), 'client1', 'the real tutorial start succeeds after synchronization');
  assert.deepEqual(errors, []);
 } finally {
  if (browser) await browser.close();
  if (pool) await pool.end();
  await dev.stop();
 }
});
