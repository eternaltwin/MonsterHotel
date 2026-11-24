import {test} from 'node:test';
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {startDev} from '../../tools/dev.mjs';
process.env.PLAYWRIGHT_BROWSERS_PATH ||= resolve('.tools/playwright');
const {chromium}=await import('playwright');
test('normal build opens the server hotel without webtest observations', {timeout:90000},async()=>{
 const dev=await startDev({temporary:true,quiet:true});let browser;
 try{
  browser=await chromium.launch({args:['--enable-unsafe-swiftshader']});
  const page=await browser.newPage({locale:'fr-FR'});const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto(dev.origin);await page.locator('[name=name]').fill('ProductionSmoke');
  await page.locator('[name=password]').fill('production-smoke-password');
  await page.getByRole('button',{name:'Créer un compte'}).click();
  await page.waitForFunction(()=>window.MonsterHotel?.info().online,null,{timeout:60000});
  await page.waitForFunction(()=>!MonsterHotel.info().playing);
  assert.deepEqual(await page.evaluate(()=>['command','snapshot','geometry','introGeometry','frameHotel'].map(key=>typeof MonsterHotel[key])),Array(5).fill('undefined'));
  assert.deepEqual(errors,[]);
 }finally{if(browser)await browser.close();await dev.stop();}
});
