import {test} from 'node:test';
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {startDev} from '../../tools/dev.mjs';
process.env.PLAYWRIGHT_BROWSERS_PATH ||= resolve('.tools/playwright');
const {chromium}=await import('playwright');
test('a definitive command refusal releases the pending request', {timeout:90000},async()=>{
 const {mkdtemp,mkdir}=await import('node:fs/promises');
 await mkdir('out/journey-check',{recursive:true});
 const dir=await mkdtemp(resolve('out/journey-check/pg-'));
 const dev=await startDev({databaseDir:dir,temporary:true,quiet:true});let browser;
 try{
  browser=await chromium.launch({args:['--enable-unsafe-swiftshader']});
  const page=await browser.newPage();await page.goto(dev.origin);
  await page.locator('[name=name]').fill('SessionTester');await page.locator('[name=password]').fill('session-password-123');
  await page.getByRole('button',{name:'Créer un compte'}).click();
  await page.waitForFunction(()=>window.MonsterHotel?.info().online,null,{timeout:60000});
  await page.waitForFunction(()=>!MonsterHotel.info().playing);
  const response=page.waitForResponse(r=>r.url().endsWith('/api/commands')&&r.request().postDataJSON().command.tag==='DoGetEventReward');
  await page.evaluate(()=>MonsterHotel.command({tag:'DoGetEventReward',args:['unknown_event']}));
  assert.equal((await (await response).json()).ok,false);
  await page.waitForFunction(()=>!MonsterHotel.info().playing);
  assert.equal(await page.evaluate(()=>Object.keys(sessionStorage).some(k=>k.startsWith('mh.pending.'))),false);
 }finally{if(browser)await browser.close();await dev.stop();}
});

test('expired session returns to login and replays pending work for the same account', {timeout:120000},async()=>{
 const {mkdtemp,mkdir}=await import('node:fs/promises');
 await mkdir('out/journey-check',{recursive:true});
 const dir=await mkdtemp(resolve('out/journey-check/pg-'));
 const dev=await startDev({databaseDir:dir,port:0,pgPort:0,temporary:true,quiet:true});let browser;
 try{
  browser=await chromium.launch({args:['--enable-unsafe-swiftshader']});
  const context=await browser.newContext(), page=await context.newPage();
  const errors=[];page.on('pageerror',error=>errors.push(error.message));
  const {readFile}=await import('node:fs/promises');
  await page.route('**/online.js',async route=>route.fulfill({contentType:'text/javascript',body:await readFile('web/online.js','utf8')}));
  await page.goto(dev.origin);
  await page.locator('[name=name]').fill('ExpiredTester');await page.locator('[name=password]').fill('session-password-123');
  await page.getByRole('button',{name:'Créer un compte'}).click();
  await page.waitForFunction(()=>window.MonsterHotel?.info().online,null,{timeout:60000});
  await page.waitForFunction(()=>!MonsterHotel.info().playing);
  await page.getByRole('button',{name:'Amis',exact:true}).click();await page.getByRole('button',{name:'Fermer'}).click();
  const snapshot=await page.evaluate(async()=>await (await fetch('/api/hotel')).json());
  const player=await page.evaluate(async()=> (await (await fetch('/api/session')).json()).player);
  const pending={requestId:'a'.repeat(32),revision:snapshot.revision,command:{tag:'DoClientReady',args:[]}};
  const social={path:'/api/gifts/1/claim',value:{requestId:'b'.repeat(32)}};
  await page.evaluate(({id,pending,social})=>{sessionStorage.setItem(`mh.pending.${id}`,JSON.stringify(pending));sessionStorage.setItem(`mh.social.${id}`,JSON.stringify(social));},{id:player.id,pending,social});
  await context.clearCookies();await page.getByRole('button',{name:'Synchroniser'}).click();
  await page.locator('[name=name]').waitFor({state:'visible',timeout:5000});
  assert.equal(await page.evaluate(id=>sessionStorage.getItem(`mh.pending.${id}`)!==null&&sessionStorage.getItem(`mh.social.${id}`)!==null,player.id),true);
  let replay;await page.route('**/api/gifts/1/claim',async route=>{replay=route.request().postDataJSON();await route.fulfill({json:{ok:true}});},{times:1});
  await page.locator('[name=name]').fill('ExpiredTester');await page.locator('[name=password]').fill('session-password-123');await page.getByRole('button',{name:'Se connecter'}).click();
  await page.waitForFunction(id=>sessionStorage.getItem(`mh.pending.${id}`)===null&&sessionStorage.getItem(`mh.social.${id}`)===null,player.id,{timeout:30000});
  assert.deepEqual(replay,social.value);
  await page.getByRole('button',{name:'Amis',exact:true}).click();await page.getByRole('button',{name:'Fermer'}).click();
  await page.evaluate(({id,pending,social})=>{sessionStorage.setItem(`mh.pending.${id}`,JSON.stringify(pending));sessionStorage.setItem(`mh.social.${id}`,JSON.stringify(social));},{id:player.id,pending,social});
  await context.clearCookies();await page.getByRole('button',{name:'Déconnexion'}).click();
  await page.locator('[name=name]').waitFor({state:'visible',timeout:5000});
  assert.equal(await page.locator('#online-bar').isVisible(),false);
  assert.equal(await page.evaluate(id=>sessionStorage.getItem(`mh.pending.${id}`)!==null&&sessionStorage.getItem(`mh.social.${id}`)!==null,player.id),true);
  await page.evaluate(id=>{sessionStorage.removeItem(`mh.pending.${id}`);sessionStorage.removeItem(`mh.social.${id}`);},player.id);
  await page.locator('[name=name]').fill('ExpiredTester');await page.locator('[name=password]').fill('session-password-123');await page.getByRole('button',{name:'Se connecter'}).click();
  await page.waitForFunction(()=>MonsterHotel.info().online);
  await page.waitForFunction(()=>!MonsterHotel.info().playing);
  await context.clearCookies();
  const refused=page.waitForResponse(r=>r.url().endsWith('/api/commands')&&r.status()===401);
  await page.evaluate(()=>MonsterHotel.command({tag:'DoClientReady',args:[]}));
  const failedCommand=(await refused).request().postDataJSON();await page.locator('[name=name]').waitFor({state:'visible',timeout:5000});
  assert.equal(await page.locator('#online-bar').isVisible(),false);
  assert.deepEqual(JSON.parse(await page.evaluate(id=>sessionStorage.getItem(`mh.pending.${id}`),player.id)),failedCommand,'401 keeps the exact command for the same account');
  assert.deepEqual(errors,[]);
 }finally{if(browser)await browser.close();await dev.stop();}
});
