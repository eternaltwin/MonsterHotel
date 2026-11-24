import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile, mkdtemp, mkdir, cp } from 'node:fs/promises';
import { createRequire, syncBuiltinESMExports } from 'node:module';
import net from 'node:net';
import pg from 'pg';
import { createRepository, postgresDatabase } from '../../backend/repository.mjs';
import { createServer } from '../../backend/server.mjs';
const child=createRequire(import.meta.url)('node:child_process');
const originalSpawn=child.spawn;
child.spawn=(file,args,options={})=>originalSpawn(file,args,{...options,windowsHide:true});
const os=createRequire(import.meta.url)('node:os');
if (process.platform === 'win32') os.userInfo=()=>({uid:-1});
syncBuiltinESMExports();
const {default:EmbeddedPostgres}=await import('embedded-postgres');
const core=createRequire(import.meta.url)('../../out/server/core.cjs').MonsterHotelCore;
core.init(await readFile('res/data/data.cdb','utf8'));
async function freePort() { const s=net.createServer(); await new Promise(r=>s.listen(0,'127.0.0.1',r)); const n=s.address().port; await new Promise(r=>s.close(r)); return n; }
test('PostgreSQL persists commands, serializes retries and protects friend gifts', async () => {
  await mkdir('out/backend-tests',{recursive:true});
  const port=await freePort(); const dir=await mkdtemp('out/backend-tests/db-');
  let cluster=new EmbeddedPostgres({databaseDir:dir,user:'monster',password:'local-test-only',port,persistent:true,createPostgresUser:false,initdbFlags:['--encoding=UTF8'],postgresFlags:['-h','127.0.0.1'],onLog:()=>{},onError:()=>{}});
  installWindowsStop(cluster,dir);
  let pool,server,started=false;
  try {
    await cluster.initialise(); await cluster.start(); started=true;
    pool=new pg.Pool({host:'127.0.0.1',port,user:'monster',password:'local-test-only',database:'postgres'});
    await pool.query(await readFile('db/001_initial.sql','utf8'));
    const legacyPlayer=(await pool.query("INSERT INTO players(name,password_hash) VALUES('Legacy','x') RETURNING id")).rows[0];
    const legacyState=core.newHotel(Date.now());
    await pool.query('INSERT INTO hotels(player_id,state,revision) VALUES($1,$2,7)',[legacyPlayer.id,JSON.stringify(legacyState)]);
    const runtimePort=await freePort(), runtimeOrigin=`http://127.0.0.1:${runtimePort}`;
    const runtime=child.spawn(process.execPath,['backend/main.mjs'],{windowsHide:true,stdio:'pipe',env:{...process.env,DATABASE_URL:`postgres://monster:local-test-only@127.0.0.1:${port}/postgres`,MH_ORIGIN:runtimeOrigin,MH_PORT:String(runtimePort)}});
    try {
      let status; for(let i=0;i<50;i++) {try {status=await fetch(runtimeOrigin+'/api/health'); break;} catch {await new Promise(r=>setTimeout(r,100));}}
      assert.equal(status?.status,200);
      const health=await status.json(); assert.equal(health.contractVersion,1); assert.equal(health.dataVersion,44);
    } finally {runtime.kill(); await new Promise(resolve=>runtime.once('exit',resolve));}
    const migrated=(await pool.query('SELECT state,revision,data_version FROM hotels WHERE player_id=$1',[legacyPlayer.id])).rows[0];
    assert.equal(migrated.data_version,44); assert.equal(Number(migrated.revision),7); assert.deepEqual(migrated.state,legacyState);
    await pool.query("INSERT INTO schema_migrations(version,checksum) VALUES(3,'future')");
    const futureRuntime=child.spawn(process.execPath,['backend/main.mjs'],{windowsHide:true,stdio:'pipe',env:{...process.env,DATABASE_URL:`postgres://monster:local-test-only@127.0.0.1:${port}/postgres`,MH_ORIGIN:runtimeOrigin,MH_PORT:String(runtimePort)}});
    let startupError=''; futureRuntime.stderr.on('data',chunk=>startupError+=chunk);
    const futureExit=await new Promise(resolve=>futureRuntime.once('exit',resolve));
    assert.notEqual(futureExit,0); assert.match(startupError,/unknown, missing or changed migration 3/);
    assert.equal((await pool.query('SELECT COUNT(*)::integer AS n FROM schema_migrations')).rows[0].n,3);
    await pool.query('DELETE FROM schema_migrations WHERE version=3');
    const repo=createRepository(postgresDatabase(pool));
    await pool.query('UPDATE hotels SET data_version=45 WHERE player_id=$1',[legacyPlayer.id]);
    await assert.rejects(repo.hotel(legacyPlayer.id,core),{status:409,message:'unsupported_data_version'});
    await assert.rejects(repo.command(legacyPlayer.id,{requestId:'future_request_123456',revision:7,command:{tag:'DoPing',args:[]}},core),{status:409,message:'unsupported_data_version'});
    const future=(await pool.query('SELECT state,revision,data_version FROM hotels WHERE player_id=$1',[legacyPlayer.id])).rows[0];
    assert.equal(future.data_version,45); assert.equal(Number(future.revision),7); assert.deepEqual(future.state,legacyState);
    const webPort=await freePort(),origin=`http://127.0.0.1:${webPort}`;
    server=createServer({origin},repo,core); await new Promise(r=>server.listen(webPort,'127.0.0.1',r));
    const json={'content-type':'application/json',origin};
    const registration=await fetch(origin+'/api/auth/register',{method:'POST',headers:json,body:JSON.stringify({name:'Carol',password:'correct horse battery'})});
    assert.equal(registration.status,200); const session=await registration.json(); const cookie=registration.headers.get('set-cookie').split(';')[0];
    assert.equal((await fetch(origin+'/api/session',{headers:{cookie}})).status,200);
    const hotelReply=await fetch(origin+'/api/hotel',{headers:{cookie}}); const hotelData=await hotelReply.json();
    assert.equal(hotelData.contractVersion,1); assert.equal(hotelData.dataVersion,44);
    assert.equal((await fetch(origin+'/api/commands',{method:'POST',headers:{...json,cookie},body:'{}'})).status,403);
    assert.equal((await fetch(origin+'/api/commands',{method:'POST',headers:{...json,cookie,'x-csrf-token':session.csrf,origin:'http://evil.test'},body:'{}'})).status,403);
    assert.equal((await fetch(origin+'/api/auth/logout',{method:'POST',headers:{...json,cookie,'x-csrf-token':session.csrf},body:'{}'})).status,200);
    assert.equal((await fetch(origin+'/api/session',{headers:{cookie}})).status,401);
    assert.equal((await fetch(origin+'/api/auth/login',{method:'POST',headers:json,body:JSON.stringify({name:'Carol',password:'wrong password'})})).status,401);
    const login=await fetch(origin+'/api/auth/login',{method:'POST',headers:json,body:JSON.stringify({name:'Carol',password:'correct horse battery'})}); assert.equal(login.status,200);
    const a=await repo.register('Alice','hash',core.newHotel(Date.now()));
    const b=await repo.register('Bobby','hash',core.newHotel(Date.now()));
    await assert.rejects(postgresDatabase(pool).transaction(async tx=>{await tx.query('UPDATE hotels SET revision=99 WHERE player_id=$1',[a.id]); throw new Error('rollback');}),/rollback/);
    assert.equal((await repo.hotel(a.id)).revision,0);
    const h=await repo.hotel(a.id);
    const request={requestId:'request_id_123456789',revision:h.revision,command:{tag:'DoClientReady',args:[]}};
    const [x,y]=await Promise.all([repo.command(a.id,request,core),repo.command(a.id,request,core)]);
    assert.deepEqual(x,y); assert.equal(x.ok,true); assert.equal(x.revision,1);
    assert.deepEqual(await repo.command(a.id,{command:{args:[],tag:'DoClientReady'},revision:h.revision,requestId:request.requestId},core),x);
    await assert.rejects(repo.command(a.id,{...request,command:{tag:'DoPing',args:[]}},core),{status:409});
    await assert.rejects(repo.visit(a.id,b.id),{status:403});
    await repo.friendRequest(a.id,b.id); await repo.friendAccept(b.id,a.id);
    const mixed={requestId:'mixed_request_123456',revision:(await repo.hotel(a.id)).revision,command:{tag:'DoPing',args:[]},toPlayerId:String(b.id),kind:'gold',amount:1};
    await repo.command(a.id,mixed,core);
    await assert.rejects(repo.sendGift(a.id,mixed),{status:409});
    const targetBeforeLove=await repo.hotel(b.id);
    const loveInput={requestId:'visit_love_12345678'};
    const [love1,love2]=await Promise.all([repo.visitLove(a.id,b.id,loveInput,core),repo.visitLove(a.id,b.id,loveInput,core)]);
    assert.deepEqual(love1,love2); assert.equal(love1.ok,true);
    assert.equal((await repo.hotel(b.id)).revision,targetBeforeLove.revision);
    assert.equal((await repo.visitLove(a.id,b.id,{requestId:'visit_love_87654321'},core)).error,'cooldown');
    const oldB=await repo.hotel(b.id); const later=oldB.state.lastRealTime+60000;
    const synced=await repo.hotel(b.id,core,()=>later); assert.equal(synced.state.lastRealTime,later);
    const laterVisit=later+60000; const advancedVisit=await repo.visit(a.id,b.id,core,()=>laterVisit);
    assert.equal(advancedVisit.state.lastRealTime,laterVisit); assert.equal((await repo.hotel(b.id)).state.lastRealTime,later);
    assert.equal((await repo.command(b.id,{requestId:'owner_after_visit_1234',revision:synced.revision,command:{tag:'DoPing',args:[]}},core)).ok,true);
    const visit=await repo.visit(a.id,b.id); assert.deepEqual(visit.state.messages,[]); assert.equal(visit.state.gems,0);
    await assert.rejects(repo.sendGift(a.id,{requestId:'gift_invalid_123456',toPlayerId:String(b.id),kind:'constructor',amount:1}),{status:400});
    const before=await repo.hotel(a.id), giftInput={requestId:'gift_request_123456',toPlayerId:String(b.id),kind:'gold',amount:2};
    const [gift,gift2]=await Promise.all([repo.sendGift(a.id,giftInput),repo.sendGift(a.id,giftInput)]);
    assert.deepEqual(gift,gift2); assert.equal((await repo.hotel(a.id)).state.money,before.state.money-2);
    const beforeB=await repo.hotel(b.id), claim={requestId:'gift_claim_12345678'};
    const [claim1,claim2]=await Promise.all([repo.claimGift(b.id,gift.gift.id,claim),repo.claimGift(b.id,gift.gift.id,claim)]);
    assert.deepEqual(claim1,claim2); assert.equal((await repo.hotel(b.id)).state.money,beforeB.state.money+2);
    await assert.rejects(repo.claimGift(a.id,gift.gift.id,{requestId:'other_claim_12345678'}),{status:404});
    const bCurrent=await repo.hotel(b.id); const loveLimit=core.maxLove(bCurrent.state);
    await pool.query("UPDATE hotels SET state=jsonb_set(state,'{love}',to_jsonb($2::integer)) WHERE player_id=$1",[a.id,2]);
    await pool.query("UPDATE hotels SET state=jsonb_set(state,'{love}',to_jsonb($2::integer)) WHERE player_id=$1",[b.id,loveLimit]);
    const loveGift=await repo.sendGift(a.id,{requestId:'love_gift_12345678',toPlayerId:String(b.id),kind:'love',amount:1});
    await assert.rejects(repo.claimGift(b.id,loveGift.gift.id,{requestId:'love_claim_1234567'},core),{status:409});
    assert.equal((await repo.gifts(b.id)).gifts.find(g=>g.id===loveGift.gift.id).claimed,false);
    await pool.query("INSERT INTO gifts(sender,recipient,kind,amount,claimed) SELECT $1,$2,'gold',1,true FROM generate_series(1,101)",[a.id,b.id]);
    assert.equal((await repo.gifts(b.id)).gifts[0].id,loveGift.gift.id,'unclaimed gift remains reachable after 100 newer entries');
    await pool.end(); pool=null; await cluster.stop(); started=false;
    // Restore a stopped PostgreSQL cluster to a separate directory, as on a new host.
    const restoredDir=await mkdtemp('out/backend-tests/restored-');
    await cp(dir,restoredDir,{recursive:true});
    const restoredCluster=new EmbeddedPostgres({databaseDir:restoredDir,user:'monster',password:'local-test-only',port,persistent:true,createPostgresUser:false,postgresFlags:['-h','127.0.0.1'],onLog:()=>{},onError:()=>{}});
    cluster=restoredCluster;
    installWindowsStop(cluster,restoredDir);
    await cluster.start(); started=true;
    pool=new pg.Pool({host:'127.0.0.1',port,user:'monster',password:'local-test-only',database:'postgres'});
    const reloaded=createRepository(postgresDatabase(pool));
    assert.equal((await reloaded.hotel(b.id)).state.money,beforeB.state.money+2);
    assert.equal((await reloaded.gifts(b.id)).gifts[0].id,loveGift.gift.id);
    assert.ok((await reloaded.friends(a.id)).friends.some(friend=>friend.id===b.id));
  } finally { if(server) await new Promise(r=>server.close(r)); if(pool) await pool.end(); if(started) await cluster.stop(); }
});

function installWindowsStop(cluster,dir) {
  if (process.platform !== 'win32') return;
  cluster.stop = async function () {
    if (!this.process) return;
    const exited=new Promise(resolve=>this.process.once('exit',resolve));
    const ctl=child.spawn('node_modules/@embedded-postgres/windows-x64/native/bin/pg_ctl.exe',
      ['stop','-D',dir,'-m','fast','-w'],{windowsHide:true,stdio:'ignore'});
    await new Promise((resolve,reject)=>{
      ctl.once('error',reject);
      ctl.once('exit',code=>code===0?resolve():reject(new Error('pg_ctl stop failed')));
    });
    await exited;
    this.process=undefined;
  };
}
