import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';
import { resolve } from 'node:path';
import { startDev } from '../../tools/dev.mjs';

process.env.PLAYWRIGHT_BROWSERS_PATH ||= resolve('.tools/playwright');
const { chromium, firefox, webkit } = await import('playwright');
const browserName = process.env.MH_BROWSER || 'chromium';
const browserType = { chromium, firefox, webkit }[browserName];
if (!browserType) throw new Error(`Unknown browser: ${browserName}`);
const shots = resolve('out/web-tests/screenshots');
const waitReady = page => page.waitForFunction(() => window.MonsterHotel?.ready(), null, { timeout: 60000 });
const waitOnline = page => page.waitForFunction(() => window.MonsterHotel?.info().online, null, { timeout: 60000 });
async function register(page, origin, name) {
  await page.goto(origin);
  await page.locator('input[name=name]').fill(name);
  await page.locator('input[name=password]').fill('a-correct-password');
  await page.getByRole('button', { name: 'Créer un compte' }).click();
  await waitOnline(page);
  await page.locator('#online-bar').waitFor({ state: 'visible' });
  return page.evaluate(async () => (await (await fetch('/api/session')).json()).player);
}
async function clickButton(page, name) { await page.getByRole('button', { name, exact: true }).click(); }

test('real browser: accounts, server command, reload, friendship, visit and gifts', { timeout: 240000 }, async t => {
  await mkdir(shots, { recursive: true });
  const dev = await startDev({ temporary: true, quiet: true });
  let browser;
  try {
    browser = await browserType.launch({ headless: true, timeout: 30000, args: browserName === 'chromium' ? ['--enable-unsafe-swiftshader'] : [] });
    const aContext = await browser.newContext({ viewport: { width: 1280, height: 720 }, locale: 'fr-FR' });
    const bContext = await browser.newContext({ viewport: { width: 390, height: 844 }, locale: 'fr-FR', deviceScaleFactor: 2, ...(browserName === 'chromium' ? { isMobile: true, hasTouch: true } : {}) });
    await aContext.addInitScript(() => {
      window.__playedAudio = [];
      const original = HTMLMediaElement.prototype.play;
      HTMLMediaElement.prototype.play = function (...args) {
        const record = { src:this.src, duration:0, time:0 };
        window.__playedAudio.push(record);
        const update = () => { record.duration = this.duration; record.time = Math.max(record.time, this.currentTime); };
        this.addEventListener('loadedmetadata', update);
        this.addEventListener('timeupdate', update);
        return original.apply(this, args);
      };
    });
    const a = await aContext.newPage(), b = await bContext.newPage();
    const errors = []; for (const page of [a,b]) page.on('pageerror', error => errors.push(error.stack || String(error)));
    const automaticReady = a.waitForResponse(r => r.url().endsWith('/api/commands') && r.request().method() === 'POST' && r.request().postDataJSON().command.tag === 'DoClientReady', {timeout:60000});
    const alice = await register(a, dev.origin, `Alice${Date.now()}`);
    const readyResponse = await automaticReady;
    assert.equal((await readyResponse.json()).ok, true);
    await a.waitForFunction(() => !Object.keys(sessionStorage).some(k => k.startsWith('mh.pending.')), null, {timeout:30000});
    const bob = await register(b, dev.origin, `Bob${Date.now()}`);
    await a.screenshot({ path: `${shots}/${browserName}-desktop.png` });
    await b.screenshot({ path: `${shots}/${browserName}-mobile.png` });
    // Advance the real Heaps cinematic by interacting with its canvas.
    await a.waitForTimeout(6000);
    // Failed navigation must leave the independent Main-owned cinematic at the same prompt.
    let unlockIntro, introRequest;
    const introGate=new Promise(resolve=>{unlockIntro=resolve;});
    const introArrived=new Promise(resolve=>{introRequest=resolve;});
    await a.route('**/api/hotel',async route=>{introRequest();await introGate;await route.abort('failed');},{times:1});
    await clickButton(a,'Synchroniser');await introArrived;
    const frozen=await a.evaluate(()=>MonsterHotel.introGeometry());
    assert.ok(frozen);
    await a.mouse.click(1100,650);await a.waitForTimeout(500);
    assert.deepEqual(await a.evaluate(()=>MonsterHotel.introGeometry()),frozen,'intro freezes during navigation');
    unlockIntro();await a.waitForFunction(()=>!MonsterHotel.isNavigating);
    await a.keyboard.press('Escape');
    for (let i = 0; i < 3; i++) { await a.mouse.click(1100, 650); await a.waitForTimeout(2200); }
    await a.screenshot({ path: `${shots}/${browserName}-color-choice.png` });
    const prepared = a.waitForResponse(r => r.url().endsWith('/api/commands') && r.request().method() === 'POST' && r.request().postDataJSON().command.tag === 'DoPrepareHotel', {timeout:30000});
    await a.mouse.click(1100, 650);
    const preparedResult = await (await prepared).json();
    assert.equal(preparedResult.ok, true);
    assert.ok(preparedResult.state.flags.includes('prepare'));
    assert.ok(preparedResult.state.clients.length > 0);
    const capability = await a.evaluate(() => ({ogg:document.createElement('audio').canPlayType('audio/ogg; codecs="vorbis"'),
      hasAudioContext:!!(window.AudioContext || window.webkitAudioContext)}));
    await a.waitForFunction(() => window.__playedAudio.length > 0, null, { timeout: 30000 });
    if (!capability.ogg) {
      await a.waitForFunction(() => window.__playedAudio.some(track => track.src.endsWith('.wav')), null, {timeout:30000});
    }
    if (browserName === 'webkit' && !capability.hasAudioContext) {
      t.diagnostic('WebKit Windows has no AudioContext and fails even standalone valid PCM WAV; actual sound playback is unverified.');
    } else {
      await a.waitForFunction(() => window.__playedAudio.some(audio =>
        Number.isFinite(audio.duration) && audio.duration > 0 && audio.time > 0), null, { timeout: 30000 });
    }
    const tutorial = a.waitForResponse(r => r.url().endsWith('/api/commands') && r.request().method() === 'POST' && r.request().postDataJSON().command.tag === 'DoBeginTutorial', {timeout:45000});
    for (let i = 0; i < 3; i++) { await a.waitForTimeout(2500); await a.mouse.click(1100, 650); }
    const tutorialResult = await (await tutorial).json();
    assert.equal(tutorialResult.ok, true);
    assert.ok(tutorialResult.state.flags.includes('server_tutorial_client1'));
    await a.waitForFunction(() => !Object.keys(sessionStorage).some(k => k.startsWith('mh.pending.')), null, {timeout:30000});
    await a.screenshot({ path: `${shots}/${browserName}-tutorial.png` });
    // Continue through the first two tutorial prompts using the real canvas hitboxes.
    await a.waitForFunction(() => window.MonsterHotel.geometry().tutorial.continueButtons.length > 0, null, { timeout: 45000 });
    let button = await a.evaluate(() => window.MonsterHotel.geometry().tutorial.continueButtons[0]);
    await a.mouse.click(button.x, button.y);
    await a.waitForFunction(y => {
      const buttons=window.MonsterHotel.geometry().tutorial.continueButtons;
      return buttons.length > 0 && Math.abs(buttons[0].y-y)>10;
    }, button.y, { timeout: 20000 });
    button = await a.evaluate(() => window.MonsterHotel.geometry().tutorial.continueButtons[0]);
    await a.mouse.click(button.x, button.y);
    await a.waitForTimeout(9000);
    const installed = a.waitForResponse(r => r.url().endsWith('/api/commands') && r.request().method() === 'POST' && r.request().postDataJSON().command.tag === 'DoInstallClient', { timeout: 25000 });
    const geometry = await a.evaluate(() => window.MonsterHotel.geometry());
    const client = geometry.clients.find(c => c.id === 0), room = geometry.rooms.find(r => r.x === 0 && r.y === 2);
    assert.ok(client && room, 'first client and bedroom are rendered');
    await a.mouse.move(client.center.x, client.center.y);
    await a.mouse.down();
    await a.mouse.move(room.center.x, room.center.y, {steps:30});
    await a.mouse.up();
    const installedResult = await (await installed).json();
    assert.equal(installedResult.ok, true);
    assert.equal(installedResult.state.clients.find(c => c.id === 0).ry, 2);
    await a.screenshot({ path: `${shots}/${browserName}-client-installed.png` });
    await a.reload(); await waitReady(a); await waitOnline(a);
    const saved = await a.evaluate(async () => (await (await fetch('/api/hotel')).json()));
    assert.ok(saved.revision >= tutorialResult.revision);
    assert.ok(saved.state.flags.includes('prepare'));
    assert.ok(saved.state.flags.includes('client1'), 'reloading after installation finishes the first tutorial');
    assert.ok(!saved.state.flags.includes('server_tutorial_client1'));
    // A command attempted during a delayed synchronization must not be sent.
    let releaseSync;
    const gate = new Promise(resolve => { releaseSync = resolve; });
    let intercepted;
    const arrived = new Promise(resolve => { intercepted = resolve; });
    await a.route('**/api/hotel', async route => { intercepted(); await gate; await route.continue(); }, { times:1 });
    let commandCount = 0;
    const countCommand = req => { if (req.url().endsWith('/api/commands')) commandCount++; };
    a.on('request', countCommand);
    await clickButton(a, 'Synchroniser');
    await arrived;
    assert.equal(await a.evaluate(()=>window.MonsterHotel.isNavigating),true);
    const commandsAtLock = commandCount;
    await a.evaluate(() => window.MonsterHotel.command({ tag:'DoClientReady', args:[] }));
    await a.waitForTimeout(500);
    assert.equal(commandCount, commandsAtLock, 'no command while sync holds the game');
    releaseSync();
    await a.waitForTimeout(1500);
    a.off('request', countCommand);
    await clickButton(a, 'Amis');
    await a.locator('input[name=playerId]').fill(String(bob.id));
    await clickButton(a, 'Envoyer une demande');
    await a.getByText('Demande envoyée.').waitFor();
    await clickButton(b, 'Amis'); await clickButton(b, 'Accepter');
    await b.getByText(alice.name, { exact: false }).last().waitFor();
    await clickButton(b, 'Fermer');
    await clickButton(a, 'Fermer'); await clickButton(a, 'Amis');
    await clickButton(a, 'Visiter');
    await a.waitForFunction(() => window.MonsterHotel.info().visiting);
    const visitingState=await a.evaluate(()=>MonsterHotel.snapshot());
    await a.evaluate(()=>MonsterHotel.command({tag:'DoDestroyRoom',args:[0,1]}));
    assert.deepEqual(await a.evaluate(()=>MonsterHotel.snapshot()),visitingState,'visit remains read only');
    await a.screenshot({ path: `${shots}/${browserName}-visit.png` });
    await clickButton(a, 'Mon hôtel');
    await a.waitForFunction(() => !window.MonsterHotel.info().visiting);
    await clickButton(a, 'Amis'); await clickButton(a, 'Offrir');
    await a.locator('input[name=amount]').fill('1');
    // The server commits the gift, but the browser loses its response.
    await a.route('**/api/gifts', async route => {
      await route.fetch();
      await route.abort('failed');
    }, { times:1 });
    await clickButton(a, 'Or');
    await a.waitForFunction(id => sessionStorage.getItem(`mh.social.${id}`) !== null, alice.id);
    await a.reload(); await waitReady(a); await waitOnline(a);
    await a.waitForFunction(id => sessionStorage.getItem(`mh.social.${id}`) === null, alice.id);
    const gifts = await a.evaluate(async () => (await (await fetch('/api/gifts')).json()).gifts);
    assert.equal(gifts.length, 1, 'recovery does not duplicate the committed gift');
    await clickButton(b, 'Cadeaux');
    await clickButton(b, 'Recevoir'); await b.getByText('Reçu', { exact:true }).waitFor();
    await b.reload(); await waitReady(b); await waitOnline(b); await clickButton(b, 'Cadeaux');
    await b.getByText('Reçu', { exact:true }).waitFor();
    assert.deepEqual(errors, []);
    await aContext.close(); await bContext.close();
  } finally { if (browser) await browser.close(); await dev.stop(); }
});
