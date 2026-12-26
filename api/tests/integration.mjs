import {test} from "node:test";
import assert from "node:assert/strict";
import {randomBytes,randomUUID} from "node:crypto";
import {call,ok,fail,name,invite,remote,wait} from "./client.mjs";
import {boostedOutbound,clearBoard} from "./play.mjs";

test("free-plan Worker and D1: account, screens, atomic economy, replay, and idempotent settlement",{timeout:150000},async()=>{
  assert.equal(ok(await call("/health")).ok,true);
  const boot=ok(await call("/v1/bootstrap"));
  assert.equal(boot.session.authenticated,false);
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

  const firstLobby=ok(await call("/v1/lobby",{token}));
  assert.equal(firstLobby.last_result,null);
  let p=firstLobby.player;
  assert.equal(p.revision,1);
  assert.equal(ok(await call("/v1/badge",{token})).photos.length,18);
  assert.equal(ok(await call("/v1/locker",{token})).items.length,54);
  assert.equal(ok(await call("/v1/pantry",{token})).products.length,20);
  const growth=ok(await call("/v1/growth",{token}));
  assert.deepEqual([growth.policy_status,growth.branches.map(b=>[b.id,b.level,b.steps.length])],["approved",[["stamina",0,4],["income",0,4],["speed",0,4],["accuracy",0,4]]]);
  assert.ok(ok(await call("/v1/locker",{token})).items.every(g=>g.price_krw!==null&&g.effect.value!==null));
  assert.equal(ok(await call("/v1/rankings?category=delivery&period=weekly",{token})).category,"delivery");
  fail(await call("/v1/players/profile",{token,body:{revision:p.revision,photo_id:"6C"}}),422,"LOCKED_ITEM");
  p=ok(await call("/v1/players/profile",{token,body:{revision:p.revision,photo_id:"1B"}})).player;
  assert.equal(p.photo_id,"1B");

  fail(await call("/v1/pantry/purchases",{token,body:{revision:p.revision,product_id:"snack-2"}}),422,"INSUFFICIENT_FUNDS");

  const requestAd=await call("/v1/rest/requests",{token,body:{revision:p.revision,selected_reward_hp_u:100000}});
  if(boot.features.test_ads){
    const ad=ok(requestAd);
    fail(await call("/v1/rest/claim",{token,body:{claim_id:ad.claim_id,provider_verification:"fake"}}),409,"AD_PENDING");
    const adKey=randomUUID(),claim={claim_id:ad.claim_id,provider_verification:"local-test-only"};
    p=ok(await call("/v1/rest/claim",{token,body:claim,key:adKey})).player;
    assert.equal(p.health_u,850000);
    assert.equal(ok(await call("/v1/rest/claim",{token,body:claim,key:adKey})).player.revision,p.revision);
    fail(await call("/v1/rest/claim",{token,body:claim}),422,"AD_NOT_VERIFIED");
  }else if(boot.features.ads.rest){
    // 실제 광고 설정: Google 신호 없이는 지급하지 않는다.
    const ad=ok(requestAd);p=ad.player;
    assert.equal(ad.verification_mode,"admob");
    fail(await call("/v1/ads/claim",{token,body:{claim_id:ad.claim_id,provider_verification:"local-test-only"}}),409,"AD_PENDING");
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
    return {seq:y+1,elapsed_ms:300*(y+1),type:"sorting_drop",item_ids:items.map(x=>x.id),target:items[0].category,path:items.map(x=>[x.x,x.y])};
  });
  fail(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:0,events:[{...events[0],item_ids:["fake"]}]}}),422,"INVALID_EVENT");
  await wait(Math.max(0,Date.parse(start.started_at)+1200-Date.now()));
  fail(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:0,events:events.map(e=>({...e,elapsed_ms:e.seq}))}}),422,"TOO_FAST");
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
  assert.equal(settled.player.balance_krw,30200);
  assert.equal(ok(await call("/v1/shifts/"+id+"/finish",{token,body:ending,key:finishKey})).player.balance_krw,30200);
  assert.equal(ok(await call("/v1/shifts/"+id+"/finish",{token,body:ending})).result.id,settled.result.id);
  assert.equal(ok(await call("/v1/shifts/"+id+"/result",{token})).result.id,settled.result.id);
  const rank=ok(await call("/v1/rankings?category=delivery&period=all",{token}));
  assert.equal(rank.my_rank.metric_value,20);

  p=settled.player;
  // Two independent purchases based on one revision must never both commit.
  const attempts=await Promise.all([call("/v1/pantry/purchases",{token,body:{revision:p.revision,product_id:"snack-2"}}), call("/v1/pantry/purchases",{token,body:{revision:p.revision,product_id:"snack-2"}})]);
  assert.deepEqual(attempts.map(r=>r.status).sort(),[200,409]);
  p=ok(attempts.find(r=>r.status===200)).player;
  assert.equal(p.balance_krw,27700);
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
  // 두 번째 근무: 목표 15개, 끝까지 가속해 모든 상자를 맞힌다.
  shift=await prepare();id=shift.shift_id;
  start=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:shift.player.revision,prepare_token:id}}));
  assert.deepEqual([start.shift.rule_version,start.shift.limits.goal,start.shift.stamina_cost.outbound_u],["trial-api-2026-12-27",15,3500]);
  assert.equal(start.checkpoint.switch_route,start.shift.box_schedule[0].route);
  const total2=start.shift.limits.total_time_ms,run=boostedOutbound(start.shift,start.checkpoint.switch_route,total2);
  await wait(Math.max(0,Date.parse(start.started_at)+total2+100-Date.now()));
  let sent=0;
  for(;run.events.length-sent>48;sent+=48) ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:sent,events:run.events.slice(sent,sent+48)}}));
  const result=ok(await call("/v1/shifts/"+id+"/finish",{token,body:{from_seq:sent,events:run.events.slice(sent),end_reason:"time_limit",client_metrics:{elapsed_ms:total2}}}));
  assert.deepEqual([result.result.delivered,result.result.misses,result.result.goal_reached,result.ranking_status],[run.count,0,true,"ready"]);
  assert.ok(run.count>40);
  assert.equal(result.result.wages.total_krw,15000+20000+(run.count-15)*1500+Math.floor(run.count/5)*1000);
  assert.equal(result.player.completed_shifts,2);
  // 분류왕·체력왕은 통합 근무만 비교하므로 40개를 넘겨도 기록이 없다.
  assert.equal(ok(await call("/v1/rankings?category=speed&period=all",{token})).my_rank,null);
  const restored=ok(await call("/v1/auth/session",{body:authBody}));
  const newSession={token:restored.session.access_token};
  assert.ok(newSession.token&&newSession.token!==token);
  // 새 기기: 저장된 shift_id 없이 로비만으로 마지막 결과를 찾는다.
  const {player,last_result}=ok(await call("/v1/lobby",newSession));
  assert.deepEqual(player,result.player);
  assert.deepEqual([last_result.result_id,last_result.shift_id],[result.result.id,id]);
  assert.deepEqual(ok(await call("/v1/shifts/"+last_result.shift_id+"/result",newSession)).result,result.result);
  fail(await call("/v1/shifts/"+last_result.shift_id+"/result",{token:other}),404,"SHIFT_NOT_FOUND");
  assert.equal(ok(await call("/v1/shifts/"+sortingID+"/result",newSession)).result.id,settled.result.id);
  assert.equal(ok(await call("/v1/shifts/"+id+"/result",newSession)).result.id,result.result.id);
  console.log({nick,completed:player.completed_shifts,delivered:player.cumulative_delivered,balance:player.balance_krw,health:player.health_u,revision:player.revision});

  // 세 번째 근무: 분류 20+20 → 출고 전환 → 술 적용 중 오분류로 종료 → 통합 정산 1회
  assert.equal(ok(await call("/v1/bootstrap",{token})).features.integrated_work,true);
  p=ok(await call("/v1/pantry/purchases",{token,body:{revision:player.revision,product_id:"snack-11"}})).player;
  const brief=ok(await call("/v1/briefing",{token}));
  assert.deepEqual([brief.offer.mode,brief.offer.goal,brief.offer.phase_targets,brief.offer.total_time_ms],["integrated",80,{sorting:40,outbound:40},122000]);
  shift=await prepare();id=shift.shift_id;
  assert.equal(shift.shift.sorting_boards.length,2);
  start=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:shift.player.revision,prepare_token:id}}));
  assert.deepEqual([start.shift.phase,start.shift.box_schedule.length],["sorting",0]);
  const limit=start.shift.limits.bundle_limit,drops=start.shift.sorting_boards.flatMap(b=>clearBoard(b,limit)).map((d,i)=>({seq:i+1,elapsed_ms:300*(i+1),...d}));
  const sorted=300*drops.length,bundles=drops.filter(d=>d.item_ids.length>=4).length;
  await wait(Math.max(0,Date.parse(start.started_at)+sorted-Date.now()));
  ck=ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:0,events:drops}}));
  assert.deepEqual([ck.checkpoint.phase,ck.checkpoint.sorting_count,ck.checkpoint.outbound_started_ms,ck.checkpoint.first_40.elapsed_ms],["outbound",40,sorted,sorted]);
  const live=ok(await call("/v1/shifts/"+id,{token})).shift;
  assert.equal(live.box_schedule[0].junction_ms,sorted+live.outbound_plan[0].offset_ms);
  assert.equal(live.checkpoint.switch_route,live.box_schedule[0].route);
  const [b0,b1]=live.box_schedule,seq=drops.length,out=[{seq:seq+1,elapsed_ms:b0.junction_ms,type:"outbound_judgement",box_id:b0.id}];
  if(b0.route===b1.route) out.push({seq:seq+2,elapsed_ms:b0.junction_ms+10,type:"switch_toggle"});
  out.push({seq:out.length+seq+1,elapsed_ms:b1.junction_ms,type:"outbound_judgement",box_id:b1.id});
  await wait(Math.max(0,Date.parse(start.started_at)+b1.junction_ms-Date.now()));
  const last={from_seq:seq,events:out,end_reason:"alcohol",client_metrics:{}},before=ck.player;
  const total=ok(await call("/v1/shifts/"+id+"/finish",{token,body:last}));
  assert.deepEqual([total.result.sorting_count,total.result.outbound_count,total.result.delivered,total.result.misses,total.result.goal_reached],[40,1,41,1,false]);
  const golden=2+Number(b0.golden),wage3=41000+bundles*1000+golden*3000-2000;
  assert.deepEqual([total.result.wages.total_krw,total.result.wages.golden_krw],[wage3,golden*3000]);
  assert.equal(total.result.hp_used_u,drops.length*2000+40*500+3500+5000);
  assert.equal(ok(await call("/v1/shifts/"+id+"/finish",{token,body:last})).player.balance_krw,before.balance_krw+wage3);
  assert.deepEqual([total.player.completed_shifts,total.player.cumulative_delivered],[3,20+run.count+41]);
  // 첫 40개가 10초 미만이면 급여와 누적은 인정하고 랭킹만 보류한다.
  assert.equal(total.ranking_status,"held");
  assert.equal(ok(await call("/v1/shifts/"+id+"/result",{token})).ranking_status,"held");
  assert.equal(ok(await call("/v1/rankings?category=speed&period=weekly",{token})).my_rank,null);
  assert.equal(ok(await call("/v1/growth",{token})).branches[2].best,null);
});
