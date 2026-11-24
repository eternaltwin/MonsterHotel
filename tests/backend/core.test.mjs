import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
test('core rejects negative purchases and internal commands without changing state', () => {
  const core = require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb', 'utf8'));
  assert.equal(core.dataVersion(),44);
  const state = core.newHotel(1700000000000);
  const original = JSON.stringify(state);
  for (const command of [
    {tag:'DoBuyItem', args:[{$enum:'Item', tag:'I_Cold', args:[]}, -1, null, null]},
    {tag:'InternalQuestRegen', args:[]},
    {tag:'DoCheat', args:[]},
    {tag:'DoMessagesActions', args:[]},
    {tag:'DoHardCodedMessage', args:['test']},
    {tag:'DoGetSpecialReward', args:['android']},
    {tag:'DoCompleteTutorial',args:['f_happy50']},
    {tag:'DoBeginTutorial',args:['premium']},
    {tag:'DoBuyItem', args:[{$enum:'Item',tag:'I_Money',args:[-100]}, 1]},
    {tag:'DoCreateRoom', args:[0,0,{$enum:'RoomType',tag:'R_Bedroom',args:[42]}]}
  ]) {
    const result = core.execute(state, 1700000000000, command);
    assert.equal(result.ok, false);
    assert.equal(JSON.stringify(state), original);
  }
  const refused = core.execute(state, 1700000001000, {tag:'DoPickGift',args:[0,0]});
  assert.equal(refused.ok, false);
  assert.ok(refused.state);
  assert.ok(Array.isArray(refused.effects));
  const forgedProgress = structuredClone(state); forgedProgress.flags.push('client1','client2');
  assert.equal(core.execute(forgedProgress, 1700000000000, {tag:'DoBeginTutorial',args:['elements']}).ok,false);
  assert.equal(core.execute(forgedProgress, 1700000000000, {tag:'DoBeginTutorial',args:['gems']}).ok,false);
  assert.equal(core.execute(state, 1700000000000, {tag:'DoBeginTutorial',args:['client1']}).ok, false);
  for (const tutorial of ['cold','happy35','happy40','happy45','miniGame','love','vip','custom','laundry','paper','questBuild','buildBank','buildCustoRecycler','buildVipCall','inspect','barStock','quests','sunlight','maxed','laundryPost','bankPost','buildCustoRecyclerPost']) {
    assert.equal(core.execute(state, 1700000000000, {tag:'DoBeginTutorial',args:[tutorial]}).ok, false, tutorial);
  }
  const unlockedLaundry = structuredClone(state); unlockedLaundry.level = 2;
  const laundry = core.execute(unlockedLaundry, 1700000000000, {tag:'DoBeginTutorial',args:['laundry']});
  assert.equal(laundry.ok, true);
  assert.equal(core.execute(laundry.state, 1700000000000, {tag:'DoCompleteTutorial',args:['laundry']}).ok, false);
  const prepared = core.execute(state, 1700000000000, {tag:'DoPrepareHotel',args:[0]});
  const begun = core.execute(prepared.state, 1700000000000, {tag:'DoBeginTutorial',args:['client1']});
  assert.equal(begun.ok, true);
  assert.equal(core.execute(begun.state, 1700000000000, {tag:'DoCompleteTutorial',args:['client1']}).ok, false);
  const installed = core.execute(begun.state, 1700000000000, {tag:'DoInstallClient',args:[0,0,2]});
  assert.equal(installed.ok, true);
  const complete = core.execute(installed.state, 1700000000000, {tag:'DoCompleteTutorial',args:['client1']});
  assert.equal(complete.ok, true);
  const secondBegun = core.execute(complete.state, 1700000000000, {tag:'DoBeginTutorial',args:['client2']});
  assert.equal(secondBegun.ok, true);
  assert.equal(core.execute(secondBegun.state, 1700000000000, {tag:'DoCompleteTutorial',args:['client2']}).ok, false);
  const firstClient = secondBegun.state.clients.find(c => c.id === 0);
  const secondClient = secondBegun.state.clients.find(c => c.id !== 0 && c.emit.tag === firstClient.likes[0].tag);
  const secondInstalled = core.execute(secondBegun.state, 1700000000000, {tag:'DoInstallClient',args:[secondClient.id,1,2]});
  assert.equal(secondInstalled.ok, true);
  const secondComplete = core.execute(secondInstalled.state, 1700000000000, {tag:'DoCompleteTutorial',args:['client2']});
  assert.equal(secondComplete.ok, true);
  const unhappy = structuredClone(secondComplete.state);
  unhappy.clients.find(c => c.id === 0).baseHappiness = -10;
  const gemTutorial = core.execute(unhappy, 1700000000000, {tag:'DoBeginTutorial',args:['gems']});
  assert.equal(gemTutorial.ok, true);
  assert.equal(core.execute(gemTutorial.state, 1700000000000, {tag:'DoCompleteTutorial',args:['gems']}).ok, false);
  const skipped = core.execute(gemTutorial.state, 1700000000000, {tag:'DoSkipClient',args:[0]});
  assert.equal(skipped.ok, true);
  assert.equal(core.execute(skipped.state, 1700000000000, {tag:'DoCompleteTutorial',args:['gems']}).ok, true);
  const sync = core.sync(state, 1700000010000);
  assert.equal(sync.state.lastRealTime, 1700000010000);
  const love = core.visitLove(state, state, 2, 1700000000000);
  assert.equal(love.ok, true);
  assert.equal(core.visitLove(love.state, state, 2, 1700000000000).ok, false);
  const accepted = core.execute(state, 1700000000000, {tag:'DoClientReady',args:[]});
  assert.equal(accepted.ok, true);
  assert.ok(accepted.state);
  assert.ok(Array.isArray(accepted.effects));
});
test('event rewards use server date and cannot be claimed twice', () => {
  const core = require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb', 'utf8'));
  const autumn = Date.UTC(2026, 9, 10, 12), winter = Date.UTC(2026, 11, 25, 12);
  const start = core.newHotel(autumn);
  assert.equal(core.execute(start,autumn,{tag:'DoGetEventReward',args:['ChristmasDay']}).ok,false);
  const reward=core.execute(start,autumn,{tag:'DoGetEventReward',args:['Autumn']});
  assert.equal(reward.ok,true);
  assert.equal(core.execute(reward.state,autumn,{tag:'DoGetEventReward',args:['Autumn']}).ok,false);
  const later=core.execute(start,winter,{tag:'DoGetEventReward',args:['ChristmasDay']});
  assert.equal(later.ok,true);
  assert.equal(core.execute(start,winter,{tag:'DoGetEventReward',args:['Autumn']}).ok,false);
  assert.equal(core.execute(start,autumn,{tag:'DoGetEventReward',args:['unknown']}).ok,false);
});
test('login dates must be valid and cannot change the daily boundary', () => {
  const core = require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb', 'utf8'));
  const now=Date.UTC(2026,9,10,12), state=core.newHotel(now);
  for (const value of ['garbage','2026-99-99 00:00:00','2000-01-01 00:00:00'])
    assert.equal(core.execute(state,now,{tag:'DoLoginPopUps',args:[value]}).ok,false);
  const login=Date.UTC(2026,9,11,12);
  const wall=ms=>new Date(ms).toISOString().slice(0,19).replace('T',' ');
  const first=core.execute(state,login,{tag:'DoLoginPopUps',args:[wall(login+12*3600000)]});
  assert.equal(first.ok,true);
  const second=core.execute(first.state,login+3600000,{tag:'DoLoginPopUps',args:[wall(login-12*3600000)]});
  assert.equal(second.ok,true);
  assert.equal(second.state.lastDaily,first.state.lastDaily);
  assert.equal(second.state.dailyLevel,first.state.dailyLevel);
});

test('premium tutorial completes only after the generator upgrade, including the existing-upgrade skip', () => {
  const core = require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb', 'utf8'));
  const now = 1700000000000, state = core.newHotel(now);
  const boost = state.rooms.find(r => r.type.tag === 'R_StockBoost');
  boost.data = 0;
  const beer = structuredClone(boost);
  beer.type.tag = 'R_StockBeer'; beer.cx = 1;
  state.rooms.push(beer);
  const start = core.execute(state, now, {tag:'DoBeginTutorial',args:['premium']});
  assert.equal(start.ok, true);
  assert.equal(start.state.gems, state.gems + 1);
  assert.equal(core.execute(start.state, now, {tag:'DoCompleteTutorial',args:['premium']}).ok, false);
  const bought = core.execute(start.state, now, {tag:'DoBuyPremium',args:['Booster1']});
  assert.equal(bought.ok, true);
  assert.equal(core.execute(bought.state, now, {tag:'DoCompleteTutorial',args:['premium']}).ok, true);
  const previouslyBought = core.execute(state, now, {tag:'DoBuyPremium',args:['Booster1']});
  assert.equal(previouslyBought.ok, true);
  const skipped = core.execute(previouslyBought.state, now, {tag:'DoBeginTutorial',args:['premium']});
  assert.equal(skipped.ok, true);
  assert.equal(core.execute(skipped.state, now, {tag:'DoCompleteTutorial',args:['premium']}).ok, true);
});

test('beer tutorial requires its available service and a successful visit to the bar', () => {
  const core = require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb','utf8'));
  const now=1700000000000, start=core.newHotel(now);
  assert.equal(core.execute(start,now,{tag:'DoBeginTutorial',args:['beer']}).ok,false);
  const prepared=core.execute(start,now,{tag:'DoPrepareHotel',args:[0]});
  const installed=core.execute(prepared.state,now,{tag:'DoInstallClient',args:[0,0,2]});
  const state=installed.state;
  state.flags.push('barStock');
  const stock=structuredClone(state.rooms.find(r=>r.type.tag==='R_StockBoost'));
  stock.type.tag='R_StockBeer'; stock.cx=1; stock.data=1;
  const bar=structuredClone(stock); bar.type.tag='R_Bar'; bar.cx=2; bar.data=0;
  state.rooms.push(stock,bar);
  const begin=core.execute(state,now,{tag:'DoBeginTutorial',args:['beer']});
  assert.equal(begin.ok,true);
  assert.equal(core.execute(begin.state,now,{tag:'DoCompleteTutorial',args:['beer']}).ok,false);
  const visit=core.execute(begin.state,now,{tag:'DoSendClientToUtilityRoom',args:[0,2,-1,0]});
  assert.equal(visit.ok,true);
  assert.equal(core.execute(visit.state,now,{tag:'DoCompleteTutorial',args:['beer']}).ok,true);
});

test('quest reward tutorial requires the actual reward box to be opened', () => {
  const core=require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb','utf8'));
  const now=1700000000000, state=core.newHotel(now);
  state.flags.push('quests');
  assert.equal(core.execute(state,now,{tag:'DoBeginTutorial',args:['questLoot']}).ok,false);
  const box={$enum:'Item',tag:'I_LunchBoxAll',args:[]}; state.inventory.push(box);
  const begin=core.execute(state,now,{tag:'DoBeginTutorial',args:['questLoot']});
  assert.equal(begin.ok,true);
  assert.equal(core.execute(begin.state,now,{tag:'DoCompleteTutorial',args:['questLoot']}).ok,false);
  const used=core.execute(begin.state,now,{tag:'DoUseItem',args:[box]});
  assert.equal(used.ok,true);
  assert.equal(core.execute(used.state,now,{tag:'DoCompleteTutorial',args:['questLoot']}).ok,true);
  assert.ok(!core.resumeHotel(begin.state,now).state.flags.includes('questLoot'));
  const resumed=core.resumeHotel(used.state,now).state;
  assert.ok(resumed.flags.includes('questLoot'));
  assert.ok(!resumed.flags.includes('server_tutorial_action_questLoot'));
  assert.deepEqual(core.resumeHotel(resumed,now).state.inventory,resumed.inventory);
});

test('booster tutorial requires an actual boost of the empty soda store', () => {
  const core=require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb','utf8'));
  const now=1700000000000, state=core.newHotel(now);
  assert.equal(core.execute(state,now,{tag:'DoBeginTutorial',args:['booster']}).ok,false);
  const stock=structuredClone(state.rooms.find(r=>r.type.tag==='R_StockBoost'));
  stock.type.tag='R_StockBeer'; stock.cx=1; stock.data=0; state.rooms.push(stock);
  const begin=core.execute(state,now,{tag:'DoBeginTutorial',args:['booster']});
  assert.equal(begin.ok,true);
  assert.equal(core.execute(begin.state,now,{tag:'DoCompleteTutorial',args:['booster']}).ok,false);
  const boost=core.execute(begin.state,now,{tag:'DoBoostRoom',args:[1,-1]});
  assert.equal(boost.ok,true);
  assert.equal(core.execute(boost.state,now,{tag:'DoCompleteTutorial',args:['booster']}).ok,true);
});

test('custom tutorials accept applying the requested item or skipping when it is absent', () => {
  const core=require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb','utf8'));
  const now=1700000000000, state=core.newHotel(now);
  state.flags.push('f_custom');
  let begin=core.execute(state,now,{tag:'DoBeginTutorial',args:['custom']});
  assert.equal(begin.ok,true);
  assert.equal(core.execute(begin.state,now,{tag:'DoCompleteTutorial',args:['custom']}).ok,false);
  const used=core.execute(begin.state,now,{tag:'DoUseItemOnRoom',args:[0,1,{$enum:'Item',tag:'I_Texture',args:[0]}]});
  assert.equal(used.ok,true);
  const complete=core.execute(used.state,now,{tag:'DoCompleteTutorial',args:['custom']});
  assert.equal(complete.ok,true);
  begin=core.execute(complete.state,now,{tag:'DoBeginTutorial',args:['custom2']});
  assert.equal(begin.ok,true);
  assert.equal(core.execute(begin.state,now,{tag:'DoCompleteTutorial',args:['custom2']}).ok,false);
  const bed=core.execute(begin.state,now,{tag:'DoUseItemOnRoom',args:[0,1,{$enum:'Item',tag:'I_Bed',args:[0]}]});
  assert.equal(bed.ok,true);
  assert.equal(core.execute(bed.state,now,{tag:'DoCompleteTutorial',args:['custom2']}).ok,true);
  const skip=core.newHotel(now); skip.flags.push('f_custom');
  skip.inventory=skip.inventory.filter(i=>i.tag!=='I_Texture' && i.tag!=='I_Bed');
  const skip1=core.execute(skip,now,{tag:'DoBeginTutorial',args:['custom']});
  const done1=core.execute(skip1.state,now,{tag:'DoCompleteTutorial',args:['custom']});
  assert.equal(done1.ok,true);
  const skip2=core.execute(done1.state,now,{tag:'DoBeginTutorial',args:['custom2']});
  assert.equal(core.execute(skip2.state,now,{tag:'DoCompleteTutorial',args:['custom2']}).ok,true);
});

test('tutorial prerequisites see tasks completed during server catch-up', () => {
  const core=require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb','utf8'));
  const now=1700000000000, state=core.newHotel(now);
  state.inventory.push({$enum:'Item',tag:'I_LunchBoxAll',args:[]});
  state.tasks.push({command:{$enum:'GameCommand',tag:'InternalSetFlag',args:['quests',true]},start:now,end:now+1000});
  assert.equal(core.execute(state,now,{tag:'DoBeginTutorial',args:['questLoot']}).ok,false);
  const later=core.execute(state,now+2000,{tag:'DoBeginTutorial',args:['questLoot']});
  assert.equal(later.ok,true);
  assert.ok(later.state.flags.includes('quests'));
});

test('item and love tutorials require the successful instructed action', () => {
  const core=require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb','utf8'));
  const now=1700000000000, start=core.newHotel(now);
  const empty=structuredClone(start); empty.flags.push('f_items','f_love');
  assert.equal(core.execute(empty,now,{tag:'DoBeginTutorial',args:['items']}).ok,false);
  assert.equal(core.execute(empty,now,{tag:'DoBeginTutorial',args:['love']}).ok,false);
  const prepared=core.execute(start,now,{tag:'DoPrepareHotel',args:[0]});
  const installed=core.execute(prepared.state,now,{tag:'DoInstallClient',args:[0,0,2]});
  const state=installed.state; state.flags.push('f_items','f_love');
  const itemBegin=core.execute(state,now,{tag:'DoBeginTutorial',args:['items']});
  assert.equal(itemBegin.ok,true);
  assert.equal(core.execute(itemBegin.state,now,{tag:'DoCompleteTutorial',args:['items']}).ok,false);
  const item=core.execute(itemBegin.state,now,{tag:'DoUseItemOnRoom',args:[0,2,{$enum:'Item',tag:'I_Odor',args:[]}]});
  assert.equal(item.ok,true);
  assert.equal(core.execute(item.state,now,{tag:'DoCompleteTutorial',args:['items']}).ok,true);
  const loveBegin=core.execute(state,now,{tag:'DoBeginTutorial',args:['love']});
  assert.equal(loveBegin.ok,true);
  assert.equal(core.execute(loveBegin.state,now,{tag:'DoCompleteTutorial',args:['love']}).ok,false);
  const love=core.execute(loveBegin.state,now,{tag:'DoGiveLove',args:[0]});
  assert.equal(love.ok,true);
  assert.equal(core.execute(love.state,now,{tag:'DoCompleteTutorial',args:['love']}).ok,true);
});

test('mini-game tutorial requires a sleeping client and the mini-game action', () => {
  const core=require('../../out/server/core.cjs').MonsterHotelCore;
  core.init(readFileSync('res/data/data.cdb','utf8'));
  const now=1700000000000, initial=core.newHotel(now);
  const prepared=core.execute(initial,now,{tag:'DoPrepareHotel',args:[0]});
  const installed=core.execute(prepared.state,now,{tag:'DoInstallClient',args:[0,0,2]});
  const state=installed.state; state.flags.push('f_miniGame');
  state.miniGameCid=0; state.miniGameDate=now;
  const begin=core.execute(state,now,{tag:'DoBeginTutorial',args:['miniGame']});
  assert.equal(begin.ok,true);
  assert.equal(core.execute(begin.state,now,{tag:'DoCompleteTutorial',args:['miniGame']}).ok,false);
  const play=core.execute(begin.state,now,{tag:'DoMiniGame',args:[0]});
  assert.equal(play.ok,true);
  assert.equal(core.execute(play.state,now,{tag:'DoCompleteTutorial',args:['miniGame']}).ok,true);
});
