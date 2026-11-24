import {test} from 'node:test';
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {mkdir,readFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import pg from 'pg';
import {startDev} from '../../tools/dev.mjs';
process.env.PLAYWRIGHT_BROWSERS_PATH ||= resolve('.tools/playwright');
const {chromium}=await import('playwright');
const core=createRequire(import.meta.url)('../../out/server/core.cjs').MonsterHotelCore;
core.init(await readFile('res/data/data.cdb','utf8'));
const shots=resolve('out/experience/screenshots');
test('portrait guided drag and real locked-sidebar feedback', {timeout:120000},async()=>{
 await mkdir(shots,{recursive:true});
 const dev=await startDev({temporary:true,quiet:true});let browser,pool,page;
 try{
  browser=await chromium.launch({args:['--enable-unsafe-swiftshader']});
  pool=new pg.Pool({host:'127.0.0.1',port:dev.pgPort,user:'monster',password:'local-dev-only',database:'postgres'});
  page=await browser.newPage({viewport:{width:360,height:760},hasTouch:true,isMobile:true,locale:'en-US'});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto(dev.origin);await page.locator('[name=name]').fill('ExperienceTester');await page.locator('[name=password]').fill('experience-password-123');await page.getByRole('button',{name:'Créer un compte'}).click();
  await page.waitForFunction(()=>window.MonsterHotel?.info().online,null,{timeout:60000});
  const player=await page.evaluate(async()=> (await (await fetch('/api/session')).json()).player);
  const now=Date.now(),prepared=core.execute(core.newHotel(now),now,{tag:'DoPrepareHotel',args:[0]});
  assert.equal(prepared.ok,true);
  await pool.query('UPDATE hotels SET state=$2::jsonb,revision=revision+1 WHERE player_id=$1',[player.id,JSON.stringify(prepared.state)]);
  await page.reload();await page.waitForFunction(()=>window.MonsterHotel?.info().online&&MonsterHotel.geometry().tutorial.continueButtons.length>0,null,{timeout:60000});
  const first=await page.evaluate(()=>MonsterHotel.geometry().tutorial.continueButtons[0]);await page.touchscreen.tap(first.x,first.y);
  await page.waitForFunction(y=>{const b=MonsterHotel.geometry().tutorial.continueButtons;return b.length&&Math.abs(b[0].y-y)>10;},first.y);
  const second=await page.evaluate(()=>MonsterHotel.geometry().tutorial.continueButtons[0]);await page.touchscreen.tap(second.x,second.y);
  await page.waitForFunction(()=>MonsterHotel.geometry().tutorial.bubbles.length>=2);
  await page.waitForTimeout(1800);
  await page.screenshot({path:resolve(shots,'tutorial-before-drag.png')});
  const geometry=await page.evaluate(()=>MonsterHotel.geometry()),canvas=await page.locator('canvas').boundingBox();
  const issues=[];
  for(const box of geometry.tutorial.bubbles){
   if(!(box.left>=4&&box.right<=canvas.width-4))issues.push('tutorial bubble stays inside portrait');
   if(!(box.right-box.left<=canvas.width*0.88))issues.push('tutorial bubble leaves room for the gesture');
  }
  const source=geometry.clients.find(x=>x.id===0).center,target=geometry.rooms.find(x=>x.x===0&&x.y===2).center;
  for(const point of [source,target]) for(const box of geometry.tutorial.bubbles)
   if(!(point.x<box.left||point.x>box.right||point.y<box.top||point.y>box.bottom))issues.push('drag endpoints remain visible');
  const cdp=await page.context().newCDPSession(page);
  const installed=page.waitForResponse(r=>r.url().endsWith('/api/commands')&&r.request().postDataJSON().command.tag==='DoInstallClient');
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{id:1,x:source.x,y:source.y}]});
  for(let step=1;step<=20;step++){
   await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{id:1,x:source.x+(target.x-source.x)*step/20,y:source.y+(target.y-source.y)*step/20}]});
   await page.waitForTimeout(35);
  }
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  assert.equal((await (await installed).json()).ok,true,'touch drag installs the client on server');
  // Separate rendering state: first tutorial completed, features still locked at level zero.
  prepared.state.flags.push('client1','client2','elements','gems','postGems','bedroom','inspect');
  await pool.query('UPDATE hotels SET state=$2::jsonb,revision=revision+1 WHERE player_id=$1',[player.id,JSON.stringify(prepared.state)]);
  await page.reload();await page.waitForFunction(()=>window.MonsterHotel?.info().online);await page.waitForTimeout(1500);
  const button=await page.evaluate(()=>MonsterHotel.geometry().hudButtons.find(b=>b.id==='build').center);
  const firstTip=page.waitForFunction(()=>MonsterHotel.geometry().tips.find(t=>t.id==='build'&&t.visible&&t.text.length>20));
  await page.touchscreen.tap(button.x,button.y);await page.waitForTimeout(700);
  const enteringTip=await (await firstTip).jsonValue();
  const tipCanvas=await page.locator('canvas').boundingBox();
  assert.ok(enteringTip.bounds.xMin>=6&&enteringTip.bounds.xMax<=tipCanvas.width-6,'locked message is readable from the first rendered frame');
  await page.screenshot({path:resolve(shots,'locked-build.png')});
  const tips=await page.evaluate(()=>MonsterHotel.geometry().tips);
  assert.ok(tips.some(t=>t.id==='build'&&t.visible&&t.text.length>20),'locked sidebar produces visible glyphs');
  for(const tip of tips.filter(t=>t.visible)) assert.ok(tip.bounds.xMin>=6&&tip.bounds.xMax<=canvas.width-6,'locked message stays inside the screen');
  // A busy frame can receive touchstart and touchmove before Heaps dispatches either.
  const burstClient=await page.evaluate(()=>MonsterHotel.geometry().clients.find(c=>c.id===0));
  await page.evaluate(({x,y})=>{
   const canvas=document.querySelector('canvas'),rect=canvas.getBoundingClientRect();
   for(const [type,dx] of [['touchstart',0],['touchmove',60]]){
    const touch=new Touch({identifier:7,target:canvas,clientX:rect.left+x+dx,clientY:rect.top+y});
    canvas.dispatchEvent(new TouchEvent(type,{changedTouches:[touch],touches:[touch],bubbles:true,cancelable:true}));
   }
  },burstClient.center);
  await page.waitForFunction(()=>MonsterHotel.geometry().dragStart!==null);
  const burstStart=await page.evaluate(()=>MonsterHotel.geometry().dragStart);
  await page.evaluate(({x,y})=>{
   const canvas=document.querySelector('canvas'),rect=canvas.getBoundingClientRect();
   const touch=new Touch({identifier:7,target:canvas,clientX:rect.left+x+60,clientY:rect.top+y});
   canvas.dispatchEvent(new TouchEvent('touchend',{changedTouches:[touch],touches:[],bubbles:true,cancelable:true}));
  },burstClient.center);
  assert.ok(Math.abs(burstStart.x-burstClient.world.x)<3&&Math.abs(burstStart.y-burstClient.world.y)<3,
   `queued touchstart keeps its own position: ${JSON.stringify({burstStart,expected:burstClient.world})}`);
  assert.deepEqual(issues,[]);
  assert.deepEqual(errors,[]);
 }catch(error){if(page){await page.screenshot({path:resolve(shots,'failure.png')});console.log(JSON.stringify(await page.evaluate(()=>window.MonsterHotel?.info().online?MonsterHotel.geometry():null)));}throw error;}
 finally{if(browser)await browser.close();if(pool)await pool.end();await dev.stop();}
});
