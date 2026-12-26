// 규칙 버전별 판정 단위 시험. wrangler에 포함된 esbuild로 TypeScript를 묶는다.
import {test} from "node:test";
import assert from "node:assert/strict";
import {build} from "esbuild";

const {outputFiles}=await build({stdin:{contents:'export * from "./src/game";export * from "./src/rules";export {RULE} from "./src/db";',resolveDir:new URL("..",import.meta.url).pathname,loader:"ts"},bundle:true,write:false,format:"esm"});
const g=await import("data:text/javascript;base64,"+Buffer.from(outputFiles[0].text).toString("base64"));
const OLD="trial-api-2026-12-22",V11="trial-api-2026-12-24",V2="trial-api-2026-12-24-2",NEW="trial-api-2026-12-24-3",NOW="trial-api-2026-12-27";
const config=(discount=0)=>g.trialConfig("outbound_only",g.rulesFor(NEW),12345,0,discount,0);
function firstBox(version,success,discount=0){
  const c=config(discount),rules=g.rulesFor(version),box=g.schedule(c,rules)[0],events=[];
  const start=g.initial(c,rules,1_000_000,false);
  if((box.route===start.switch_route)!==success) events.push({seq:1,elapsed_ms:100,type:"switch_toggle"});
  events.push({seq:events.length+1,elapsed_ms:box.junction_ms,type:"outbound_judgement",box_id:box.id});
  return g.replay(c,rules,start,1_000_000,events,30000);
}
test("new shifts use v2.11; an in-flight v2.8 shift keeps its own numbers",()=>{
  assert.equal(g.RULE,NOW);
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
  for(const b of g.sortingBoards(c,R)) for(let y=0;y<4;y++){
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

// ---- 2026-12-27 결정: 가속, 폭주, 황금, 직급별 배치 ----
const D=g.rulesFor(NOW);
const make=(mode,level=1,seed=777,capacity=0)=>g.trialConfig(mode,D,seed,0,0,capacity,level);
const play=(c,s,events,hp=1_000_000)=>g.replay(c,D,s,hp,events,300000);
test("decisions: second goal 15; belt plan has rush after every 10 boxes",()=>{
  const c=make("outbound_only"),plan=g.outboundPlan(c,D),s=g.initial(c,D,1_000_000,false);
  assert.equal(c.goal,15);
  assert.equal(make("sorting_only").goal,20);
  assert.deepEqual(plan.slice(0,16).map(b=>b.gap_ms),[750,...Array(9).fill(1350),720,720,720,1850,1350,1350]);
  assert.deepEqual(plan.filter(b=>b.rush).slice(0,4).map(b=>b.id),["b10","b11","b12","b20"]);
  assert.ok(!plan.some(b=>b.golden),"단독 근무에는 황금 물건이 없다");
  const boxes=g.activeBoxes(c,D,s);
  assert.equal(boxes.length,24);
  assert.deepEqual(boxes.map(b=>b.junction_ms),plan.slice(0,24).map(b=>b.offset_ms));
});
test("decisions: boost halves the gap, keeps the 0.5s floor, and ends on pause",()=>{
  const c=make("outbound_only"),s=g.initial(c,D,1_000_000,false);
  let state=s,seq=0;
  const step=(elapsed_ms,type,extra={})=>state=play(c,state,[{seq:++seq,elapsed_ms,type,...extra}]);
  const next=()=>g.activeBoxes(c,D,state)[0],judge=()=>{const b=next();step(b.junction_ms,"outbound_judgement",{box_id:b.id});return b.junction_ms;};
  assert.equal(judge(),750);
  step(750,"boost_start");
  assert.equal(judge(),750+675);
  // 337ms 가속하면 기본 속도 674ms만큼 진행해 676ms가 남는다.
  step(1425+337,"boost_end");
  assert.equal(next().junction_ms,1425+337+676);
  step(1800,"boost_start");step(1810,"pause");
  assert.equal(state.belt.boost,false);
  const due=next().junction_ms;
  step(1810,"resume");
  assert.equal(next().junction_ms,due);
  assert.throws(()=>step(1820,"boost_end"),{code:"INVALID_EVENT"});seq--;
  while(state.box_index<10) judge();
  step(state.elapsed_ms,"boost_start");
  const before=state.elapsed_ms;
  assert.equal(judge()-before,500,"폭주와 가속이 겹쳐도 0.5초보다 짧지 않다");
  assert.throws(()=>play(c,state,[{seq:seq+1,elapsed_ms:next().junction_ms+1,type:"boost_end"}]),{code:"INVALID_EVENT"});
  // 이전 규칙으로 시작한 근무는 가속을 받지 않는다.
  assert.throws(()=>g.replay(config(),g.rulesFor(NEW),g.initial(config(),g.rulesFor(NEW),1_000_000,false),1_000_000,[{seq:1,elapsed_ms:10,type:"boost_start"}],30000),{code:"INVALID_EVENT"});
});
test("decisions: level boards hold a connected main group and one golden item each",()=>{
  const counts=[5,8,9,10,10,12],main=[null,"fruit","toy","clothing","ball",null];
  for(let level=1;level<=6;level++) for(let seed=1;seed<=60;seed++){
    const c=make("integrated",level,seed*7919,6);
    for(const board of g.sortingBoards(c,D)){
      assert.equal(new Set(board.map(i=>i.x+","+i.y)).size,20);
      assert.equal(new Set(board.map(i=>i.id)).size,20);
      assert.equal(board.filter(i=>i.golden).length,1);
      const groups=Object.values(Object.groupBy(board,i=>i.category)).sort((a,b)=>b.length-a.length);
      assert.equal(groups[0].length,counts[level-1]);
      if(main[level-1]) assert.equal(groups[0][0].category,main[level-1]);
      // 배치 순서대로 이으면 어느 종류든 한 번에 담긴다.
      for(const items of groups) for(let i=1;i<items.length;i++) assert.ok(Math.max(Math.abs(items[i].x-items[i-1].x),Math.abs(items[i].y-items[i-1].y))<=1);
    }
    assert.equal(g.outboundPlan(c,D).slice(0,40).filter(b=>b.golden).length,1);
    assert.equal(g.outboundPlan(c,D).filter(b=>b.golden).length,1);
  }
  const first=g.initial(make("sorting_only"),D,1_000_000,false).board;
  assert.ok([0,1,2,3].every(y=>new Set(first.filter(i=>i.y===y).map(i=>i.category)).size===1),"첫 근무는 한 줄씩 놓는다");
});
/** 남은 물건을 이을 수 있는 만큼 담아 배치를 비운다. */
function clear(c,s,at){
  const path=items=>{const out=[items[0]],left=items.slice(1);
    while(out.length<c.bundle_limit){const i=left.findIndex(b=>Math.max(Math.abs(b.x-out.at(-1).x),Math.abs(b.y-out.at(-1).y))<=1);if(i<0)break;out.push(...left.splice(i,1));}return out;};
  let state=s,drops=0;
  while(state.phase==="sorting"&&state.sorting_count<40){
    const best=state.board.map(i=>path([i,...state.board.filter(b=>b!==i&&b.category===i.category)])).sort((a,b)=>b.length-a.length)[0];
    state=play(c,state,[{seq:state.accepted_seq+1,elapsed_ms:at+=1000,type:"sorting_drop",item_ids:best.map(i=>i.id),target:best[0].category,path:best.map(i=>[i.x,i.y])}]);drops++;
  }
  return {state,drops,at};
}
test("decisions: tools now matter, golden pays three times, full boosted shift settles",()=>{
  const average=(level,capacity)=>{let n=0;for(let seed=1;seed<=60;seed++) n+=clear(make("integrated",level,seed*104729,capacity),g.initial(make("integrated",level,seed*104729,capacity),D,1_000_000,false),0).drops;return n/60;};
  assert.equal(average(1,0),average(1,6),"Lv.1 배치는 5개씩이라 도구가 필요 없다");
  for(const level of [2,4,6]) assert.ok(average(level,6)<average(level,0),"Lv."+level);
  const c=make("integrated",6,4242,6);
  let {state,at}=clear(c,g.initial(c,D,1_000_000,false),0),seq=state.accepted_seq;
  assert.deepEqual([state.phase,state.golden_count],["outbound",2]);
  const events=[{seq:++seq,elapsed_ms:at,type:"boost_start"}];
  state=play(c,state,events);
  while(true){
    const b=g.activeBoxes(c,D,state)[0];
    if(!b) break;
    const batch=[];
    if(b.route!==state.switch_route) batch.push({seq:++seq,elapsed_ms:state.elapsed_ms,type:"switch_toggle"});
    batch.push({seq:++seq,elapsed_ms:b.junction_ms,type:"outbound_judgement",box_id:b.id});
    // 저장 뒤 이어도 결과가 같도록 매번 JSON을 거친다.
    state=play(c,JSON.parse(JSON.stringify(state)),batch);
  }
  assert.equal(g.finishReason(c,D,state,"time_limit",120000,{elapsed_ms:120000}),"time_limit");
  assert.equal(state.golden_count,3);
  assert.equal(g.wages(state,c,D,2).wages.golden_krw,9000);
  assert.ok(state.delivered>110);
  assert.ok(g.outboundPlan(c,D).length>=state.box_index,"내려준 상자 목록이 모자라지 않는다");
});
