import {test} from "node:test";
import assert from "node:assert/strict";
import {randomBytes,randomUUID} from "node:crypto";
import {call,ok,fail,name,invite,wait} from "./client.mjs";

test("v2.11 free water: 10/4/1.6%p, three per day, cap 30%, charged once",{timeout:60000},async()=>{
  const token=ok(await call("/v1/auth/session",{body:{provider:"guest",credential:randomBytes(32).toString("base64url"),platform:"android",invite}})).session.access_token;
  ok(await call("/v1/players/register",{token,body:{name:name()}}));
  let pantry=ok(await call("/v1/pantry",{token}));
  assert.equal(pantry.water.remaining,3);
  assert.equal(pantry.products.find(x=>x.id==="snack-1").blocked_reason,"ABOVE_WATER_THRESHOLD");
  assert.equal(pantry.products.find(x=>x.id==="snack-6").gain_hp_u,240000);
  const water=(player,key)=>call("/v1/pantry/purchases",{token,key,body:{revision:player.revision,product_id:"snack-1"}});
  fail(await water(pantry.player),422,"ABOVE_WATER_THRESHOLD");

  // 오분류로 체력만 낮춘 뒤 중단한다. 0.5%p씩 차감한다.
  const drain=async count=>{
    const b=ok(await call("/v1/briefing",{token}));
    const s=ok(await call("/v1/shifts/prepare",{token,body:{revision:b.player.revision,offer_id:b.offer.offer_id}})),id=s.shift_id;
    const started=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:s.player.revision,prepare_token:id}}));
    const item=started.checkpoint.board[0],target=item.category==="fruit"?"toy":"fruit";
    let seq=0;
    while(seq<count){
      const events=Array.from({length:Math.min(48,count-seq)},(_,i)=>({seq:seq+i+1,elapsed_ms:130*(seq+i+1),type:"sorting_drop",item_ids:[item.id],target,path:[[item.x,item.y]]}));
      // 분류 속도 하한에 맞춰 실제 시간만큼 기다린다.
      await wait(Math.max(0,Date.parse(started.started_at)+events.at(-1).elapsed_ms-Date.now()));
      ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:seq,events}}));
      seq+=events.length;
    }
    return ok(await call("/v1/shifts/"+id+"/abandon",{token,body:{from_seq:seq,events:[],reason:"interrupted"}})).player;
  };
  let p=await drain(126);
  assert.equal(p.health_u,120000);
  const key=randomUUID(),before=p;
  let r=ok(await water(before,key));
  assert.deepEqual([r.after_hp_u,r.water_remaining,r.spent_krw],[220000,2,0]);
  assert.equal(ok(await water(before,key)).player.revision,r.player.revision);
  assert.equal(ok(await call("/v1/pantry",{token})).water.remaining,2);
  // 같은 revision의 동시 요청은 한 잔만 성공한다.
  const race=await Promise.all([water(r.player),water(r.player)]);
  assert.deepEqual(race.map(x=>x.status).sort(),[200,409]);
  r=ok(race.find(x=>x.status===200));
  assert.deepEqual([r.after_hp_u,r.water_remaining],[260000,1]);
  r=ok(await water(r.player));
  assert.deepEqual([r.after_hp_u,r.water_remaining],[276000,0]);
  const {ads}=ok(await call("/v1/bootstrap")).features;
  if(!ads.rest){
    // 광고도 살 수 있는 간식도 없으면 하루 한 번 30%까지 채운다.
    const last=ok(await call("/v1/pantry",{token}));
    assert.deepEqual([last.water.emergency_available,last.products.find(x=>x.id==="snack-1").gain_hp_u],[true,24000]);
    r=ok(await water(r.player));
    assert.deepEqual([r.after_hp_u,r.emergency,r.water_remaining],[300000,true,0]);
    p=await drain(2);
    assert.equal(ok(await call("/v1/pantry",{token})).water.emergency_available,false);
    fail(await water(p),422,"WATER_LIMIT");
    return;
  }
  fail(await water(r.player),422,"WATER_LIMIT");
  pantry=ok(await call("/v1/pantry",{token}));
  const card=pantry.products.find(x=>x.id==="snack-1");
  assert.deepEqual([pantry.water.remaining,card.gain_hp_u,card.available,card.blocked_reason],[0,0,false,"WATER_LIMIT"]);
});
