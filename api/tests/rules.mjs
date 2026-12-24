// 규칙 버전별 판정 단위 시험. wrangler에 포함된 esbuild로 TypeScript를 묶는다.
import {test} from "node:test";
import assert from "node:assert/strict";
import {build} from "esbuild";

const {outputFiles}=await build({stdin:{contents:'export * from "./src/game";export * from "./src/rules";export {RULE} from "./src/db";',resolveDir:new URL("..",import.meta.url).pathname,loader:"ts"},bundle:true,write:false,format:"esm"});
const g=await import("data:text/javascript;base64,"+Buffer.from(outputFiles[0].text).toString("base64"));
const OLD="trial-api-2026-12-22",V11="trial-api-2026-12-24",V2="trial-api-2026-12-24-2",NEW="trial-api-2026-12-24-3";
const config=(discount=0)=>g.trialConfig("outbound_only",g.rulesFor(NEW),12345,0,discount,0);
function firstBox(version,success,discount=0){
  const c=config(discount),rules=g.rulesFor(version),box=g.schedule(c,rules)[0],events=[];
  const start=g.initial(c,rules,1_000_000,false);
  if((box.route===start.switch_route)!==success) events.push({seq:1,elapsed_ms:100,type:"switch_toggle"});
  events.push({seq:events.length+1,elapsed_ms:box.junction_ms,type:"outbound_judgement",box_id:box.id});
  return g.replay(c,rules,start,1_000_000,events,30000);
}
test("new shifts use v2.11; an in-flight v2.8 shift keeps its own numbers",()=>{
  assert.equal(g.RULE,NEW);
  assert.equal(firstBox(OLD,true).health_u,997500);
  assert.equal(firstBox(NEW,true).health_u,996500);
  assert.equal(firstBox(V11,true).health_u,996500);
  for(const v of [OLD,V11,NEW]) assert.equal(firstBox(v,false).health_u,995000);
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
  const c={...config(),goal:80},s={...g.initial(c,g.rulesFor(NEW),1_000_000,false),delivered:100,bundle_bonus_count:10,streak_awards:12,misses:1};
  assert.equal(g.wages(s,c,g.rulesFor(NEW),2).wages.total_krw,150000);
  assert.throws(()=>g.rulesFor("missing"),{code:"RULE_UNSUPPORTED"});
});

// ---- 통합 근무 ----
const R=g.rulesFor(NEW);
const integrated=(extra=0)=>g.trialConfig("integrated",R,777,extra,0,0);
const start=(c,hp=1_000_000,alcohol=false)=>g.initial(c,R,hp,alcohol);
const run=(c,s,hp,events)=>g.replay(c,R,s,hp,events,200000);
/** 행마다 size개씩 옮겨 두 배치를 비운다. */
function sorting(c,step=1000,size=5){
  const events=[];
  for(const b of g.sortingBoards(c)) for(let y=0;y<4;y++){
    const row=b.filter(i=>i.y===y);
    for(let x=0;x<5;x+=size){
      const items=row.slice(x,x+size),seq=events.length+1;
      events.push({seq,elapsed_ms:seq*step,type:"sorting_drop",item_ids:items.map(i=>i.id),target:items[0].category,path:items.map(i=>[i.x,i.y])});
    }
  }
  return events;
}
/** 상자를 순서대로 맞히되 wrong에 든 순번은 틀린다. */
function outbound(c,s,count,wrong=[]){
  let seq=s.accepted_seq,route=s.switch_route,last=s.elapsed_ms;const events=[];
  g.activeBoxes(c,R,s).slice(0,count).forEach((b,i)=>{
    const want=wrong.includes(i)?(b.route==="dock_01"?"dock_02":"dock_01"):b.route;
    if(want!==route){events.push({seq:++seq,elapsed_ms:last,type:"switch_toggle"});route=want;}
    events.push({seq:++seq,elapsed_ms:b.junction_ms,type:"outbound_judgement",box_id:b.id});last=b.junction_ms;
  });
  return events;
}
test("integrated: 20+20 sorting hands off once, overtime only after 40 outbound",()=>{
  const c=integrated();
  assert.deepEqual([c.goal,c.total_time_ms,integrated(12000).total_time_ms],[80,120000,132000]);
  const events=sorting(c),half=run(c,start(c),1_000_000,events.slice(0,4));
  assert.deepEqual([half.phase,half.sorting_count,half.board.length,half.board_number],["sorting",20,20,1]);
  const s=run(c,half,1_000_000,events.slice(4));
  assert.deepEqual([s.phase,s.delivered,s.board.length,s.outbound_started_ms],["outbound",40,0,8000]);
  assert.equal(s.first_40.elapsed_ms,8000);
  const boxes=g.activeBoxes(c,R,s);
  assert.equal(boxes[0].junction_ms,8750);
  assert.equal(s.switch_route,boxes[0].route);
  const goal=run(c,s,1_000_000,outbound(c,s,40));
  assert.deepEqual([goal.delivered,goal.outbound_count,goal.streak_awards],[80,40,8]);
  const all=run(c,s,1_000_000,outbound(c,s,boxes.length));
  assert.ok(all.delivered>80);
  assert.equal(all.first_40.elapsed_ms,8000,"첫 40개 기록은 바뀌지 않는다");
  assert.equal(g.finishReason(c,R,all,"time_limit",120000,{elapsed_ms:120000}),"time_limit");
  const w=g.wages(all,c,R,2);
  assert.deepEqual([w.base_count,w.overtime_count],[80,all.delivered-80]);
  assert.throws(()=>g.finishReason(c,R,goal,"time_limit",120000,{elapsed_ms:120000}),{code:"INVALID_EVENT"});
});
test("integrated: plan p46 example gives 150,000 won",()=>{
  // 분류 4개씩 10회는 배치에 따라 달라 묶음 횟수만 고정하고, 출고 25연속·오분류·35연속은 실제로 재생한다.
  const c=integrated(),s=run(c,start(c),1_000_000,sorting(c,500)),e=run(c,s,1_000_000,outbound(c,s,61,[25]));
  assert.deepEqual([e.delivered,e.misses,e.streak_awards],[100,1,12]);
  assert.equal(g.wages({...e,bundle_bonus_count:10},c,R,2).wages.total_krw,150000);
});
test("integrated: sorting may end without handoff, and handoff blocks further sorting",()=>{
  const c=integrated(),events=sorting(c);
  // 마지막 묶음에서 체력이 바닥나면 40개와 기록은 인정하고 출고로 넘어가지 않는다.
  const tired=run(c,start(c,36000),36000,events);
  assert.deepEqual([tired.delivered,tired.phase,tired.terminal_reason,tired.first_40.hp_used_u],[40,"sorting","exhausted",36000]);
  const partial=run(c,start(c),1_000_000,events.slice(0,2));
  assert.equal(g.finishReason(c,R,partial,"time_limit",120000,{elapsed_ms:120000}),"time_limit");
  assert.equal(g.wages(partial,c,R,2).wages.goal_krw,0);
  const s=run(c,start(c),1_000_000,events);
  assert.throws(()=>run(c,s,1_000_000,[{...events[0],seq:9,elapsed_ms:8000}]),{code:"INVALID_EVENT"});
  // 한 개씩 40회: 10%p. 장비 감소는 단계가 바뀌어도 한 번씩만 적용된다.
  assert.equal(run(c,start(c),1_000_000,sorting(c,200,1)).health_u,900000);
});
test("integrated: same result whether batched across the handoff or not; old versions stay closed",()=>{
  const c=integrated(),drops=sorting(c),s=run(c,start(c),1_000_000,drops),boxes=outbound(c,s,10,[3]);
  assert.deepEqual(run(c,start(c),1_000_000,[...drops,...boxes]),run(c,s,1_000_000,boxes));
  const drunk=run(c,{...s,alcohol_active:true},1_000_000,outbound(c,s,1,[0]));
  assert.deepEqual([drunk.terminal_reason,drunk.delivered],["alcohol",40]);
  for(const v of [OLD,V11]) assert.throws(()=>g.trialConfig("integrated",g.rulesFor(v),1,0,0,0),{code:"RULE_PENDING"});
  const legacy=g.initial(config(),g.rulesFor(V11),1_000_000,false);
  assert.equal(legacy.switch_route,"dock_01");delete legacy.outbound_started_ms;
  assert.equal(g.activeBoxes(config(),g.rulesFor(V11),legacy)[0].junction_ms,750);
});

// ---- 분류 속도 하한 ----
const solo=g.trialConfig("sorting_only",R,5,0,0,0);
/** 맨 아래 행부터 5개씩, gaps 간격으로 옮긴다. */
function sweep(rules,gaps){
  let s=g.initial(solo,rules,1_000_000,false),t=0;
  for(const gap of gaps){
    const y=Math.max(...s.board.map(i=>i.y)),items=s.board.filter(i=>i.y===y).sort((a,b)=>a.x-b.x);
    t+=gap;
    s=g.replay(solo,rules,s,1_000_000,[{seq:s.accepted_seq+1,elapsed_ms:t,type:"sorting_drop",item_ids:items.map(i=>i.id),target:items[0].category,path:items.map(i=>[i.x,i.y])}],200000);
  }
  return s;
}
test("drop timing: impossible speed is rejected, the floor itself is accepted",()=>{
  assert.equal(sweep(R,[150,250,250,250]).delivered,20);
  for(const gaps of [[149],[150,249],[1,0,0,0]]) assert.throws(()=>sweep(R,gaps),{code:"TOO_FAST"});
  // 이전 버전으로 시작한 근무는 그대로 받는다.
  assert.equal(sweep(g.rulesFor(V2),[1,0,0,0]).delivered,20);
});
test("drop timing: restock and pause do not charge the hand-return time",()=>{
  assert.equal(sweep(R,[150,250,250,250,150]).delivered,25);
  assert.throws(()=>sweep(R,[150,250,250,250,149]),{code:"TOO_FAST"});
  const s=sweep(R,[150]),y=2,items=s.board.filter(i=>i.y===y).sort((a,b)=>a.x-b.x);
  const at=ms=>g.replay(solo,R,s,1_000_000,[{seq:2,elapsed_ms:160,type:"pause"},{seq:3,elapsed_ms:160,type:"resume"},{seq:4,elapsed_ms:ms,type:"sorting_drop",item_ids:items.map(i=>i.id),target:items[0].category,path:items.map(i=>[i.x,i.y])}],200000);
  assert.equal(at(310).delivered,10);
  assert.throws(()=>at(309),{code:"TOO_FAST"});
});
