import {test} from 'node:test';
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import pg from 'pg';
import {startDev} from '../../tools/dev.mjs';

process.env.PLAYWRIGHT_BROWSERS_PATH ||= resolve('.tools/playwright');
const {chromium}=await import('playwright');

test('reopening the hotel acknowledges an already opened quest box', {timeout:90000}, async()=>{
  const dev=await startDev({temporary:true,quiet:true});
  let browser,pool;
  try {
    browser=await chromium.launch({args:['--enable-unsafe-swiftshader']});
    const page=await browser.newPage();
    await page.goto(dev.origin);
    await page.locator('[name=name]').fill('QuestResume');
    await page.locator('[name=password]').fill('quest-resume-test');
    await page.getByRole('button',{name:'Créer un compte'}).click();
    await page.waitForFunction(()=>window.MonsterHotel?.info().online);
    const session=await page.evaluate(async()=>(await fetch('/api/session')).json());
    pool=new pg.Pool({host:'127.0.0.1',port:dev.pgPort,user:'monster',password:'local-dev-only',database:'postgres'});
    const box={$enum:'Item',tag:'I_LunchBoxAll',args:[]};
    const {rows:[hotel]}=await pool.query('SELECT state FROM hotels WHERE player_id=$1',[session.player.id]);
    hotel.state.flags.push('quests');
    hotel.state.inventory.push(box);
    await pool.query('UPDATE hotels SET state=$2,revision=revision+1 WHERE player_id=$1',[session.player.id,JSON.stringify(hotel.state)]);
    const used=await page.evaluate(async({box,csrf})=>{
      let result=await (await fetch('/api/hotel')).json();
      for(const command of [{tag:'DoBeginTutorial',args:['questLoot']},{tag:'DoUseItem',args:[box]}]){
        const response=await fetch('/api/commands',{method:'POST',headers:{'Content-Type':'application/json','X-CSRF-Token':csrf},
          body:JSON.stringify({requestId:crypto.randomUUID(),revision:result.revision,command})});
        result=await response.json();
        if(!result.ok) throw new Error(JSON.stringify(result.error));
      }
      return result.state;
    },{box,csrf:session.csrf});
    assert.ok(used.flags.includes('server_tutorial_action_questLoot'));
    const loaded=page.waitForResponse(r=>r.url().endsWith('/api/hotel'));
    await page.reload();
    const {state}=await (await loaded).json();
    assert.ok(state.flags.includes('questLoot'));
    assert.deepEqual(state.inventory,used.inventory);
    await page.waitForFunction(()=>window.MonsterHotel?.info().online);
  } finally {
    if(browser) await browser.close();
    if(pool) await pool.end();
    await dev.stop();
  }
});
