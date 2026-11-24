import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile,mkdir} from 'node:fs/promises';
import {resolve} from 'node:path';
import pg from 'pg';
import {startDev} from '../../tools/dev.mjs';
process.env.PLAYWRIGHT_BROWSERS_PATH=resolve('.tools/playwright');
const {chromium}=await import('playwright');

test('account and community controls fit phone, tablet and desktop without scrolling sideways', {timeout:120000}, async()=>{
 const dev=await startDev({temporary:true,quiet:true});let browser;
 try{
  browser=await chromium.launch({headless:true,args:['--enable-unsafe-swiftshader']});
  const page=await browser.newPage({viewport:{width:320,height:568},hasTouch:true,isMobile:true,locale:'fr-FR'});
  await mkdir('out/web-layout/screenshots',{recursive:true});
  await page.goto(dev.origin);
  await page.locator('[name=name]').fill('WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW');
  await page.locator('[name=password]').fill('responsive-password-123');
  await page.getByRole('button',{name:'Créer un compte'}).click();
  await page.waitForFunction(()=>window.MonsterHotel?.info().online);
  const bar=page.locator('#online-bar');
  for(const [width,height] of [[320,568],[390,844],[568,320],[768,1024],[1280,720]]){
   await page.setViewportSize({width,height});
   await page.evaluate(()=>window.dispatchEvent(new Event('offline')));
   await page.waitForFunction(()=>{
    const canvas=document.querySelector('canvas'), bar=document.querySelector('#online-bar');
    return Math.abs(MonsterHotel.info().height-canvas.clientHeight)<=1 && canvas.getBoundingClientRect().bottom<=bar.getBoundingClientRect().top+1;
   });
   await page.screenshot({path:`out/web-layout/screenshots/toolbar-${width}x${height}.png`});
   const bounds=await bar.boundingBox();
   assert.equal(await bar.evaluate(element=>element.scrollWidth<=element.clientWidth),true,`entire toolbar visible at ${width}×${height}`);
   for(const label of ['Amis','Cadeaux','Mon hôtel','Synchroniser','Déconnexion']){
    const box=await bar.getByRole('button',{name:label,exact:true}).boundingBox();
    assert.ok(box.x>=0 && box.x+box.width<=width && box.y>=bounds.y && box.y+box.height<=height,`${label} stays in view at ${width}×${height}`);
    assert.ok(box.width>=44 && box.height>=44,`${label} keeps a 44 px hit area`);
   }
  }
  await page.setViewportSize({width:320,height:568});
  await bar.getByRole('button',{name:'Amis',exact:true}).tap();
  const dialog=page.getByRole('dialog');
  await dialog.getByRole('heading',{name:'Hôtels de vos amis'}).waitFor();
  assert.equal(await dialog.evaluate(element=>element.scrollWidth<=element.clientWidth),true);
  await page.screenshot({path:'out/web-layout/screenshots/friends-320x568.png'});
  await dialog.getByRole('button',{name:'Fermer'}).tap();
  await bar.getByRole('button',{name:'Cadeaux',exact:true}).tap();
  await dialog.getByText('Aucun cadeau pour le moment.').waitFor();
  await page.screenshot({path:'out/web-layout/screenshots/gifts-320x568.png'});
  await dialog.getByRole('button',{name:'Fermer'}).tap();
  await bar.getByRole('button',{name:'Déconnexion',exact:true}).tap();
  await page.getByRole('heading',{name:'Bienvenue à Monster Hotel'}).waitFor();
  assert.equal(await bar.isVisible(),false);
 }finally{if(browser)await browser.close();await dev.stop();}
});

test('all client/room renderers, small screens, tablet, desktop and touch pinch', {timeout:240000}, async()=>{
 const dev=await startDev({temporary:true,quiet:true});let browser,pool;
 try{
  pool=new pg.Pool({host:'127.0.0.1',port:dev.pgPort,user:'monster',password:'local-dev-only',database:'postgres'});
  browser=await chromium.launch({headless:true,args:['--enable-unsafe-swiftshader']});
  const page=await browser.newPage({viewport:{width:1280,height:720},hasTouch:true,deviceScaleFactor:2,locale:'fr-FR'});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto(dev.origin);await page.locator('[name=name]').fill('GalleryTester');await page.locator('[name=password]').fill('gallery-password-123');await page.getByRole('button',{name:'Créer un compte'}).click();
  await page.waitForFunction(()=>window.MonsterHotel?.info().online,{timeout:60000});
  await page.waitForFunction(()=>!MonsterHotel.info().playing,{timeout:30000});
  const player=await page.evaluate(async()=> (await (await fetch('/api/session')).json()).player);
  const state=JSON.parse(await readFile('out/web-layout/fixture.json','utf8'));
  state.lastRealTime=Date.now();state.lastNow=Date.now();
  await pool.query('UPDATE hotels SET state=$2::jsonb,revision=revision+1 WHERE player_id=$1',[player.id,JSON.stringify(state)]);
  await page.reload();await page.waitForFunction(()=>window.MonsterHotel?.info().level===24,{timeout:60000});
  await page.waitForFunction(()=>!MonsterHotel.info().playing,{timeout:30000});
  let geometry=await page.evaluate(()=>MonsterHotel.geometry());
  assert.ok(geometry.clients.length>=24,JSON.stringify(geometry.clients.map(x=>x.type)));
  assert.equal(new Set(geometry.clients.map(x=>x.type)).size,24,JSON.stringify(geometry.clients.map(x=>x.type)));
  for(const client of geometry.clients){assert.ok(client.width>1&&client.height>1,`real sprite ${client.type}`);assert.ok(client.sprite,client.type);}
  assert.ok(geometry.clients.some(x=>x.type==='C_Cat'&&/^monsterMaru(Idle|Walk)$/.test(x.sprite)));
  assert.ok(geometry.clients.some(x=>x.type==='C_Sad'&&/^monsterSad(Idle|Walk|Cry)$/.test(x.sprite)));
  await mkdir('out/web-layout/screenshots',{recursive:true});
  for(const size of [{width:360,height:640},{width:390,height:844},{width:768,height:1024},{width:1024,height:768},{width:640,height:360},{width:1920,height:1080}]){
   await page.setViewportSize(size);await page.waitForTimeout(600);
   await page.evaluate(()=>MonsterHotel.frameHotel(1500,-1500,0.5));await page.waitForTimeout(400);
   geometry=await page.evaluate(()=>MonsterHotel.geometry());
   await page.screenshot({path:`out/web-layout/screenshots/${size.width}x${size.height}.png`});
   const canvas=await page.locator('canvas').boundingBox();
   assert.ok(Math.abs(canvas.width-size.width)<1&&canvas.height<size.height,'canvas reserves toolbar');
   assert.ok(geometry.hud.top>=-1&&geometry.hud.bottom<=canvas.height+1,`HUD vertical fit ${size.width}`);
   assert.ok((geometry.status.left>=geometry.quests.right+3||geometry.status.bottom+3<=geometry.quests.top)&&geometry.status.right<=geometry.corner-3,`status clear ${size.width}: ${JSON.stringify({status:geometry.status,quests:geometry.quests,corner:geometry.corner})}`);
   assert.ok(geometry.status.scale>=0.25,`legible currency scale ${size.width}: ${geometry.status.scale}`);
   assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth===innerWidth),'no page overflow');
   await page.screenshot({path:`out/web-layout/screenshots/${size.width}x${size.height}.png`});
  }
  await page.setViewportSize({width:768,height:1024});await page.evaluate(()=>MonsterHotel.frameHotel(1500,-1500,0.5));await page.waitForTimeout(500);
  const before=(await page.evaluate(()=>MonsterHotel.geometry())).camera.zoom;
  const cdp=await page.context().newCDPSession(page);
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:300,y:500,id:1},{x:400,y:500,id:2}]});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{x:250,y:500,id:1},{x:450,y:500,id:2}]});
  await page.waitForTimeout(400);
  const during=(await page.evaluate(()=>MonsterHotel.geometry())).camera;
  assert.ok(during.pinching&&during.zoom>before,'two real touches zoom the hotel');
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});await page.waitForTimeout(300);
  assert.equal((await page.evaluate(()=>MonsterHotel.geometry())).camera.pinching,false);
  assert.deepEqual(errors,[]);
 }finally{if(browser)await browser.close();if(pool)await pool.end();await dev.stop();}
});
