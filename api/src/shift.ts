import { all, first, stmt, hash, stable, now, reject, str, integer, snapshot, Change, Database, Env, Player, Statement, RULE, RANKS, THRESHOLDS, WATER_HP, nextPlayer, commit, health, wallet, checkRevision, kstDay, kstWeek, resetAt, ago, SHIFT_TTL_MS } from "./db";
import { openShift, closeStale, ensureUnlocked, gearList, effects, promotion, bestWrite } from "./account";
import { Config, Checkpoint, Mode, initial, trialConfig, replay, finishReason, wages, validateEvents, outboundPlan, activeBoxes, sortingBoards, modePlan, eventError } from "./game";
import { rulesFor, SUSPECT_FIRST_40_MS, TOP_CHALLENGE } from "./rules";
import { adUsage, adsEnabled, bonusOffer, unclaimedRewards, BONUS } from "./ads";

interface ShiftRow {
  shift_id:string;
  player_id:string;
  mode:Mode;
  status:string;
  rule_version:string;
  config_json:string;
  seed:number;
  initial_hp_u:number;
  alcohol_active:number;
  prepared_at:string;
  started_at:string|null;
  ended_at:string|null;
  terminal_reason:string|null;
  accepted_seq:number;
  checkpoint_json:string;
  checkpoint_revision:number;
}
const modeFor=(p:Player):Mode=>p.completed_shifts===0?"sorting_only":p.completed_shifts===1?"outbound_only":"integrated";
const offerId=(p:Player)=>String(p.revision)+":"+String(Math.floor(Date.now()/300000));
export async function briefing(env:Env,p:Player) {
  const [gear,active]=await Promise.all([gearList(env.DB),openShift(env.DB,p.player_id)]);
  const effect=effects(gear,p.equipped_ids),mode=modeFor(p);
  const plan=modePlan(mode,rulesFor(RULE)),duration=plan?.base_time_ms??0;
  const reason=active?"SHIFT_LOCKED":p.health_u<WATER_HP?"LOW_HEALTH":!plan||env.TRIAL_MODE!=="true"?"RULE_PENDING":null;
  const expiry=(Math.floor(Date.now()/300000)+1)*300000;
  const bosses=["김반장","박주임","최대리","정과장","오센터장","황회장"];
  return {player:snapshot(p),offer:{offer_id:offerId(p),rule_version:RULE,mode,goal:plan?.goal??0,phase_targets:plan?.phase_targets??null,base_time_ms:duration,extra_time_ms:effect.extra_time_ms,total_time_ms:duration+effect.extra_time_ms,bundle_limit:6+effect.extra_capacity,alcohol_pending:Boolean(p.alcohol_pending),expires_at:new Date(expiry).toISOString()},
    boss:{asset_id:"brief.boss_lv"+p.level,name:bosses[p.level-1],line:"형님, 오늘도 함께 작업합시다!"},can_start:reason===null,blocked_reason:reason};
}
async function ownShift(db:Database,p:Player,id:string) {
  const row=await first<ShiftRow>(db,"SELECT * FROM shifts WHERE shift_id=? AND player_id=?",id,p.player_id);
  if(!row) reject(404,"SHIFT_NOT_FOUND","근무를 확인할 수 없습니다.");
  // 시작한 지 24시간이 지나면 정산하지 않는다. DB 상태는 다음 근무를 준비할 때 확정한다.
  if(row.status==="active"&&row.started_at!<=ago(SHIFT_TTL_MS)) return {...row,status:"abandoned",terminal_reason:"expired"};
  return row;
}
const readConfig=(s:ShiftRow):Config=>JSON.parse(s.config_json);
const readState=(s:ShiftRow):Checkpoint=>JSON.parse(s.checkpoint_json);
function dto(row:ShiftRow,state=readState(row),status=row.status) {
  const c=readConfig(row),rules=rulesFor(row.rule_version);
  return {shift_id:row.shift_id,status,mode:row.mode,phase:state.phase,rule_version:row.rule_version,seed:row.seed,phase_targets:{sorting:c.phase_targets.sorting,outbound:c.phase_targets.outbound},
    limits:{goal:c.goal,total_time_ms:c.total_time_ms,bundle_limit:c.bundle_limit,hp_discount_pct:c.hp_discount_pct},
    initial_hp_u:row.initial_hp_u,accepted_seq:state.accepted_seq,checkpoint:state,alcohol_active:Boolean(row.alcohol_active),deadline_policy:"time_limit_exclusive",route_ids:c.route_ids,stamina_cost:rules.stamina,drop_timing:rules.drop_timing,box_schedule:activeBoxes(c,rules,state),
    belt:rules.belt,...(c.mode==="integrated"?{sorting_boards:sortingBoards(c,rules)}:{}),...(c.mode==="integrated"||(rules.belt&&c.mode==="outbound_only")?{outbound_plan:outboundPlan(c,rules)}:{}),started_at:row.started_at};
}
export async function getShift(db:Database,p:Player,id:string){
  const row=await ownShift(db,p,id);
  return {shift:dto(row),player:snapshot(p)};
}
export async function prepare(env:Env,c:Change) {
  checkRevision(c);await ensureUnlocked(c.db,c.player.player_id);
  if(env.TRIAL_MODE!=="true") reject(422,"RULE_PENDING","이 근무 규칙은 아직 승인되지 않았습니다.");
  if(c.player.health_u<WATER_HP) reject(422,"LOW_HEALTH","체력 30% 이상이 필요합니다.");
  if(c.body.offer_id!==offerId(c.player)) reject(409,"OFFER_EXPIRED","최신 브리핑 정보를 다시 조회해 주세요.",true);
  const mod=modeFor(c.player),gear=await gearList(c.db),effect=effects(gear,c.player.equipped_ids);
  const rules=rulesFor(RULE),seed=crypto.getRandomValues(new Uint32Array(1))[0];
  const config=trialConfig(mod,rules,seed,effect.extra_time_ms,effect.hp_discount_pct,effect.extra_capacity,c.player.level);
  const id=crypto.randomUUID(),state=initial(config,rules,c.player.health_u,Boolean(c.player.alcohol_pending));
  const row:ShiftRow={shift_id:id,player_id:c.player.player_id,mode:mod,status:"prepared",rule_version:RULE,config_json:JSON.stringify(config),seed,initial_hp_u:c.player.health_u,alcohol_active:0,prepared_at:c.time,started_at:null,ended_at:null,terminal_reason:null,accepted_seq:0,checkpoint_json:JSON.stringify(state),checkpoint_revision:0};
  return commit(c,nextPlayer(c.player),{shift_id:id,status:"prepared",prepare_token:id,config:{...config,initial_checkpoint:state,box_schedule:activeBoxes(config,rules,state)},shift:dto(row)},[
    ...closeStale(c.db,c.player.player_id,c.time),
    stmt(c.db,"INSERT INTO shifts(shift_id,player_id,mode,status,rule_version,config_json,seed,initial_hp_u,alcohol_active,prepared_at,checkpoint_json) VALUES(?,?,?,?,?,?,?,?,?,?,?)",id,c.player.player_id,mod,"prepared",RULE,JSON.stringify(config),seed,c.player.health_u,0,c.time,JSON.stringify(state))
  ]);
}
export async function start(c:Change,id:string) {
  const row=await ownShift(c.db,c.player,id);
  if(row.status==="active") return commit(c,c.player,{status:"active",shift:dto(row),started_at:row.started_at,checkpoint:readState(row)});
  checkRevision(c);
  if(row.status!=="prepared"||c.body.prepare_token!==id) reject(409,"SHIFT_STATE","준비된 근무를 확인해 주세요.");
  if(Date.now()-Date.parse(row.prepared_at)>300000) reject(409,"OFFER_EXPIRED","준비된 근무를 취소하고 다시 준비해 주세요.");
  if(c.player.health_u<WATER_HP) reject(422,"LOW_HEALTH","체력 30% 이상이 필요합니다.");
  const alcohol=c.player.alcohol_pending;
  const state=initial(readConfig(row),rulesFor(row.rule_version),c.player.health_u,Boolean(alcohol));
  const next=nextPlayer(c.player,{alcohol_pending:0});
  const activeRow={...row,status:"active",started_at:c.time,alcohol_active:alcohol,initial_hp_u:next.health_u};
  return commit(c,next,{status:"active",started_at:c.time,shift:dto(activeRow,state),checkpoint:state},[
    stmt(c.db,"UPDATE shifts SET status='active',started_at=?,initial_hp_u=?,alcohol_active=?,checkpoint_json=?,last_ack_at=? WHERE shift_id=?",c.time,next.health_u,alcohol,JSON.stringify(state),c.time,id)
  ]);
}
export async function cancel(c:Change,id:string) {
  const row=await ownShift(c.db,c.player,id);
  if(row.status==="cancelled") return commit(c,c.player,{status:"cancelled"});
  if(row.status!=="prepared") reject(409,"SHIFT_STATE","준비 중인 근무만 취소할 수 있습니다.");
  return commit(c,nextPlayer(c.player),{status:"cancelled"},[stmt(c.db,"UPDATE shifts SET status='cancelled',ended_at=?,terminal_reason='cancelled' WHERE shift_id=?",c.time,id)]);
}
function wall(row:ShiftRow) {
  if(!row.started_at) reject(409,"SHIFT_STATE","시작되지 않은 근무입니다.");
  return Math.max(0,Date.now()-Date.parse(row.started_at));
}
async function collect(c:Change,row:ShiftRow,allowEmpty:boolean) {
  if(row.status!=="active") reject(409,"SHIFT_STATE","진행 중인 근무를 확인해 주세요.");
  const from=integer(c.body.from_seq,"from_seq");
  const events=validateEvents(c.body.events);
  if(!allowEmpty&&!events.length) reject(422,"INVALID_EVENT","체크포인트는 새로운 행동이 필요합니다.");
  if(from>row.accepted_seq) reject(409,"SEQ_CONFLICT","서버의 accepted_seq를 다시 확인해 주세요.",true);
  const digest=await hash(stable(events));
  if(from<row.accepted_seq){
    if(allowEmpty) reject(409,"SEQ_CONFLICT","최신 accepted_seq부터 종료 데이터를 제출해 주세요.",true);
    const last=events.length?integer(events[events.length-1].seq,"seq"):from;
    const old=await first<{event_hash:string}>(c.db,"SELECT event_hash FROM shift_events WHERE shift_id=? AND from_seq=? AND seq=?",row.shift_id,from,last);
    if(old?.event_hash===digest) return {duplicate:true,state:readState(row),writes:[] as Statement[]};
    reject(409,"SEQ_CONFLICT","이미 접수한 행동과 일치하지 않습니다.",true);
  }
  let state:Checkpoint;
  try {state=replay(readConfig(row),rulesFor(row.rule_version),readState(row),row.initial_hp_u,events,wall(row));}
  catch(error){eventError(error);}
  const writes:Statement[]=[];
  if(events.length) writes.push(stmt(c.db,"INSERT INTO shift_events VALUES(?,?,?,?,?,?,?,?)",row.shift_id,from,state.accepted_seq,digest,"batch",state.elapsed_ms,JSON.stringify(events),c.time));
  return {duplicate:false,state,writes};
}
function shiftUpdate(c:Change,row:ShiftRow,state:Checkpoint,status:string,reason:string|null=null) {
  return stmt(c.db,"UPDATE shifts SET status=?,checkpoint_json=?,accepted_seq=?,checkpoint_revision=checkpoint_revision+1,terminal_reason=?,ended_at=?,last_ack_at=? WHERE shift_id=?",
    status,JSON.stringify(state),state.accepted_seq,reason??state.terminal_reason,status==="settled"||status==="abandoned"?c.time:null,c.time,row.shift_id);
}
export async function checkpoint(c:Change,id:string) {
  const row=await ownShift(c.db,c.player,id);
  const {duplicate,state,writes}=await collect(c,row,false);
  if(duplicate) return commit(c,c.player,{status:row.status,accepted_seq:state.accepted_seq,checkpoint:state});
  const next=nextPlayer(c.player,{health_u:state.health_u});
  writes.push(shiftUpdate(c,row,state,"active"));
  if(next.health_u!==c.player.health_u) writes.push(health(c,next,"shift_checkpoint"));
  return commit(c,next,{status:"active",accepted_seq:state.accepted_seq,checkpoint:state},writes);
}
export async function abandon(c:Change,id:string) {
  const row=await ownShift(c.db,c.player,id);
  if(row.status==="abandoned") return commit(c,c.player,{status:"abandoned",discarded_result:true});
  const reason=c.body.reason;
  if(reason!=="gave_up"&&reason!=="interrupted") reject(422,"INVALID_REQUEST","근무 중단 사유가 필요합니다.");
  const {state,writes}=await collect(c,row,true);
  if(state.terminal_reason) reject(409,"FINISH_REQUIRED","이미 종료된 근무의 정상 정산을 완료해 주세요.");
  const next=nextPlayer(c.player,{health_u:state.health_u});
  writes.push(shiftUpdate(c,row,state,"abandoned",reason));
  if(next.health_u!==c.player.health_u) writes.push(health(c,next,"shift_abandon"));
  return commit(c,next,{status:"abandoned",discarded_result:true,accepted_seq:state.accepted_seq},writes);
}
async function promotedLevel(db:Database,p:Player,delivered:number,challenge:boolean) {
  let level=p.level;
  while(level<5&&delivered>=THRESHOLDS[level]) level++;
  if(level!==5||delivered<THRESHOLDS[5]) return level;
  // 도전은 누적량을 채우기 전에 달성해도 인정한다.
  const done=challenge||await first(db,"SELECT 1 AS ok FROM shift_results r JOIN shifts s ON s.shift_id=r.shift_id WHERE r.player_id=? AND s.mode='integrated' AND r.delivered>=? AND r.misses<=? AND r.ranking_status<>'held' LIMIT 1",p.player_id,TOP_CHALLENGE.delivered,TOP_CHALLENGE.max_misses);
  return done?6:5;
}
async function resultRow(db:Database,id:string) {
  return first<{result_json:string,ranking_status:string}>(db,"SELECT result_json,ranking_status FROM shift_results WHERE shift_id=?",id);
}
export async function getResult(env:Env,p:Player,id:string) {
  const db=env.DB;
  const row=await ownShift(db,p,id);
  const stored=await resultRow(db,id);
  const canContinue=row.status==="settled"||row.status==="abandoned"||row.status==="cancelled";
  return {status:row.status,result:stored?JSON.parse(stored.result_json):null,player:snapshot(p),ranking_status:stored?.ranking_status??"pending",bonus_ad:stored?await bonusOffer(env,db,p,id):null,allowed_actions:canContinue?[p.health_u>=WATER_HP?"briefing":"pantry","ranking","lobby"]:["lobby"]};
}
export async function finish(env:Env,c:Change,id:string) {
  const row=await ownShift(c.db,c.player,id);
  if(row.status==="settled"){
    const {player: _snapshot, ...data}=await getResult(env,c.player,id);
    return commit(c,c.player,data);
  }
  const {state,writes}=await collect(c,row,true);
  const config=readConfig(row),rules=rulesFor(row.rule_version);
  const reason=finishReason(config,rules,state,c.body.end_reason,wall(row),c.body.client_metrics);
  const bonusUsed=await adUsage(c.db,c.player,"shift_bonus"),bonusReason=!adsEnabled(env,"shift_bonus")?"AD_NOT_CONFIGURED":bonusUsed>=BONUS.daily_limit?"AD_LIMIT":null;
  const resultId=crypto.randomUUID(), sums=wages(state,config,rules,c.player.completed_shifts);
  const cumulative=c.player.cumulative_delivered+state.delivered;
  // 사람이 내기 어려운 속도는 급여와 누적만 인정하고 랭킹·도전·노선 목표에서 뺀다.
  const held=state.first_40!==null&&state.first_40.elapsed_ms<SUSPECT_FIRST_40_MS,rankingStatus=held?"held":"ready";
  const challenge=!held&&config.mode==="integrated"&&state.delivered>=TOP_CHALLENGE.delivered&&state.misses<=TOP_CHALLENGE.max_misses;
  const level=await promotedLevel(c.db,c.player,cumulative,challenge);
  const next=nextPlayer(c.player,{health_u:state.health_u,balance_krw:c.player.balance_krw+sums.wages.total_krw,cumulative_delivered:cumulative,level,completed_shifts:c.player.completed_shifts+1});
  const metrics=held?[]:[{category:"delivery",metric:state.delivered,sort:-state.delivered,misses:state.misses},{category:"wage",metric:sums.wages.total_krw,sort:-sums.wages.total_krw,misses:state.misses}];
  // 분류왕과 체력왕은 조건이 같은 통합 근무만 비교한다.
  if(!held&&state.first_40&&config.mode==="integrated"){
    metrics.push({category:"speed",metric:state.first_40.elapsed_ms,sort:state.first_40.elapsed_ms,misses:state.first_40.misses});
    metrics.push({category:"stamina",metric:state.first_40.hp_used_u,sort:state.first_40.hp_used_u,misses:state.first_40.misses});
  }
  const week=kstWeek(new Date(c.time));
  const previousBest=await all<{category:string,sort_metric:number,misses:number}>(c.db,"SELECT category,sort_metric,misses FROM ranking_best WHERE player_id=? AND period='all' AND period_key='all'",c.player.player_id);
  const newBest=metrics.filter(m=>{
    const old=previousBest.find(b=>b.category===m.category);
    return !old||m.sort<old.sort_metric||(m.sort===old.sort_metric&&m.misses<old.misses);
  }).map(m=>m.category);
  const result={id:resultId,shift_id:id,rule_version:row.rule_version,end_reason:reason,goal_reached:state.delivered>=config.goal,base_count:sums.base_count,overtime_count:sums.overtime_count,delivered:state.delivered,sorting_count:state.sorting_count,outbound_count:state.outbound_count,misses:state.misses,max_bundle:state.max_bundle,hp_before_u:row.initial_hp_u,hp_after_u:next.health_u,hp_used_u:row.initial_hp_u-next.health_u,first_40:state.first_40,wages:{...sums.wages,balance_before_krw:c.player.balance_krw,balance_after_krw:next.balance_krw},promotion:{old_level:c.player.level,new_level:level,new_photo_ids:Array.from({length:level-c.player.level},(_,i)=>["A","B","C"].map(x=>String(c.player.level+i+1)+x)).flat()},new_best_categories:newBest,ended_at:c.time};
  writes.push(stmt(c.db,`INSERT INTO shift_results(result_id,shift_id,player_id,ended_at,rule_version,reason,goal_reached,delivered,sorting_count,outbound_count,base_count,overtime_count,misses,max_bundle,golden_count,bundle_bonus_count,streak_awards,first40_ms,first40_hp_u,first40_misses,health_before_u,health_after_u,hp_used_u,wage_detail_json,total_krw,ranking_status,result_json)
    VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,resultId,id,next.player_id,c.time,row.rule_version,reason,Number(result.goal_reached),state.delivered,state.sorting_count,state.outbound_count,sums.base_count,sums.overtime_count,state.misses,state.max_bundle,state.golden_count,state.bundle_bonus_count,state.streak_awards,state.first_40?.elapsed_ms??null,state.first_40?.hp_used_u??null,state.first_40?.misses??null,row.initial_hp_u,next.health_u,row.initial_hp_u-next.health_u,JSON.stringify(result.wages),sums.wages.total_krw,rankingStatus,JSON.stringify(result)));
  for(const m of metrics){
    writes.push(bestWrite(c.db,next.player_id,m.category,"all","all",resultId,m.metric,m.sort,m.misses,c.time));
    writes.push(bestWrite(c.db,next.player_id,m.category,"weekly",week,resultId,m.metric,m.sort,m.misses,c.time));
  }
  writes.push(shiftUpdate(c,row,state,"settled",reason),wallet(c,next,"shift_reward",sums.wages.total_krw));
  if(next.health_u!==c.player.health_u) writes.push(health(c,next,"shift_finish"));
  return commit(c,next,{status:"settled",result,result_id:resultId,ranking_status:rankingStatus,bonus_ad:{available:bonusReason===null,blocked_reason:bonusReason,reward_krw:BONUS.reward_krw,remaining:Math.max(0,BONUS.daily_limit-bonusUsed),reset_at:resetAt(kstDay())},allowed_actions:[next.health_u>=WATER_HP?"briefing":"pantry","ranking","lobby"]},writes);
}
export async function lobby(db:Database,p:Player){
  const [active,rewards,latest]=await Promise.all([openShift(db,p.player_id),unclaimedRewards(db,p),first<{shift_id:string,result_json:string}>(db,"SELECT shift_id,result_json FROM shift_results WHERE player_id=? ORDER BY ended_at DESC LIMIT 1",p.player_id)]);
  const reason=active?"SHIFT_LOCKED":p.health_u<WATER_HP?"LOW_HEALTH":modePlan(modeFor(p),rulesFor(RULE))?null:"RULE_PENDING";
  const result=latest?JSON.parse(latest.result_json):null;
  return {player:snapshot(p),actions:{can_work:reason===null,blocked_reason:reason},last_result:latest?{result_id:result.id,shift_id:latest.shift_id,promoted:result.promotion.new_level>result.promotion.old_level,new_best:result.new_best_categories.length>0}:null,active_shift:active,unclaimed_ad_rewards:rewards,pending_operations:[]};
}
