import { ApiError, integer, object, reject, str } from "./db";
import type { RuleSet } from "./rules";

export type Mode = "sorting_only" | "outbound_only" | "integrated";
type Category = "fruit" | "toy" | "clothing" | "ball";
type Route = "dock_01" | "dock_02";
const categories: Category[] = ["fruit","toy","clothing","ball"];
const routes: Route[] = ["dock_01","dock_02"];

export interface Config {
  mode: Mode;
  goal: number;
  phase_targets: {sorting:number; outbound:number};
  total_time_ms: number;
  base_time_ms: number;
  bundle_limit: number;
  hp_discount_pct: number;
  seed: number;
  route_ids: Route[];
}
interface Item { id:string; category:Category; x:number; y:number; golden:boolean }
interface Box { id:string; route:Route; junction_ms:number }
export interface Checkpoint {
  phase: "sorting"|"outbound";
  accepted_seq:number;
  elapsed_ms:number;
  health_u:number;
  delivered:number;
  misses:number;
  sorting_count:number;
  outbound_count:number;
  max_bundle:number;
  golden_count:number;
  bundle_bonus_count:number;
  streak:number;
  streak_awards:number;
  paused:boolean;
  alcohol_active:boolean;
  terminal_reason:"exhausted"|"alcohol"|null;
  first_40:{elapsed_ms:number;hp_used_u:number;misses:number}|null;
  board:Item[];
  board_number:number;
  truck_counts:Record<string,number>;
  switch_route:Route;
  box_index:number;
  /** 출고 단계가 시작된 근무 시각. 상자 분기 시각의 기준이며 분류 중에는 null이다. */
  outbound_started_ms:number|null;
  /** 다음 분류 끌기를 시작할 수 있는 가장 이른 근무 시각. 속도 하한 검사에 쓴다. */
  drop_ready_ms:number;
}
function random(seed:number,index:number):number {
  let n=(seed ^ Math.imul(index+1,0x9e3779b1))>>>0;
  n^=n>>>16;n=Math.imul(n,0x21f0aaad);n^=n>>>15;n=Math.imul(n,0x735a2d97);n^=n>>>15;
  return n>>>0;
}
// Trial board: four 5-cell connected rows; golden spawn frequency is pending approval.
function boardFor(seed:number,batch:number):Item[] {
  const order=[...categories];
  for(let i=order.length-1;i>0;i--){
    const j=random(seed,batch*4+i)%(i+1);
    [order[i],order[j]]=[order[j],order[i]];
  }
  return order.flatMap((category,y)=>Array.from({length:5},(_,x)=>({id:"s"+batch+"_"+(y*5+x),category,x,y,golden:false})));
}
/** startedMs부터 마감 전까지 분기점에 도착하는 상자. 상자 순서와 방향은 시작 시각과 무관하다. */
export function schedule(config:Config,rules:RuleSet,startedMs=0):Box[] {
  const boxes:Box[]=[];
  const {first_junction_ms,interval_choices_ms}=rules.outbound;
  let elapsed=startedMs+first_junction_ms;
  let i=0;
  while(elapsed<config.total_time_ms){
    boxes.push({id:"b"+i,route:routes[random(config.seed,i)%2],junction_ms:elapsed});
    elapsed+=interval_choices_ms[random(config.seed,1000+i)%interval_choices_ms.length];i++;
  }
  return boxes;
}
/** 통합 근무에서 두 번 나눠 받는 분류 배치. 오프라인에서도 이어 할 수 있게 시작 전에 내려준다. */
export const sortingBoards=(config:Config)=>Array.from({length:config.phase_targets.sorting/20},(_,i)=>boardFor(config.seed,i));
function firstSwitch(config:Config,rules:RuleSet):Route {
  return rules.outbound.align_first_switch?routes[random(config.seed,0)%2]:"dock_01";
}
function startOutbound(state:Checkpoint,config:Config,rules:RuleSet,elapsed:number) {
  state.phase="outbound";
  state.outbound_started_ms=elapsed;
  state.switch_route=firstSwitch(config,rules);
}
export function initial(config:Config,rules:RuleSet,hp:number,alcohol:boolean):Checkpoint {
  const outbound=config.mode==="outbound_only";
  return {phase:outbound?"outbound":"sorting",accepted_seq:0,elapsed_ms:0,health_u:hp,delivered:0,misses:0,sorting_count:0,outbound_count:0,max_bundle:0,golden_count:0,bundle_bonus_count:0,streak:0,streak_awards:0,paused:false,alcohol_active:alcohol,terminal_reason:null,first_40:null,board:outbound?[]:boardFor(config.seed,0),board_number:0,truck_counts:{fruit:0,toy:0,clothing:0,ball:0,dock_01:0,dock_02:0},switch_route:outbound?firstSwitch(config,rules):"dock_01",box_index:0,outbound_started_ms:outbound?0:null,drop_ready_ms:0};
}
export function modePlan(mode:Mode, rules:RuleSet) {
  if(mode!=="integrated") return {goal:20,phase_targets:{sorting:mode==="sorting_only"?20:0,outbound:mode==="outbound_only"?20:0},base_time_ms:30000};
  if(!rules.integrated) return null;
  const {sorting,outbound,time_ms}=rules.integrated;
  return {goal:sorting+outbound,phase_targets:{sorting,outbound},base_time_ms:time_ms};
}
export function trialConfig(mode:Mode, rules:RuleSet, seed:number, extraTime:number, discount:number, capacity:number):Config {
  const {goal,phase_targets,base_time_ms}=modePlan(mode,rules)??reject(422,"RULE_PENDING","통합 근무를 지원하지 않는 규칙 버전입니다.");
  return {mode,goal,phase_targets,base_time_ms,total_time_ms:base_time_ms+extraTime,bundle_limit:6+capacity,hp_discount_pct:discount,seed,route_ids:routes};
}
const adjacent=(a:{x:number;y:number},b:{x:number;y:number})=>Math.max(Math.abs(a.x-b.x),Math.abs(a.y-b.y))<=1;
function invalid(message:string):never { reject(422,"INVALID_EVENT",message); }
function collectPath(state:Checkpoint, raw:unknown, limit:number):Item[] {
  if(!Array.isArray(raw)||raw.length<1||raw.length>100) invalid("분류 경로가 잘못되었습니다.");
  let previous:{x:number;y:number}|null=null;
  const selected:Item[]=[];
  for(const point of raw){
    if(!Array.isArray(point)||point.length!==2) invalid("격자 좌표가 필요합니다.");
    const cell={x:integer(point[0],"x",0,4),y:integer(point[1],"y",0,3)};
    if(previous&&!adjacent(previous,cell)) invalid("분류 경로에 누락된 격자가 있습니다.");
    previous=cell;
    const item=state.board.find(t=>t.x===cell.x&&t.y===cell.y);
    if(!selected.length&&!item) invalid("첫 경로는 물품에서 시작해야 합니다.");
    if(!item||selected.some(t=>t.id===item.id)||selected.length>=limit) continue;
    if(selected.length && (item.category!==selected[0].category || !selected.some(t=>adjacent(t,item)))) continue;
    selected.push(item);
  }
  return selected;
}
function gravity(board:Item[]) {
  // Keep item order in each column; fill empty cells at the top.
  for(let x=0;x<5;x++){
    const column=board.filter(item=>item.x===x).sort((a,b)=>b.y-a.y);
    column.forEach((item,i)=>{item.y=3-i;});
  }
}
function applyCost(state:Checkpoint, config:Config, initialHp:number, cost:number, success:boolean, elapsed:number) {
  state.health_u=Math.max(0,state.health_u-cost*(100-config.hp_discount_pct)/100);
  if(!success) state.misses++;
  if(!state.first_40&&state.delivered>=40) state.first_40={elapsed_ms:elapsed,hp_used_u:initialHp-state.health_u,misses:state.misses};
  if(!success&&state.alcohol_active) state.terminal_reason="alcohol";
  else if(state.health_u===0) state.terminal_reason="exhausted";
}
function drop(state:Checkpoint,config:Config,rules:RuleSet,initialHp:number,event:Record<string,unknown>,elapsed:number) {
  if(state.phase!=="sorting") invalid("분류 단계가 아닙니다.");
  const target=str(event.target,"target") as Category;
  if(!categories.includes(target)) invalid("분류 트럭 ID를 확인해 주세요.");
  const selected=collectPath(state,event.path,config.bundle_limit);
  const ids=event.item_ids;
  if(!Array.isArray(ids)||ids.length===0||ids.length!==selected.length||ids.some((id,i)=>id!==selected[i].id)) invalid("경로와 선택 물품이 일치하지 않습니다.");
  const timing=rules.drop_timing;
  if(timing){
    if(elapsed<state.drop_ready_ms+timing.per_item_ms*selected.length) reject(422,"TOO_FAST","사람이 조작할 수 있는 속도를 넘은 분류 기록입니다.");
    state.drop_ready_ms=elapsed+timing.return_ms;
  }
  if(selected[0].category!==target){
    applyCost(state,config,initialHp,rules.stamina.mistake_u,false,elapsed);
    return;
  }
  const count=selected.length;
  state.delivered+=count;
  state.sorting_count+=count;
  state.max_bundle=Math.max(state.max_bundle,count);
  if(count>=4) state.bundle_bonus_count++;
  state.golden_count+=selected.filter(i=>i.golden).length;
  state.truck_counts[target]=(state.truck_counts[target]+count)%10;
  state.board=state.board.filter(item=>!selected.some(t=>t.id===item.id));
  gravity(state.board);
  applyCost(state,config,initialHp,rules.stamina.sorting_base_u+rules.stamina.sorting_item_u*count,true,elapsed);
  // 종료가 확정되면 추가 입고와 출고 전환을 하지 않는다.
  if(state.terminal_reason||state.board.length) return;
  if(config.mode==="integrated"&&state.sorting_count>=config.phase_targets.sorting) startOutbound(state,config,rules,elapsed);
  else {
    state.board=boardFor(config.seed,++state.board_number);
    // 입고 중에는 시계가 멈춘 채 손이 돌아올 수 있다.
    state.drop_ready_ms=elapsed;
  }
}
function judgeBox(state:Checkpoint,config:Config,rules:RuleSet,hp:number,event:Record<string,unknown>,elapsed:number,box:Box|undefined) {
  if(state.phase!=="outbound"||!box||event.box_id!==box.id||elapsed!==box.junction_ms) invalid("다음 상자의 분기 시점 또는 ID가 일치하지 않습니다.");
  if(event.switch_route!==undefined&&event.switch_route!==state.switch_route) invalid("스위치 기록이 일치하지 않습니다.");
  state.box_index++;
  const success=state.switch_route===box.route;
  if(success){
    state.delivered++;
    state.outbound_count++;
    state.streak++;
    state.max_bundle=Math.max(1,state.max_bundle);
    if(state.streak%5===0) state.streak_awards++;
    state.truck_counts[box.route]=(state.truck_counts[box.route]+1)%10;
  }else state.streak=0;
  applyCost(state,config,hp,success?rules.stamina.outbound_u:rules.stamina.mistake_u,success,elapsed);
}
export function validateEvents(raw:unknown):Record<string,unknown>[] {
  if(!Array.isArray(raw)||raw.length>48) reject(422,"INVALID_EVENT","이벤트 배열은 48건까지 전송할 수 있습니다.");
  return raw.map(object);
}
/** 출고 단계의 상자 일정. 이전 버전에서 저장된 체크포인트에는 시작 시각이 없으며 0으로 본다. */
export function activeBoxes(config:Config,rules:RuleSet,state:Checkpoint):Box[] {
  return state.phase==="outbound"?schedule(config,rules,state.outbound_started_ms??0):[];
}
export function replay(config:Config, rules:RuleSet, before:Checkpoint, initialHp:number, events:Record<string,unknown>[], wallMs:number):Checkpoint {
  const state=structuredClone(before);
  let boxes=activeBoxes(config,rules,state);
  for(const event of events){
    const seq=integer(event.seq,"seq",1), elapsed=integer(event.elapsed_ms,"elapsed_ms",0,config.total_time_ms-1);
    if(seq!==state.accepted_seq+1||elapsed<state.elapsed_ms||elapsed>wallMs+1000||state.terminal_reason) invalid("행동 순서, 시계 또는 종료 상태가 유효하지 않습니다.");
    const type=str(event.type,"type");
    const due=boxes[state.box_index];
    if(!state.paused && due && elapsed>=due.junction_ms && type!=="outbound_judgement") invalid("분기점에 도착한 상자를 먼저 판정해 주세요.");
    if(state.paused && type!=="resume") invalid("정지 중에는 새 행동을 처리할 수 없습니다.");
    switch(type){
      case "pause": state.paused=true; break;
      case "resume":
        if(!state.paused||elapsed!==state.elapsed_ms) invalid("재개 시 진행 시간은 정지 시점과 같아야 합니다.");
        state.paused=false;
        // 정지 중에도 시계가 멈춘 채 손이 돌아올 수 있다.
        state.drop_ready_ms=Math.min(state.drop_ready_ms??0,elapsed);break;
      case "sorting_drop":
        drop(state,config,rules,initialHp,event,elapsed);
        boxes=activeBoxes(config,rules,state);
        break;
      case "cancel_selection":
        if(state.phase!=="sorting") invalid("분류 단계만 선택을 취소할 수 있습니다.");
        break;
      case "switch_toggle":
        if(state.phase!=="outbound") invalid("출고 단계가 아닙니다.");
        state.switch_route=state.switch_route==="dock_01"?"dock_02":"dock_01";
        break;
      case "outbound_judgement": judgeBox(state,config,rules,initialHp,event,elapsed,due);break;
      default: invalid("승인되지 않은 시험 이벤트입니다.");
    }
    state.accepted_seq=seq;
    state.elapsed_ms=elapsed;
  }
  return state;
}
export function finishReason(config:Config,rules:RuleSet,state:Checkpoint,reason:unknown,wallMs:number,metrics:unknown):"time_limit"|"exhausted"|"alcohol" {
  if(state.terminal_reason){
    if(reason!==state.terminal_reason) invalid("서버 종료 사유와 다릅니다.");
    return state.terminal_reason;
  }
  if(reason!=="time_limit"||state.paused||wallMs<config.total_time_ms) invalid("아직 정상적으로 종료할 수 없습니다.");
  const claim=object(metrics);
  if(claim.elapsed_ms!==config.total_time_ms) invalid("마감 시간 기록이 다릅니다.");
  if(state.phase==="outbound"&&state.box_index!==activeBoxes(config,rules,state).length) invalid("마감 전 상자 판정 기록을 모두 제출해 주세요.");
  state.elapsed_ms=config.total_time_ms;
  return "time_limit";
}
export function wages(state:Checkpoint,config:Config,rules:RuleSet,completedShifts:number) {
  const rate=rules.wage;
  const base_count=Math.min(config.goal,state.delivered),overtime_count=Math.max(0,state.delivered-config.goal);
  const base_krw=base_count*rate.base_krw,goal_krw=state.delivered>=config.goal?(completedShifts===0?rate.first_goal_krw:rate.goal_krw):0;
  const overtime_krw=overtime_count*rate.overtime_krw,bundle_krw=state.bundle_bonus_count*rate.bundle_krw,streak_krw=state.streak_awards*rate.streak_krw,golden_krw=state.golden_count*rate.golden_krw,penalty_krw=state.misses*rate.penalty_krw;
  const total_krw=Math.max(0,base_krw+goal_krw+overtime_krw+bundle_krw+streak_krw+golden_krw-penalty_krw);
  return {base_count,overtime_count,wages:{base_krw,goal_krw,overtime_krw,bundle_krw,streak_krw,golden_krw,penalty_krw,total_krw}};
}
export function eventError(error:unknown):never {
  if(error instanceof ApiError && error.code==="INVALID_REQUEST") invalid(error.message);
  throw error;
}
