// 규칙 버전별 판정 단위 시험. wrangler에 포함된 esbuild로 TypeScript를 묶는다.
import {test} from "node:test";
import assert from "node:assert/strict";
import {build} from "esbuild";

const {outputFiles}=await build({stdin:{contents:'export * from "./src/game";export * from "./src/rules";export {RULE} from "./src/db";',resolveDir:new URL("..",import.meta.url).pathname,loader:"ts"},bundle:true,write:false,format:"esm"});
const g=await import("data:text/javascript;base64,"+Buffer.from(outputFiles[0].text).toString("base64"));
const OLD="trial-api-2026-12-22",NEW="trial-api-2026-12-24";
const config=(discount=0)=>g.trialConfig("outbound_only",12345,0,discount,0);
function firstBox(version,success,discount=0){
  const c=config(discount),rules=g.rulesFor(version),box=g.schedule(c,rules)[0],events=[];
  if((box.route==="dock_01")!==success) events.push({seq:1,elapsed_ms:100,type:"switch_toggle"});
  events.push({seq:events.length+1,elapsed_ms:box.junction_ms,type:"outbound_judgement",box_id:box.id});
  return g.replay(c,rules,g.initial(c,1_000_000,false),1_000_000,events,30000);
}
test("new shifts use v2.11; an in-flight v2.8 shift keeps its own numbers",()=>{
  assert.equal(g.RULE,NEW);
  assert.equal(firstBox(OLD,true).health_u,997500);
  assert.equal(firstBox(NEW,true).health_u,996500);
  for(const v of [OLD,NEW]) assert.equal(firstBox(v,false).health_u,995000);
  const gaps=v=>g.schedule(config(),g.rulesFor(v)).map((b,i,a)=>i?b.junction_ms-a[i-1].junction_ms:null).slice(1);
  assert.ok(gaps(NEW).every(x=>x===1350));
  assert.ok(gaps(OLD).every(x=>[850,700,1050,600].includes(x)));
  assert.ok(g.schedule(config(),g.rulesFor(NEW)).length>=20,"목표 20개를 채울 상자가 필요하다");
});
test("equipment discount applies once and stays an integer",()=>{
  assert.equal(firstBox(NEW,true,24).health_u,1_000_000-2660);
  assert.equal(firstBox(NEW,true,9).health_u,1_000_000-3185);
});
test("plan p46 wage example and unknown versions",()=>{
  const c={...config(),goal:80},s={...g.initial(c,1_000_000,false),delivered:100,bundle_bonus_count:10,streak_awards:12,misses:1};
  assert.equal(g.wages(s,c,g.rulesFor(NEW),2).wages.total_krw,150000);
  assert.throws(()=>g.rulesFor("missing"),{code:"RULE_UNSUPPORTED"});
});
