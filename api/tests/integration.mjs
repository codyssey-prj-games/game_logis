import {readFileSync} from "node:fs";
import {test} from "node:test";
import assert from "node:assert/strict";
import {randomBytes,randomUUID} from "node:crypto";

const base=process.env.LOGIS_TEST_BASE ?? "http://127.0.0.1:8787";
const remote=base==="https://logis-api-trial.smong2.workers.dev";
if(!remote&&!/^http:\/\/(localhost|127\.0\.0\.1|\[::1\])(:[0-9]+)?$/.test(base)) throw Error("Use a local or designated trial Worker");
const invite=remote?JSON.parse(readFileSync(new URL("../.env.trial.json",import.meta.url),"utf8")).TRIAL_INVITE:undefined;
if(remote&&(!invite||typeof invite!=="string")) throw Error("Missing trial invite");
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
async function call(path,{token,body,key=randomUUID(),method=body===undefined?"GET":"POST"}={}){
  const headers={};
  if(token)headers.Authorization="Bearer "+token;
  if(method==="POST"){
    headers["Content-Type"]="application/json";
    headers["Idempotency-Key"]=key;
  }
  const res=await fetch(base+path,{method,headers,redirect:"error",body:body===undefined?undefined:JSON.stringify(body)});
  if(!res.headers.get("content-type")?.includes("application/json")) throw Error(method+" "+path+" HTTP "+res.status+" (non-JSON)");
  return {status:res.status,body:await res.json(),key,path};
}
const ok=r=>{assert.equal(r.status,200,r.path+" HTTP "+r.status+" "+(r.body.error?.code??""));return r.body.data;};
const fail=(r,status,code)=>{assert.equal(r.status,status,r.path+" HTTP "+r.status+" "+(r.body.error?.code??""));assert.equal(r.body.error.code,code);};
const name=()=> "qa"+randomBytes(3).toString("hex").slice(0,5);

test("free-plan Worker and D1: account, screens, atomic economy, replay, and idempotent settlement",{timeout:90000},async()=>{
  assert.equal(ok(await call("/health")).ok,true);
  assert.equal(ok(await call("/v1/bootstrap")).session.authenticated,false);
  fail(await call("/v1/lobby"),401,"AUTH_REQUIRED");
  const credential=randomBytes(32).toString("base64url"),authKey=randomUUID();
  const authBody={provider:"guest",credential,platform:"android",invite};
  if(remote) fail(await call("/v1/auth/session",{body:{...authBody,invite:undefined}}),403,"INVALID_INVITE");
  const auth=ok(await call("/v1/auth/session",{body:authBody,key:authKey}));
  const repeated=ok(await call("/v1/auth/session",{body:authBody,key:authKey}));
  assert.ok(auth.session.access_token&&auth.session.access_token===repeated.session.access_token);
  const token=auth.session.access_token;
  const nick=name(),registrationKey=randomUUID();
  const registration=ok(await call("/v1/players/register",{token,body:{name:nick},key:registrationKey}));
  assert.equal(registration.player.completed_shifts,0);
  assert.equal(registration.player.balance_krw,1200);
  assert.deepEqual(registration.player.equipped_ids,["G00"]);
  assert.equal(ok(await call("/v1/players/register",{token,body:{name:nick},key:registrationKey})).player.id,registration.player.id);
  fail(await call("/v1/players/register",{token,body:{name:name()},key:registrationKey}),409,"KEY_CONFLICT");
  assert.equal(ok(await call("/v1/operations/"+registrationKey,{token})).status,"succeeded");

  const other=ok(await call("/v1/auth/session",{body:{...authBody,credential:randomBytes(32).toString("base64url")}})).session.access_token;
  fail(await call("/v1/players/register",{token:other,body:{name:nick}}),422,"DUPLICATE_NAME");
  ok(await call("/v1/players/register",{token:other,body:{name:name()}}));
  fail(await call("/v1/operations/"+registrationKey,{token:other}),404,"OPERATION_NOT_FOUND");

  let p=ok(await call("/v1/lobby",{token})).player;
  assert.equal(p.revision,1);
  assert.equal(ok(await call("/v1/badge",{token})).photos.length,18);
  assert.equal(ok(await call("/v1/locker",{token})).items.length,54);
  assert.equal(ok(await call("/v1/pantry",{token})).products.length,20);
  assert.equal(ok(await call("/v1/growth",{token})).policy_status,"pending");
  assert.equal(ok(await call("/v1/rankings?category=delivery&period=weekly",{token})).category,"delivery");
  fail(await call("/v1/players/profile",{token,body:{revision:p.revision,photo_id:"6C"}}),422,"LOCKED_ITEM");
  p=ok(await call("/v1/players/profile",{token,body:{revision:p.revision,photo_id:"1B"}})).player;
  assert.equal(p.photo_id,"1B");

  // Two independent purchases based on one revision must never both commit.
  const attempts=await Promise.all([call("/v1/pantry/purchases",{token,body:{revision:p.revision,product_id:"snack-2"}}), call("/v1/pantry/purchases",{token,body:{revision:p.revision,product_id:"snack-2"}})]);
  assert.deepEqual(attempts.map(r=>r.status).sort(),[200,409]);
  p=ok(attempts.find(r=>r.status===200)).player;
  assert.equal(p.balance_krw,700);
  assert.equal(p.health_u,800000);
  fail(await call("/v1/pantry/purchases",{token,body:{revision:p.revision,product_id:"snack-4"}}),422,"INSUFFICIENT_FUNDS");

  const requestAd=await call("/v1/rest/requests",{token,body:{revision:p.revision,selected_reward_hp_u:100000}});
  if(!remote&&requestAd.status===200){
    const ad=ok(requestAd);
    fail(await call("/v1/rest/claim",{token,body:{claim_id:ad.claim_id,provider_verification:"fake"}}),422,"AD_NOT_VERIFIED");
    const adKey=randomUUID(),claim={claim_id:ad.claim_id,provider_verification:"local-test-only"};
    p=ok(await call("/v1/rest/claim",{token,body:claim,key:adKey})).player;
    assert.equal(p.health_u,900000);
    assert.equal(ok(await call("/v1/rest/claim",{token,body:claim,key:adKey})).player.revision,p.revision);
    fail(await call("/v1/rest/claim",{token,body:claim}),422,"AD_NOT_VERIFIED");
  }else fail(requestAd,422,"AD_NOT_CONFIGURED");
  const prepare=async()=>{
    const b=ok(await call("/v1/briefing",{token}));
    assert.equal(b.can_start,true);
    return ok(await call("/v1/shifts/prepare",{token,body:{revision:b.player.revision,offer_id:b.offer.offer_id}}));
  };
  let shift=await prepare();
  fail(await call("/v1/shifts/"+shift.shift_id,{token:other}),404,"SHIFT_NOT_FOUND");
  assert.equal(ok(await call("/v1/shifts/"+shift.shift_id+"/cancel",{token,body:{reason:"cancel"}})).status,"cancelled");
  shift=await prepare();
  let id=shift.shift_id;
  let start=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:shift.player.revision,prepare_token:id}}));
  assert.equal(start.status,"active");
  fail(await call("/v1/pantry/purchases",{token,body:{revision:start.player.revision,product_id:"snack-2"}}),409,"SHIFT_LOCKED");
  let board=start.checkpoint.board;
  const events=Array.from({length:4},(_,y)=>{
    const items=board.filter(x=>x.y===y).sort((a,b)=>a.x-b.x);
    return {seq:y+1,elapsed_ms:100*(y+1),type:"sorting_drop",item_ids:items.map(x=>x.id),target:items[0].category,path:items.map(x=>[x.x,x.y])};
  });
  fail(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:0,events:[{...events[0],item_ids:["fake"]}]}}),422,"INVALID_EVENT");
  const ckKey=randomUUID(),payload={from_seq:0,events};
  let ck=ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:payload,key:ckKey}));
  assert.equal(ck.checkpoint.delivered,20);
  assert.equal(ck.accepted_seq,4);
  assert.equal(ck.player.health_u,start.player.health_u-18000);
  assert.equal(ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:payload,key:ckKey})).player.health_u,ck.player.health_u);
  assert.equal(ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:payload})).checkpoint.delivered,20);
  const savedShift=ok(await call("/v1/shifts/"+id,{token})).shift;
  assert.equal(savedShift.accepted_seq,4);
  assert.equal(savedShift.checkpoint.delivered,20);
  const sortingID=id;
  const ending={from_seq:4,events:[],end_reason:"time_limit",client_metrics:{elapsed_ms:30000}};
  fail(await call("/v1/shifts/"+id+"/finish",{token,body:ending}),422,"INVALID_EVENT");
  await wait(Math.max(0,Date.parse(start.started_at)+30100-Date.now()));
  const finishKey=randomUUID();
  const settled=ok(await call("/v1/shifts/"+id+"/finish",{token,body:ending,key:finishKey}));
  assert.equal(settled.status,"settled");
  assert.equal(settled.result.wages.total_krw,29000);
  assert.equal(settled.player.completed_shifts,1);
  assert.equal(settled.player.balance_krw,29700);
  assert.equal(ok(await call("/v1/shifts/"+id+"/finish",{token,body:ending,key:finishKey})).player.balance_krw,29700);
  assert.equal(ok(await call("/v1/shifts/"+id+"/finish",{token,body:ending})).result.id,settled.result.id);
  assert.equal(ok(await call("/v1/shifts/"+id+"/result",{token})).result.id,settled.result.id);
  const rank=ok(await call("/v1/rankings?category=delivery&period=all",{token}));
  assert.equal(rank.my_rank.metric_value,20);

  p=settled.player;
  p=ok(await call("/v1/gear/purchases",{token,body:{revision:p.revision,item_id:"H01"}})).player;
  assert.ok(p.owned_ids.includes("H01"));
  p=ok(await call("/v1/gear/equipment",{token,body:{revision:p.revision,equipped_ids:["G00","H01"]}})).player;
  assert.deepEqual(p.equipped_ids,["G00","H01"]);
  assert.equal(ok(await call("/v1/rankings?category=collection&period=all",{token})).my_rank.metric_value,1);

  shift=await prepare();
  id=shift.shift_id;
  start=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:shift.player.revision,prepare_token:id}}));
  assert.equal(start.shift.mode,"outbound_only");
  const abandoned=ok(await call("/v1/shifts/"+id+"/abandon",{token,body:{from_seq:0,events:[],reason:"interrupted"}}));
  assert.equal(abandoned.player.completed_shifts,1);
  assert.equal(abandoned.discarded_result,true);
  p=ok(await call("/v1/pantry/purchases",{token,body:{revision:abandoned.player.revision,product_id:"snack-11"}})).player;
  assert.equal(p.alcohol_pending,true);
  shift=await prepare();id=shift.shift_id;
  start=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:shift.player.revision,prepare_token:id}}));
  assert.equal(start.player.alcohol_pending,false);
  assert.equal(start.shift.rule_version,"trial-api-2026-12-24");
  assert.equal(start.shift.stamina_cost.outbound_u,3500);
  assert.ok(start.shift.box_schedule.every((b,i,a)=>!i||b.junction_ms-a[i-1].junction_ms===1350));
  const box=start.shift.box_schedule[0];
  const wrong=[];
  if(box.route==="dock_01") wrong.push({seq:1,elapsed_ms:100,type:"switch_toggle"});
  wrong.push({seq:wrong.length+1,elapsed_ms:box.junction_ms,type:"outbound_judgement",box_id:box.id});
  ck=ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:0,events:wrong}}));
  assert.equal(ck.checkpoint.terminal_reason,"alcohol");
  const result=ok(await call("/v1/shifts/"+id+"/finish",{token,body:{from_seq:ck.accepted_seq,events:[],end_reason:"alcohol",client_metrics:{}}}));
  assert.equal(result.result.end_reason,"alcohol");
  assert.equal(result.player.completed_shifts,2);
  const restored=ok(await call("/v1/auth/session",{body:authBody}));
  const newSession={token:restored.session.access_token};
  assert.ok(newSession.token&&newSession.token!==token);
  const player=ok(await call("/v1/lobby",newSession)).player;
  assert.deepEqual(player,result.player);
  assert.equal(ok(await call("/v1/shifts/"+sortingID+"/result",newSession)).result.id,settled.result.id);
  assert.equal(ok(await call("/v1/shifts/"+id+"/result",newSession)).result.id,result.result.id);
  console.log({nick,completed:player.completed_shifts,delivered:player.cumulative_delivered,balance:player.balance_krw,health:player.health_u,revision:player.revision});
  const integrated=ok(await call("/v1/briefing",{token}));
  assert.equal(integrated.blocked_reason,"RULE_PENDING");
  fail(await call("/v1/shifts/prepare",{token,body:{revision:integrated.player.revision,offer_id:integrated.offer.offer_id}}),422,"RULE_PENDING");
});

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
      const events=Array.from({length:Math.min(48,count-seq)},(_,i)=>({seq:seq+i+1,elapsed_ms:100,type:"sorting_drop",item_ids:[item.id],target,path:[[item.x,item.y]]}));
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
  fail(await water(r.player),422,"WATER_LIMIT");
  pantry=ok(await call("/v1/pantry",{token}));
  const card=pantry.products.find(x=>x.id==="snack-1");
  assert.deepEqual([pantry.water.remaining,card.gain_hp_u,card.available,card.blocked_reason],[0,0,false,"WATER_LIMIT"]);
});
