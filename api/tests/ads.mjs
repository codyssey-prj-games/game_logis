// AdMob 보상형 광고: 서명 검증, 지급 1회, 횟수, 잠금. 실제 Google 대신 시험용 키 서버를 쓴다.
import {test} from "node:test";
import assert from "node:assert/strict";
import {createServer} from "node:http";
import {generateKeyPairSync,randomBytes,randomUUID,sign} from "node:crypto";
import {call,ok,fail,name,invite,remote,wait} from "./client.mjs";
import {boostedOutbound} from "./play.mjs";

// 서버를 --var ADMOB_KEYS_URL:http://127.0.0.1:8798/ 로 띄우고 LOGIS_TEST_ADMOB=1을 줄 때만 서명 시험을 실행한다.
const REST="8933253942",BONUS="7594929579",KEY_PORT=8798;
const {privateKey,publicKey}=generateKeyPairSync("ec",{namedCurve:"P-256"}),forged=generateKeyPairSync("ec",{namedCurve:"P-256"}).privateKey;
function callback(unit,claim,{key=privateKey,keyId=777,event=randomBytes(16).toString("hex"),tamper=x=>x}={}){
  const content=`ad_network=5450213213286189855&ad_unit=${unit}&custom_data=${claim}&reward_amount=1&reward_item=game%20reward&timestamp=${Date.now()}&transaction_id=${event}`;
  const signature=sign("sha256",Buffer.from(decodeURIComponent(content)),key).toString("base64url");
  return call(`/v1/ads/admob/callback?${tamper(content)}&signature=${signature}&key_id=${keyId}`);
}
async function account(){
  const token=ok(await call("/v1/auth/session",{body:{provider:"guest",credential:randomBytes(32).toString("base64url"),platform:"android",invite}})).session.access_token;
  return {token,player:ok(await call("/v1/players/register",{token,body:{name:name()}})).player};
}
/** 술을 마신 뒤 첫 실수로 바로 끝나는 근무. 분류·출고·통합 어느 유형이든 정상 정산된다. */
async function drunk(token,player,mode){
  const bought=ok(await call("/v1/pantry/purchases",{token,body:{revision:player.revision,product_id:"snack-11"}})).player;
  const b=ok(await call("/v1/briefing",{token}));
  assert.equal(b.offer.mode,mode);
  const s=ok(await call("/v1/shifts/prepare",{token,body:{revision:bought.revision,offer_id:b.offer.offer_id}})),id=s.shift_id;
  const started=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:s.player.revision,prepare_token:id}}));
  const item=started.checkpoint.board?.[0],box=started.shift.box_schedule?.[0];
  const events=mode==="outbound_only"
    ?[{seq:1,elapsed_ms:100,type:"switch_toggle"},{seq:2,elapsed_ms:box.junction_ms,type:"outbound_judgement",box_id:box.id}]
    :[{seq:1,elapsed_ms:200,type:"sorting_drop",item_ids:[item.id],target:item.category==="fruit"?"toy":"fruit",path:[[item.x,item.y]]}];
  await wait(Math.max(0,Date.parse(started.started_at)+events.at(-1).elapsed_ms-Date.now()));
  const done=ok(await call("/v1/shifts/"+id+"/finish",{token,body:{from_seq:0,events,end_reason:"alcohol",client_metrics:{}}}));
  assert.equal(done.result.end_reason,"alcohol");
  return {id,done};
}
/** 두 번째 근무를 끝까지 정상으로 마쳐 술값을 번다. */
async function outboundShift(token){
  const b=ok(await call("/v1/briefing",{token})),s=ok(await call("/v1/shifts/prepare",{token,body:{revision:b.player.revision,offer_id:b.offer.offer_id}})),id=s.shift_id;
  assert.equal(b.offer.mode,"outbound_only");
  const started=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:s.player.revision,prepare_token:id}})),total=started.shift.limits.total_time_ms;
  const {events}=boostedOutbound(started.shift,started.checkpoint.switch_route,total);
  await wait(Math.max(0,Date.parse(started.started_at)+total+100-Date.now()));
  let sent=0;
  for(;events.length-sent>48;sent+=48) ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:sent,events:events.slice(sent,sent+48)}}));
  return {id,done:ok(await call("/v1/shifts/"+id+"/finish",{token,body:{from_seq:sent,events:events.slice(sent),end_reason:"time_limit",client_metrics:{elapsed_ms:total}}}))};
}
/** 오분류(회당 체력 0.5%p)를 misses번 내 체력을 모두 쓰고 정상 정산한다. */
async function exhaust(token,misses,during){
  const b=ok(await call("/v1/briefing",{token})),s=ok(await call("/v1/shifts/prepare",{token,body:{revision:b.player.revision,offer_id:b.offer.offer_id}})),id=s.shift_id;
  const started=ok(await call("/v1/shifts/"+id+"/start",{token,body:{revision:s.player.revision,prepare_token:id}}));
  await during?.(id,started.player);
  const item=started.checkpoint.board[0],target=item.category==="fruit"?"toy":"fruit";
  for(let seq=0;seq<misses;seq+=30){
    const events=Array.from({length:Math.min(30,misses-seq)},(_,i)=>({seq:seq+i+1,elapsed_ms:130*(seq+i+1),type:"sorting_drop",item_ids:[item.id],target,path:[[item.x,item.y]]}));
    await wait(Math.max(0,Date.parse(started.started_at)+events.at(-1).elapsed_ms-Date.now()));
    ok(await call("/v1/shifts/"+id+"/checkpoints",{token,body:{from_seq:seq,events}}));
  }
  return {id,done:ok(await call("/v1/shifts/"+id+"/finish",{token,body:{from_seq:misses,events:[],end_reason:"exhausted",client_metrics:{}}}))};
}
const {ads}=ok(await call("/v1/bootstrap")).features;
const mocked=!remote&&process.env.LOGIS_TEST_ADMOB==="1"&&ads.rest&&ads.shift_bonus;

test("ads: unsigned callbacks are refused; unconfigured ads stay locked",async()=>{
  fail(await call("/v1/ads/admob/callback"),403,"AD_NOT_VERIFIED");
  fail(await call("/v1/ads/admob/callback?ad_unit=1&custom_data=x&signature=MEUCIQ&key_id=1"),403,"AD_NOT_VERIFIED");
  if(ads.rest) return;
  const {token,player}=await account();
  fail(await call("/v1/rest/requests",{token,body:{revision:player.revision,selected_reward_hp_u:300000}}),422,"AD_NOT_CONFIGURED");
  assert.equal(ok(await call("/v1/pantry",{token})).rest.available,false);
});
test("ads: signed callback grants once; rest 5 and bonus 3 per day, bonus 1 per shift",{skip:!mocked&&"시험 키 주소를 설정한 로컬 서버와 LOGIS_TEST_ADMOB=1 필요",timeout:120000},async()=>{
  const server=createServer((_,res)=>res.end(JSON.stringify({keys:[{keyId:777,pem:"",base64:publicKey.export({type:"spki",format:"der"}).toString("base64")}]}))).listen(KEY_PORT,"127.0.0.1");
  try{
    const {token}=await account(),other=await account();
    const first=await exhaust(token,150,async(id,player)=>fail(await call("/v1/shifts/"+id+"/bonus",{token,body:{revision:player.revision}}),409,"SHIFT_LOCKED"));
    const {id,done}=first;
    assert.deepEqual([done.player.health_u,done.bonus_ad.available,done.bonus_ad.reward_krw,done.bonus_ad.remaining],[0,true,10000,3]);
    let p=done.player;
    const wageRank=async()=>ok(await call("/v1/rankings?category=wage&period=all",{token})).my_rank.metric_value,before=await wageRank();

    // 보너스: 확인 전 거부 → 위조·변조 거부 → 확인 → 한 번만 지급
    fail(await call("/v1/shifts/"+id+"/bonus",{token:other.token,body:{revision:other.player.revision}}),404,"SHIFT_NOT_FOUND");
    const req=ok(await call("/v1/shifts/"+id+"/bonus",{token,body:{revision:p.revision}})),claim=req.custom_data,claimKey=randomUUID();
    assert.deepEqual([req.verification_mode,req.reward],["admob",{hp_u:0,krw:10000}]);
    const take=(extra={})=>call("/v1/ads/claim",{token,body:{claim_id:claim},...extra});
    fail(await take({key:claimKey}),409,"AD_PENDING");
    fail(await callback(BONUS,claim,{key:forged}),403,"AD_NOT_VERIFIED");
    fail(await callback(BONUS,randomUUID(),{tamper:x=>x.replace(/custom_data=[^&]+/,"custom_data="+claim)}),403,"AD_NOT_VERIFIED");
    ok(await callback(REST,claim));ok(await callback("9999999999",claim));
    fail(await take({key:claimKey}),409,"AD_PENDING");
    const event=randomBytes(16).toString("hex");
    ok(await callback(BONUS,claim,{event}));ok(await callback(BONUS,claim,{event}));
    assert.deepEqual(ok(await call("/v1/lobby",{token})).unclaimed_ad_rewards,[{claim_id:claim,kind:"shift_bonus",hp_u:0,krw:10000}]);
    fail(await call("/v1/ads/claim",{token:other.token,body:{claim_id:claim}}),422,"AD_NOT_VERIFIED");
    const race=await Promise.all([take({key:claimKey}),take()]);
    assert.equal(race.filter(r=>r.status===200).length,1);
    const balance=p.balance_krw+10000;
    p=ok(await call("/v1/lobby",{token})).player;
    assert.equal(p.balance_krw,balance);
    fail(await take(),422,"AD_NOT_VERIFIED");
    fail(await call("/v1/shifts/"+id+"/bonus",{token,body:{revision:p.revision}}),422,"AD_ALREADY_USED");
    assert.equal(ok(await call("/v1/shifts/"+id+"/result",{token})).bonus_ad.blocked_reason,"AD_ALREADY_USED");
    assert.equal(await wageRank(),before,"광고 보너스는 정산왕 기록에 넣지 않는다");

    // 휴식: 하루 5회
    for(let i=1;i<=5;i++){
      const r=ok(await call("/v1/rest/requests",{token,body:{revision:p.revision,selected_reward_hp_u:100000}}));
      ok(await callback(REST,r.custom_data));
      const got=ok(await call("/v1/rest/claim",{token,body:{claim_id:r.claim_id}}));
      assert.deepEqual([got.after_hp_u,got.remaining,got.reward_krw],[100000*i,5-i,0]);
      p=got.player;
    }
    assert.equal(p.balance_krw,balance);
    fail(await call("/v1/rest/requests",{token,body:{revision:p.revision,selected_reward_hp_u:100000}}),422,"AD_LIMIT");
    assert.deepEqual([ok(await call("/v1/pantry",{token})).rest.remaining],[0]);

    // 보너스: 하루 3회. 네 번째로 정산한 근무에서는 받을 수 없다.
    for(const [i,mode] of ["outbound_only","integrated","integrated"].entries()){
      const next=mode==="outbound_only"?await outboundShift(token):await drunk(token,p,mode);p=next.done.player;
      const ask=()=>call("/v1/shifts/"+next.id+"/bonus",{token,body:{revision:p.revision}}),had=p.balance_krw;
      assert.equal(next.done.bonus_ad.remaining,2-i);
      if(i<2){
        const r=ok(await ask());
        ok(await callback(BONUS,r.custom_data));
        const paid=ok(await call("/v1/ads/claim",{token,body:{claim_id:r.claim_id}}));p=paid.player;
        assert.deepEqual([paid.reward_krw,paid.remaining,p.balance_krw],[10000,1-i,had+10000]);
      }else{
        assert.deepEqual([next.done.bonus_ad.available,next.done.bonus_ad.blocked_reason],[false,"AD_LIMIT"]);
        fail(await ask(),422,"AD_LIMIT");
        assert.equal(ok(await call("/v1/lobby",{token})).player.balance_krw,had);
      }
    }
  }finally{server.close();}
});
