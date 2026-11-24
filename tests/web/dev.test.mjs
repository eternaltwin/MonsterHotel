import { test } from 'node:test';
import assert from 'node:assert/strict';
import { startDev } from '../../tools/dev.mjs';

test('development server serves the game and retains accounts after PostgreSQL restart', {timeout: 60000}, async () => {
  let dev = await startDev({ temporary: true, quiet: true });
  const dir = dev.databaseDir;
  const credentials = {name:'PersistentPlayer',password:'a-correct-password'};
  async function auth(route) {
    return fetch(`${dev.origin}/api/auth/${route}`, {method:'POST',headers:{'content-type':'application/json',origin:dev.origin},body:JSON.stringify(credentials)});
  }
  try {
    assert.equal((await fetch(`${dev.origin}/api/health`)).status, 200);
    assert.match(await (await fetch(dev.origin)).text(), /Monster Hotel/);
    const asset=await fetch(dev.origin+'/res.pak');
    assert.ok(Number(asset.headers.get('content-length'))>0);
    const etag=asset.headers.get('etag');
    assert.ok(etag);
    await asset.body.cancel();
    const cached=await fetch(dev.origin+'/res.pak',{headers:{'if-none-match':etag}});
    assert.equal(cached.status,304);
    assert.equal(await cached.text(),'');
    assert.equal((await auth('register')).status, 200);
    await dev.stop();
    dev = await startDev({ temporary:true, databaseDir:dir, quiet:true });
    const login = await auth('login');
    assert.equal(login.status, 200);
    assert.equal((await login.json()).player.name, credentials.name);
  } finally { await dev.stop(); }
});
