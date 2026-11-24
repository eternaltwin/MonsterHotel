import { test } from 'node:test';
import assert from 'node:assert/strict';
import net from 'node:net';
import { createServer } from '../../backend/server.mjs';
test('unauthenticated session and cross-origin mutation are rejected', async () => {
  const server = createServer({origin:'http://localhost:3000'}, {}, {});
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const base = `http://127.0.0.1:${server.address().port}`;
    assert.equal((await fetch(base + '/api/session')).status, 401);
    assert.equal((await fetch(base + '/api/auth/register', {method:'POST',headers:{origin:'http://evil.test','content-type':'application/json'},body:'{}'})).status, 403);
  } finally { await new Promise(resolve => server.close(resolve)); }
});
test('aborted request body leaves the server responsive', async () => {
  const server = createServer({origin:'http://localhost:3000'}, {}, {});
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const port=server.address().port, socket=net.createConnection({host:'127.0.0.1',port});
    await new Promise(resolve=>socket.once('connect',resolve));
    await new Promise((resolve,reject)=>socket.write('POST /api/auth/login HTTP/1.1\r\nHost: localhost\r\nOrigin: http://localhost:3000\r\nContent-Length: 1000\r\n\r\n{',error=>error ? reject(error) : resolve()));
    socket.destroy();
    await new Promise(resolve=>socket.once('close',resolve));
    assert.equal((await fetch(`http://127.0.0.1:${port}/api/health`)).status,200);
  } finally { await new Promise(resolve => server.close(resolve)); }
});
test('authentication attempts are limited before password verification', async () => {
  let lookups = 0;
  const server = createServer({origin:'http://localhost:3000'}, {findPlayer: async () => { lookups++; return null; }}, {});
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const url = `http://127.0.0.1:${server.address().port}/api/auth/login`;
    const options = {method:'POST',headers:{origin:'http://localhost:3000','content-type':'application/json'},body:JSON.stringify({name:'someone',password:'badpassword'})};
    for (let i=0; i<10; i++) assert.equal((await fetch(url, options)).status, 401);
    assert.equal((await fetch(url, options)).status, 429);
    assert.equal(lookups, 10);
  } finally { await new Promise(resolve => server.close(resolve)); }
});
test('JSON with prototype keys or excessive nesting is rejected', async () => {
  const server = createServer({origin:'http://localhost:3000'}, {}, {});
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const url = `http://127.0.0.1:${server.address().port}/api/auth/login`;
    const options = {method:'POST',headers:{origin:'http://localhost:3000','content-type':'application/json'}};
    for (const extra of ['{"__proto__":{"polluted":true}}', '['.repeat(40)+'0'+']'.repeat(40)]) {
      const payload = `{"name":"someone","password":"badpassword","extra":${extra}}`;
      assert.equal((await fetch(url,{...options,body:payload})).status,400);
    }
    assert.equal((await fetch(url,{...options,body:JSON.stringify({data:'a'.repeat(70000)})})).status,413);
  } finally { await new Promise(resolve => server.close(resolve)); }
});
