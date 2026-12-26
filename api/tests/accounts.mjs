// 계정 연결·삭제, 24시간 지난 근무, 승급 도전. 로컬 DB를 직접 바꾸므로 로컬에서만 실행한다.
import {test} from "node:test";
import assert from "node:assert/strict";
import {execFileSync} from "node:child_process";
import {createServer} from "node:http";
import {generateKeyPairSync,randomBytes,randomUUID,sign} from "node:crypto";
import {call,ok,fail,name,invite,remote,wait} from "./client.mjs";

const persist=remote?undefined:process.env.LOGIS_TEST_PERSIST,KEY_PORT=8799,KID="k-"+randomUUID(),CLIENT="test-client.apps.googleusercontent.com";
const google=!remote&&process.env.LOGIS_TEST_GOOGLE==="1";
const sql=command=>JSON.parse(execFileSync("npx",["wrangler","d1","execute","logis-db","--local","--persist-to",persist,"--json","--command",command],{encoding:"utf8",stdio:["ignore","pipe","inherit"]})).map(x=>x.results);
async function account(){
  const token=ok(await call("/v1/auth/session",{body:{provider:"guest",credential:randomBytes(32).toString("base64url"),platform:"android",invite}})).session.access_token;
  return {token,player:ok(await call("/v1/players/register",{token,body:{name:name()}})).player};
}
async function begin(token){
  const b=ok(await call("/v1/briefing",{token})),s=ok(await call("/v1/shifts/prepare",{token,body:{revision:b.player.revision,offer_id:b.offer.offer_id}}));
  return ok(await call("/v1/shifts/"+s.shift_id+"/start",{token,body:{revision:s.player.revision,prepare_token:s.shift_id}}));
}
/** 술을 마신 상태로 첫 물건을 틀려 바로 정산한다. */
async function drunk(token){
  const p=ok(await call("/v1/lobby",{token})).player;
  ok(await call("/v1/pantry/purchases",{token,body:{revision:p.revision,product_id:"snack-11"}}));
  const s=await begin(token),item=s.checkpoint.board[0];
  await wait(300);
  return ok(await call("/v1/shifts/"+s.shift.shift_id+"/finish",{token,body:{from_seq:0,events:[{seq:1,elapsed_ms:200,type:"sorting_drop",item_ids:[item.id],target:item.category==="fruit"?"toy":"fruit",path:[[item.x,item.y]]}],end_reason:"alcohol",client_metrics:{}}}));
}
test("shifts older than 24 hours close by themselves; Lv.6 needs the challenge",{skip:!persist&&"LOGIS_TEST_PERSIST에 로컬 DB 경로 필요",timeout:90000},async()=>{
  const {token,player}=await account(),{shift}=await begin(token),id=shift.shift_id;
  assert.equal(ok(await call("/v1/bootstrap",{token})).active_shift.shift_id,id);
  sql(`UPDATE shifts SET started_at='${new Date(Date.now()-86400000-1000).toISOString()}' WHERE shift_id='${id}'`);
  assert.equal(ok(await call("/v1/bootstrap",{token})).active_shift,null);
  assert.equal(ok(await call("/v1/shifts/"+id,{token})).shift.status,"abandoned");
  fail(await call("/v1/shifts/"+id+"/finish",{token,body:{from_seq:0,events:[],end_reason:"time_limit",client_metrics:{elapsed_ms:30000}}}),409,"SHIFT_STATE");
  // 준비만 하고 5분이 지난 근무도 다음 준비를 막지 않는다.
  const b=ok(await call("/v1/briefing",{token}));
  const stale=ok(await call("/v1/shifts/prepare",{token,body:{revision:b.player.revision,offer_id:b.offer.offer_id}})).shift_id;
  sql(`UPDATE shifts SET prepared_at='${new Date(Date.now()-301000).toISOString()}' WHERE shift_id='${stale}';UPDATE players SET balance_krw=100000 WHERE player_id='${player.id}'`);
  const settled=await drunk(token);
  assert.equal(settled.player.completed_shifts,1);
  assert.deepEqual(sql(`SELECT status,terminal_reason FROM shifts WHERE shift_id IN ('${id}','${stale}') ORDER BY status`)[0],[{status:"abandoned",terminal_reason:"expired"},{status:"cancelled",terminal_reason:"expired"}]);

  // 누적 2,500개를 채워도 도전 기록이 없으면 Lv.5에 머문다.
  sql(`UPDATE players SET cumulative_delivered=2500,completed_shifts=0 WHERE player_id='${player.id}'`);
  let r=await drunk(token);
  assert.equal(r.player.level,5);
  const record=(misses,status)=>sql(`UPDATE shifts SET mode='integrated' WHERE shift_id='${settled.result.shift_id}';UPDATE shift_results SET delivered=110,misses=${misses},goal_reached=1,first40_ms=30000,first40_hp_u=60000,total_krw=150000,ranking_status='${status}' WHERE shift_id='${settled.result.shift_id}';UPDATE players SET completed_shifts=0 WHERE player_id='${player.id}'`);
  for(const [misses,status] of [[6,"ready"],[0,"held"]]){record(misses,status);assert.equal((await drunk(token)).player.level,5);}
  record(5,"ready");
  assert.equal((await drunk(token)).player.level,6);
  assert.deepEqual(ok(await call("/v1/growth",{token})).branches.map(x=>x.level),[2,3,3,1]);
});
test("account deletion removes every row of that player only",{skip:!persist&&"LOGIS_TEST_PERSIST에 로컬 DB 경로 필요",timeout:60000},async()=>{
  const keep=await account(),{token,player}=await account();
  sql(`UPDATE players SET balance_krw=100000 WHERE player_id='${player.id}'`);
  const p=(await drunk(token)).player,body={revision:p.revision,confirm:"DELETE"};
  fail(await call("/v1/players/delete",{token,body:{revision:p.revision}}),422,"INVALID_REQUEST");
  fail(await call("/v1/players/delete",{token,body:{...body,revision:p.revision-1}}),409,"REVISION_CONFLICT");
  assert.equal(ok(await call("/v1/players/delete",{token,body})).deleted,true);
  fail(await call("/v1/lobby",{token}),401,"AUTH_REQUIRED");
  const tables=sql("SELECT m.name FROM sqlite_master m JOIN pragma_table_info(m.name) c WHERE m.type='table' AND c.name='player_id'")[0].map(x=>x.name);
  assert.ok(tables.includes("emergency_water")&&tables.length>=15);
  assert.equal(sql(tables.map(t=>`SELECT count(*) AS n FROM ${t} WHERE player_id='${player.id}'`).join(";")).reduce((n,[x])=>n+x.n,0),0);
  assert.equal(sql("SELECT count(*) AS n FROM pragma_foreign_key_check")[0][0].n,0);
  assert.equal(ok(await call("/v1/lobby",{token:keep.token})).player.id,keep.player.id);
});
test("google link: verified token only, one game account each, restores on a new device",{skip:!google&&"GOOGLE_CLIENT_ID와 시험 키 주소를 설정한 로컬 서버, LOGIS_TEST_GOOGLE=1 필요"},async()=>{
  const {privateKey,publicKey}=generateKeyPairSync("rsa",{modulusLength:2048}),forged=generateKeyPairSync("rsa",{modulusLength:2048}).privateKey;
  const server=createServer((_,res)=>res.end(JSON.stringify({keys:[{...publicKey.export({format:"jwk"}),kid:KID,alg:"RS256",use:"sig"}]}))).listen(KEY_PORT,"127.0.0.1");
  const part=x=>Buffer.from(JSON.stringify(x)).toString("base64url");
  const issue=(sub,extra={},key=privateKey,head={})=>{const body=part({alg:"RS256",kid:KID,...head})+"."+part({iss:"https://accounts.google.com",aud:CLIENT,sub,exp:Math.floor(Date.now()/1000)+3600,...extra});return body+"."+sign("sha256",Buffer.from(body),key).toString("base64url");};
  try{
    const a=await account(),b=await account(),me=randomUUID(),link=(who,id_token)=>call("/v1/auth/link",{token:who.token,body:{provider:"google",id_token}});
    const login=id_token=>call("/v1/auth/session",{body:{provider:"google",id_token}});
    fail(await login(issue(me)),404,"ACCOUNT_NOT_LINKED");
    for(const bad of [issue(me,{},forged),issue(me,{aud:"other"}),issue(me,{iss:"https://evil.example"}),issue(me,{exp:1}),issue(me,{},privateKey,{alg:"none"}),issue(me,{},privateKey,{kid:"k2"}),"a.b.c"]) fail(await link(a,bad),401,"INVALID_CREDENTIAL");
    assert.deepEqual(ok(await link(a,issue(me))).linked,["google"]);
    ok(await link(a,issue(me)));
    fail(await link(b,issue(me)),409,"ACCOUNT_ALREADY_LINKED");
    fail(await link(a,issue(randomUUID())),409,"ACCOUNT_ALREADY_LINKED");
    const back=ok(await login(issue(me)));
    assert.equal(back.player.id,a.player.id);
    assert.equal(ok(await call("/v1/lobby",{token:back.session.access_token})).player.id,a.player.id);
    fail(await login(issue(me,{},forged)),401,"INVALID_CREDENTIAL");
  }finally{server.close();}
});
test("google link stays locked until a client id is set",{skip:google},async()=>{
  assert.equal(ok(await call("/v1/bootstrap")).features.google_login,false);
  const {token}=await account();
  fail(await call("/v1/auth/link",{token,body:{provider:"google",id_token:"a.b.c"}}),422,"AUTH_PROVIDER_UNAVAILABLE");
});
