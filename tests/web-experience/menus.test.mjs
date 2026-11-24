import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdir,mkdtemp} from 'node:fs/promises';
import {resolve} from 'node:path';
import pg from 'pg';
import {startDev} from '../../tools/dev.mjs';
process.env.PLAYWRIGHT_BROWSERS_PATH=resolve('.tools/playwright');
const {chromium}=await import('playwright');

// Synthetic hotel: explicit unlocks and resources are for UI coverage, not a progression claim.
const flags=['prepare','client1','client2','elements','gems','postGems','bedroom','inspect','bar','barStock','beer','beerPost','laundry','laundryPost','buildSoap','paper','items','itemsPost','custom','custom2','customPost','questBuild','quests','questLoot','questRefill','cold','happy35','happy40','happy45','miniGame','miniGamePost','premium','premiumPost','buildBank','bankPost','buildCustoRecycler','buildCustoRecyclerPost','buildVipCall','vip','sunlight','maxed','booster','love','loveRefill','inbox','f_vip','f_savings','f_roomReplace','f_quests','f_premium','f_miniGame','f_love','f_levelUp','f_items','f_inspect','f_inbox','f_happy45','f_happy40','f_happy35','f_gems','f_destroy','f_custom','f_cold','f_buildTip','f_build','f_booster','f_bigDamages'];

test('unlocked game menus open with real clicks on a synthetic level 10 hotel', {timeout:180000},async()=>{
 await mkdir('out/journey-check',{recursive:true});
 const dir=await mkdtemp(resolve('out/journey-check/pg-'));
 const dev=await startDev({temporary:true,databaseDir:dir,quiet:true});let browser,pool;
 try {
  pool=new pg.Pool({host:'127.0.0.1',port:dev.pgPort,user:'monster',password:'local-dev-only',database:'postgres'});
  browser=await chromium.launch({headless:true,args:['--enable-unsafe-swiftshader']});
  const page=await browser.newPage({viewport:{width:390,height:844},hasTouch:true,deviceScaleFactor:2,locale:'fr-FR'});
  const errors=[];page.on('pageerror',error=>errors.push(error.message));
  await page.goto(dev.origin);await page.locator('[name=name]').fill('MenuTester');await page.locator('[name=password]').fill('menus-password-123');await page.getByRole('button',{name:'Créer un compte'}).click();
  await page.waitForFunction(()=>window.MonsterHotel?.info().online,null,{timeout:60000});
  await page.waitForFunction(()=>!MonsterHotel.info().playing);
  const {player,state}=await page.evaluate(async()=>({player:(await (await fetch('/api/session')).json()).player,state:(await (await fetch('/api/hotel')).json()).state}));
  Object.assign(state,{level:10,money:500000,gems:100,love:20,bossCd:1000,flags,lastRealTime:Date.now(),lastNow:Date.now()});
  await pool.query('UPDATE hotels SET state=$2::jsonb,revision=revision+1 WHERE player_id=$1',[player.id,JSON.stringify(state)]);
  await page.reload();await page.waitForFunction(()=>window.MonsterHotel?.info().level===10,null,{timeout:60000});
  await page.waitForFunction(()=>!MonsterHotel.info().playing);
  const geometry=await page.evaluate(()=>MonsterHotel.geometry());
  assert.ok(geometry.hudButtons,'webtest HUD geometry is required');
  for(const size of [{width:390,height:844},{width:320,height:568},{width:640,height:360},{width:768,height:1024},{width:1280,height:720}]) {
   await page.setViewportSize(size);await page.waitForTimeout(700);
   const canvas=await page.locator('canvas').boundingBox();
   const activate=(x,y)=>size.width>=1280?page.mouse.click(x,y):page.touchscreen.tap(x,y);
  for(const id of ['build','items','custom','premium']) {
   const {hudButtons,quests}=await page.evaluate(()=>MonsterHotel.geometry());
   const button=hudButtons.find(button=>button.id===id);
   assert.ok(button?.center,`HUD ${id} exists`);
   assert.ok(button.center.x>0&&button.center.x<canvas.width&&button.center.y>0&&button.center.y<canvas.height,`HUD ${id} is visible at ${size.width}×${size.height}`);
   await activate(button.center.x,button.center.y);await page.waitForTimeout(850);
   await page.screenshot({path:`out/journey-check/menu-${size.width}-${id}.png`});
   let opened=(await page.evaluate(()=>MonsterHotel.geometry())).menus;
   const expected={build:'BuildMenu',items:'ItemMenu',custom:'CustomizeMenu',premium:'PremiumShop'}[id];
   assert.ok(opened.some(menu=>menu.name===expected),`${id} opens ${expected}: ${JSON.stringify(opened.map(menu=>menu.name))}`);
   if(id==='build'){
    const initialBuild=opened.find(menu=>menu.name===expected).bounds;
    assert.ok(initialBuild.left>=44,`the sidebar leaves space for hotel interaction: ${JSON.stringify(initialBuild)}`);
    const questX=size.width===1280?80:32,questY=Math.max(28,quests.top+28);
    if(size.width<=390){
     await activate(questX,questY);await page.waitForTimeout(500);
     const remaining=await page.evaluate(()=>MonsterHotel.geometry().menus.map(menu=>menu.name));
     assert.deepEqual(remaining,[],`the covered parchment cannot intercept clicks at ${size.width}px`);
    }
    if(size.width<=390||size.width===1280){
     await activate(questX,questY);
     await page.waitForFunction(()=>MonsterHotel.geometry().menus.some(menu=>menu.name==='Quests'),null,{timeout:5000});
     const outsideX=canvas.width*(size.width===1280?0.5:0.72);
     await activate(outsideX,canvas.height-14);await page.waitForTimeout(500);
     assert.equal((await page.evaluate(()=>MonsterHotel.geometry())).menus.length,0,`tap outside closes Quests at ${size.width}px`);
     if(size.width!==390)continue;
     await activate(button.center.x,button.center.y);await page.waitForTimeout(500);
     opened=(await page.evaluate(()=>MonsterHotel.geometry())).menus;
    }
    const menu=opened.find(menu=>menu.name===expected),buildBounds=menu.bounds;
    if(size.width===390){
    const bedroom=menu.buttons.find(button=>button.value?.tag==='R_Bedroom');
    assert.ok(bedroom && bedroom.texts.some(text=>text.includes('Chambre')),'room label is visible');
    const rooms=(await page.evaluate(()=>MonsterHotel.geometry())).rooms;
    const one=rooms.find(room=>room.x===0&&room.y===1),two=rooms.find(room=>room.x===0&&room.y===2);
    const target={x:two.center.x,y:two.center.y-(one.center.y-two.center.y)};
    assert.ok(target.x>0&&target.x<buildBounds.left&&target.y>0,'empty construction target visible outside sidebar');
    const response=page.waitForResponse(r=>r.url().endsWith('/api/commands')&&r.request().postDataJSON().command.tag==='DoCreateRoom',{timeout:10000});
    const cdp=await page.context().newCDPSession(page);
    await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:bedroom.center.x,y:bedroom.center.y,id:1}]});
    for(let i=1;i<=35;i++){const t=i/35;await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{x:bedroom.center.x+(target.x-bedroom.center.x)*t,y:bedroom.center.y+(target.y-bedroom.center.y)*t,id:1}]});await page.waitForTimeout(20);}
    await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
    const result=await (await response).json();assert.equal(result.ok,true,JSON.stringify(result));
    assert.ok(result.state.rooms.some(room=>room.cx===0&&room.cy===3&&room.type.tag==='R_Bedroom'),'drag creates the bedroom in server state');
    await page.waitForFunction(()=>!MonsterHotel.info().playing,null,{timeout:30000});
    }
   }
   if(id==='premium'){
    let special=opened.find(menu=>menu.name===expected).buttons.find(button=>button.texts.some(text=>/gemmes|gems/i.test(text)));
    assert.ok(special,'the gems button has a label');
    if(special.center.y>=canvas.height){
     await page.mouse.move(canvas.width-40,canvas.height-30);await page.mouse.wheel(0,390);
     await page.waitForFunction(height=>MonsterHotel.geometry().menus.find(menu=>menu.name==='PremiumShop').buttons.some(button=>button.center.y<height&&button.texts.some(text=>/gemmes|gems/i.test(text))),canvas.height);
     special=(await page.evaluate(()=>MonsterHotel.geometry())).menus.find(menu=>menu.name===expected).buttons.find(button=>button.texts.some(text=>/gemmes|gems/i.test(text)));
    }
    await activate(special.center.x,special.center.y);
    await page.waitForFunction(()=>MonsterHotel.geometry().question!==null);
    await page.waitForTimeout(350);
    const question=(await page.evaluate(()=>MonsterHotel.geometry())).question;
    await page.screenshot({path:`out/journey-check/gem-offer-${size.width}.png`});
    assert.ok(question.elements.some(element=>element.text.includes('Les achats')),'gem notice has French purchase availability text');
    assert.ok(!question.elements.some(element=>/^Add (50|150|500)$/.test(element.text)),'online game must not offer cheat gem credits');
    assert.ok(question.bounds.left>=0&&question.bounds.right<=canvas.width&&question.bounds.top>=0&&question.bounds.bottom<=canvas.height,'gem notice fits the canvas');
    const cancel=question.elements.find(element=>element.text==='Annuler');
    assert.ok(cancel,'gem notice has a close control');
    await activate(cancel.center.x,cancel.center.y);
    await page.waitForFunction(()=>MonsterHotel.geometry().question===null);
   }
   await activate(10,canvas.height-10);await page.waitForTimeout(500);
   assert.equal((await page.evaluate(()=>MonsterHotel.geometry())).menus.length,0,'tap outside closes the sidebar');
  }
  }
  assert.deepEqual(errors,[]);
 }finally{if(browser)await browser.close();if(pool)await pool.end();await dev.stop();}
});
