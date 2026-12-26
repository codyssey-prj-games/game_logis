import {
  all, first, stmt, hash, now, reject, str, integer, idempotency, playerById, snapshot,
  Change, Database, Env, Player, SQLValue, Statement, RULE, RANKS, THRESHOLDS, MAX_HP, WATER_HP,
  checkRevision, nextPlayer, commit, health, wallet, kstDay, kstWeek, resetAt, ago, SHIFT_TTL_MS, PREPARED_TTL_MS
} from "./db";
import { GROWTH_GOALS, TOP_CHALLENGE, WATER_STEPS_U } from "./rules";
import { googleSubject } from "./google";
import { adUsage, adsEnabled, REST_LIMIT, REST_OPTIONS_U } from "./ads";

export interface Gear {
  gear_id: string;
  name: string;
  category: string;
  price_krw: number | null;
  effect_type: string;
  effect_value: number | null;
  unlock_level: number | null;
  asset_id: string;
  enabled: number;
}
interface Snack {
  product_id: string;
  name: string;
  category: string;
  price_krw: number;
  recovery_hp_u: number;
  alcohol: number;
  water: number;
  asset_id: string;
  enabled: number;
}
export interface OpenShift {
  shift_id: string;
  status: string;
  mode: string;
}
export const openShift = (db: Database, id: string) =>
  first<OpenShift>(db, "SELECT shift_id,status,mode FROM shifts WHERE player_id=? AND status IN ('prepared','active','settling','giving_up') AND NOT (status='active' AND started_at<=?) AND NOT (status='prepared' AND prepared_at<=?)", id, ago(SHIFT_TTL_MS), ago(PREPARED_TTL_MS));
/** 오래된 근무를 중단으로 확정한다. 다음 근무를 준비하는 같은 트랜잭션에서 실행한다. */
export const closeStale = (db: Database, id: string, time: string) => [
  stmt(db, "UPDATE shifts SET status='abandoned',terminal_reason='expired',ended_at=? WHERE player_id=? AND status='active' AND started_at<=?", time, id, ago(SHIFT_TTL_MS)),
  stmt(db, "UPDATE shifts SET status='cancelled',terminal_reason='expired',ended_at=? WHERE player_id=? AND status='prepared' AND prepared_at<=?", time, id, ago(PREPARED_TTL_MS))
];
export async function ensureUnlocked(db: Database, id: string) {
  if (await openShift(db, id)) reject(409, "SHIFT_LOCKED", "현재 근무를 마무리한 다음 이용해 주세요.");
}
export const gearList = (db: Database) => all<Gear>(db, "SELECT gear_id,name,category,price_krw,effect_type,effect_value,unlock_level,asset_id,enabled FROM gear_catalog WHERE rule_version=? ORDER BY gear_id", RULE);
export const slotLimit = (level: number) => level >= 5 ? 4 : level >= 3 ? 3 : 2;
export function effects(gear: Gear[], ids: string[]) {
  const sum = { extra_time_ms: 0, hp_discount_pct: 0, extra_capacity: 0 };
  for (const g of gear) {
    if (ids.includes(g.gear_id) && g.enabled && g.effect_value !== null && g.effect_type in sum) {
      sum[g.effect_type as keyof typeof sum] += g.effect_value;
    }
  }
  return { extra_time_ms: Math.min(sum.extra_time_ms, 12000), hp_discount_pct: Math.min(sum.hp_discount_pct, 24), extra_capacity: Math.min(sum.extra_capacity, 6) };
}
export function promotion(p: Player) {
  const level = p.level === 6 ? null : p.level + 1;
  return { next_level: level, next_rank: level ? RANKS[level - 1] : null,
    remaining_delivered: level ? Math.max(0, THRESHOLDS[level - 1] - p.cumulative_delivered) : 0,
    required_challenge: level === 6 ? `통합 근무 한 판 ${TOP_CHALLENGE.delivered}개 이상, 오분류 ${TOP_CHALLENGE.max_misses}회 이하` : null,
    unlock_text: level ? "프로필 3종 추가" : "최고 직급" };
}

/** 새 기기에서 연결된 Google 계정으로 돌아온다. 연결된 적이 없으면 계정을 만들지 않는다. */
async function googleSession(env: Env, request: Request, body: Record<string, unknown>) {
  const key = idempotency(request), db = env.DB, time = now();
  const subject = await googleSubject(env, request, body.id_token);
  const owner = await first<{player_id:string}>(db, "SELECT player_id FROM identities WHERE provider='google' AND subject_hash=?", subject);
  if (!owner) reject(404, "ACCOUNT_NOT_LINKED", "이 Google 계정에 연결된 게임 계정이 없습니다.");
  const token = await hash("logis-session:" + String(body.id_token) + ":" + key), tokenHash = await hash(token);
  await stmt(db, "INSERT OR IGNORE INTO sessions(session_id,token_hash,player_id,expires_at) VALUES(?,?,?,?)", "ss_" + tokenHash.slice(0,32), tokenHash, owner.player_id, new Date(Date.now() + 30 * 86400000).toISOString()).run();
  const stored = await first<{expires_at:string,revoked_at:string|null}>(db, "SELECT expires_at,revoked_at FROM sessions WHERE token_hash=?", tokenHash);
  if (!stored || stored.revoked_at || stored.expires_at <= time) reject(401, "AUTH_REQUIRED", "새 로그인 요청 키를 사용해 주세요.");
  const p = await playerById(db, owner.player_id);
  return { session: { authenticated: true, access_token: token, expires_at: stored.expires_at, provider: "google" }, player: snapshot(p), registration_required: p.nickname === null };
}
/** 계정과 연결된 기록을 모두 지운다. 되돌릴 수 없다. */
export async function deleteAccount(c: Change) {
  checkRevision(c);
  if (c.body.confirm !== "DELETE") reject(422, "INVALID_REQUEST", "계정 삭제 확인이 필요합니다.");
  const { db, player: p } = c, id = p.player_id;
  const own = (table: string) => stmt(db, `DELETE FROM ${table} WHERE player_id=?`, id);
  const shifts = "(SELECT shift_id FROM shifts WHERE player_id=?)";
  // 첫 문장은 revision이 바뀌었으면 삭제 전체를 멈추는 잠금이다.
  await db.batch([
    stmt(db, "INSERT INTO operations(player_id,key,type,request_hash,expected_revision,status,result_json,created_at) VALUES(?,?,?,?,?,'pending','{}',?)", id, c.key, c.path, c.requestHash, p.revision, c.time),
    stmt(db, "DELETE FROM ranking_jobs WHERE result_id IN (SELECT result_id FROM shift_results WHERE player_id=?)", id),
    ...["ad_claims","ranking_best","growth_progress","shift_results"].map(own),
    ...["shift_credits","shift_events"].map(t => stmt(db, `DELETE FROM ${t} WHERE shift_id IN ${shifts}`, id)),
    ...["shifts","water_daily_usage","emergency_water","ad_daily_usage","gear_purchases","health_ledger","wallet_ledger","equipped_gear","player_gear","operations","sessions","identities","players"].map(own)
  ]).catch(error => {
    if (String(error).includes("REVISION_CONFLICT")) reject(409, "REVISION_CONFLICT", "사용자 상태를 다시 조회해 주세요.", true);
    throw error;
  });
  return { deleted: true };
}
interface GrowthBest { first40_hp_u:number|null; total_krw:number|null; first40_ms:number|null; goal_misses:number|null }
/** 노선 목표는 저장하지 않고 정산된 통합 근무 기록에서 계산한다. */
export async function growth(db: Database, p: Player) {
  const best = await first<GrowthBest>(db, `SELECT min(r.first40_hp_u) AS first40_hp_u,max(r.total_krw) AS total_krw,min(r.first40_ms) AS first40_ms,min(CASE WHEN r.goal_reached=1 THEN r.misses END) AS goal_misses
    FROM shift_results r JOIN shifts s ON s.shift_id=r.shift_id WHERE r.player_id=? AND s.mode='integrated' AND r.ranking_status<>'held'`, p.player_id);
  const branches = GROWTH_GOALS.map(goal => {
    const value = best?.[goal.metric] ?? null;
    const steps = goal.targets.map((target, i) => ({ step:i+1, target, achieved: value !== null && (goal.better === "lower" ? value <= target : value >= target) }));
    return { id:goal.id, metric:goal.metric, better:goal.better, best:value, level:steps.filter(s => s.achieved).length, steps };
  });
  return { player:snapshot(p), branches, promotion:promotion(p), policy_status:"approved" };
}
export async function guestSession(env: Env, request: Request, body: Record<string, unknown>) {
  if (body.provider === "google") return googleSession(env, request, body);
  if (env.TRIAL_MODE !== "true" || body.provider !== "guest") reject(422, "AUTH_PROVIDER_UNAVAILABLE", "현재는 시험용 게스트 로그인만 지원합니다.");
  const host = new URL(request.url).hostname;
  const local = ["localhost","127.0.0.1","[::1]"].includes(host);
  if (!local || env.TRIAL_INVITE) {
    if (!env.TRIAL_INVITE) reject(503,"TRIAL_INVITE_REQUIRED","시험 서버 초대키를 설정해 주세요.");
    if (typeof body.invite !== "string" || body.invite.length > 256 ||
        await hash(body.invite) !== await hash(env.TRIAL_INVITE)) reject(403,"INVALID_INVITE","시험 서버 초대키가 필요합니다.");
  }
  const key = idempotency(request);
  const secret = str(body.credential, "credential", 43);
  if (!/^[A-Za-z0-9_-]{43}$/.test(secret)) reject(422, "INVALID_CREDENTIAL", "32바이트 무작위 base64url 게스트 비밀값이 필요합니다.");
  const subject = await hash("logis-guest:" + secret);
  const id = "p_" + subject.slice(0, 32);
  const token = await hash("logis-session:" + secret + ":" + key);
  const tokenHash = await hash(token);
  const db = env.DB;
  const time = now();
  const requestedExpiry = new Date(Date.now() + 30 * 86400000).toISOString();
  const session = await first<{expires_at:string,revoked_at:string|null}>(db, "SELECT expires_at,revoked_at FROM sessions WHERE token_hash=?", tokenHash);
  if (session?.revoked_at || (session && session.expires_at <= time)) reject(401, "AUTH_REQUIRED", "새 로그인 요청 키를 사용해 주세요.");
  if (!session) {
    const identity = await first<{player_id:string}>(db, "SELECT player_id FROM identities WHERE provider='guest' AND subject_hash=?", subject);
    const writes: Statement[] = [];
    if (!identity) {
      writes.push(stmt(db, "INSERT OR IGNORE INTO players(player_id,health_u,balance_krw,created_at) VALUES(?,750000,1200,?)", id, time));
      writes.push(stmt(db, "INSERT OR IGNORE INTO identities(provider,subject_hash,player_id) VALUES('guest',?,?)", subject, id));
    }
    writes.push(stmt(db, "INSERT OR IGNORE INTO sessions(session_id,token_hash,player_id,expires_at) VALUES(?,?,?,?)", "ss_" + tokenHash.slice(0,32), tokenHash, id, requestedExpiry));
    await db.batch(writes);
  }
  const p = await playerById(db, id);
  const stored = await first<{expires_at:string}>(db, "SELECT expires_at FROM sessions WHERE token_hash=?", tokenHash);
  return { session: { authenticated: true, access_token: token, expires_at: stored?.expires_at ?? requestedExpiry, provider: "guest" }, player: snapshot(p), registration_required: p.nickname === null };
}
function validName(value: unknown) {
  const name = str(value, "name", 8).normalize("NFC");
  if (!/^[가-힣A-Za-z0-9]{2,8}$/.test(name)) reject(422,"INVALID_NAME","한글·영문·숫자 2~8자로 입력해 주세요.");
  if (["금칙어","admin","운영자"].includes(name.toLowerCase())) reject(422,"BLOCKED_NAME","사용할 수 없는 이름입니다.");
  return name;
}
export async function register(c: Change) {
  if (c.player.nickname !== null) reject(409,"ALREADY_REGISTERED","이미 등록된 계정입니다.");
  checkRevision(c,false);
  const name = validName(c.body.name);
  const id = c.player.player_id;
  const next = nextPlayer(c.player,{nickname:name,nickname_norm:name.toLowerCase(),employee_no:"C-"+String(c.player.employee_seq).padStart(6,"0"),owned_ids:["G00"],equipped_ids:["G00"]});
  return commit(c,next,{},[
    stmt(c.db,"INSERT INTO player_gear VALUES(?,?,?,?,?)",id,"G00","initial",c.time,c.key),
    stmt(c.db,"INSERT INTO equipped_gear VALUES(?,?,?)",id,"G00",c.time)
  ]);
}
export async function profile(c: Change) {
  await ensureUnlocked(c.db,c.player.player_id);
  checkRevision(c);
  const patch: Partial<Player> = {};
  if (c.body.name !== undefined) {
    const name = validName(c.body.name);
    patch.nickname = name; patch.nickname_norm = name.toLowerCase();
  }
  if (c.body.photo_id !== undefined) {
    const id = str(c.body.photo_id,"photo_id");
    const row = await first<{required_level:number}>(c.db,"SELECT required_level FROM photo_catalog WHERE photo_id=? AND enabled=1",id);
    if (!row || row.required_level > c.player.level) reject(422,"LOCKED_ITEM","해당 사진은 잠겨 있습니다.");
    patch.photo_id = id;
  }
  if (!Object.keys(patch).length) reject(422,"INVALID_REQUEST","변경할 이름 또는 사진이 필요합니다.");
  return commit(c,nextPlayer(c.player,patch),{});
}
export async function badge(db: Database,p: Player) {
  const photos = await all<{photo_id:string,required_level:number,asset_id:string}>(db,"SELECT photo_id,required_level,asset_id FROM photo_catalog WHERE enabled=1 ORDER BY required_level,photo_id");
  return { player:snapshot(p), photos:photos.map(x=>({id:x.photo_id,required_level:x.required_level,asset_id:x.asset_id,unlocked:x.required_level<=p.level})), promotion:promotion(p),download_url:null };
}
export async function locker(db: Database,p: Player) {
  const gear = await gearList(db);
  return {player:snapshot(p),slot_limit:slotLimit(p.level),owned_ids:p.owned_ids,effects:effects(gear,p.equipped_ids),
    items:gear.map(g=>{
      const owned=p.owned_ids.includes(g.gear_id);
      const purchasable=!owned && g.enabled===1 && g.price_krw!==null && (g.unlock_level??1)<=p.level && p.balance_krw>=g.price_krw;
      return {id:g.gear_id,name:g.name,category:g.category,asset_id:g.asset_id,price_krw:g.price_krw,effect:{type:g.effect_type,value:g.effect_value},owned,equipped:p.equipped_ids.includes(g.gear_id),purchasable,
        blocked_reason:owned?"OWNED":!g.enabled||g.price_krw===null?"RULE_PENDING":(g.unlock_level??1)>p.level?"LOCKED_ITEM":p.balance_krw<g.price_krw?"INSUFFICIENT_FUNDS":null};
    })};
}
export function bestWrite(db: Database, player: string, category: string, period: string, periodKey: string, result: string|null, metric: number, sort: number, misses: number, achieved: string) {
  return stmt(db,`INSERT INTO ranking_best(category,period,period_key,player_id,source_result_id,metric_value,sort_metric,misses,achieved_at)
    VALUES(?,?,?,?,?,?,?,?,?)
    ON CONFLICT(category,period,period_key,player_id) DO UPDATE SET source_result_id=excluded.source_result_id,metric_value=excluded.metric_value,sort_metric=excluded.sort_metric,misses=excluded.misses,achieved_at=excluded.achieved_at
    WHERE (excluded.sort_metric,excluded.misses,excluded.achieved_at)<(ranking_best.sort_metric,ranking_best.misses,ranking_best.achieved_at)`,
   category,period,periodKey,player,result,metric,sort,misses,achieved);
}
export async function buyGear(c: Change) {
  checkRevision(c); await ensureUnlocked(c.db,c.player.player_id);
  const id=str(c.body.item_id,"item_id");
  const g=await first<Gear>(c.db,"SELECT * FROM gear_catalog WHERE rule_version=? AND gear_id=?",RULE,id);
  if (!g || !g.enabled || g.price_krw===null || (g.unlock_level??1)>c.player.level) reject(422,"LOCKED_ITEM","구매할 수 없는 장비입니다.");
  if (c.player.owned_ids.includes(id)) reject(409,"ALREADY_OWNED","이미 보유한 장비입니다.");
  if (c.player.balance_krw<g.price_krw) reject(422,"INSUFFICIENT_FUNDS","잔고가 부족합니다.");
  const player=c.player.player_id;
  const next=nextPlayer(c.player,{balance_krw:c.player.balance_krw-g.price_krw,owned_ids:[...c.player.owned_ids,id]});
  const count=await first<{n:number}>(c.db,"SELECT COUNT(DISTINCT gear_id) AS n FROM gear_purchases WHERE player_id=? AND refunded_at IS NULL AND price_krw>0",player);
  const writes=[
    stmt(c.db,"INSERT INTO player_gear VALUES(?,?,?,?,?)",player,id,"purchase",c.time,c.key),
    stmt(c.db,"INSERT INTO gear_purchases VALUES(?,?,?,?,?,?,NULL)",crypto.randomUUID(),player,id,c.key,g.price_krw,c.time),
    wallet(c,next,"gear_purchase",-g.price_krw)
  ];
  if (g.price_krw>0) writes.push(bestWrite(c.db,player,"collection","all","all",null,(count?.n??0)+1,-((count?.n??0)+1),0,c.time));
  return commit(c,next,{operation_id:c.key,item_id:id,spent_krw:g.price_krw},writes);
}
export async function equip(c: Change) {
  checkRevision(c); await ensureUnlocked(c.db,c.player.player_id);
  const raw=c.body.equipped_ids;
  if (!Array.isArray(raw) || raw.length<1 || raw.length>slotLimit(c.player.level)) reject(422,"INVALID_EQUIPMENT","장착 수가 올바르지 않습니다.");
  const ids=raw.map(x=>str(x,"gear_id",8));
  if (new Set(ids).size!==ids.length || ids.some(id=>!c.player.owned_ids.includes(id))) reject(422,"LOCKED_ITEM","보유 장비만 장착할 수 있습니다.");
  const gear=await gearList(c.db);
  const worn=gear.filter(g=>ids.includes(g.gear_id)&&g.enabled);
  if (worn.length!==ids.length || worn.filter(g=>g.category==="glove").length!==1) reject(422,"INVALID_EQUIPMENT","장갑 한 개를 장착해야 합니다.");
  for (const type of ["hat","face","shoe"]) if (worn.filter(g=>g.category===type).length>1) reject(422,"INVALID_EQUIPMENT","같은 부위는 한 개만 장착 가능합니다.");
  const next=nextPlayer(c.player,{equipped_ids:ids});
  const writes=[stmt(c.db,"DELETE FROM equipped_gear WHERE player_id=?",next.player_id),...ids.map(id=>stmt(c.db,"INSERT INTO equipped_gear VALUES(?,?,?)",next.player_id,id,c.time))];
  return commit(c,next,{effects:effects(gear,ids)},writes);
}
const products = (db: Database) => all<Snack>(db,"SELECT * FROM snack_catalog WHERE rule_version=? ORDER BY CAST(substr(product_id,7) AS INTEGER)",RULE);
/** 물을 다 마시고 살 수 있는 간식도, 남은 광고도 없을 때 하루 한 번 30%까지 채운다. */
async function emergencyWater(env:Env,p:Player,day:string,waterUsed:number,cheapest:number):Promise<boolean> {
  if(waterUsed<WATER_STEPS_U.length||p.health_u>=WATER_HP||p.balance_krw>=cheapest) return false;
  if(adsEnabled(env,"rest")&&await adUsage(env.DB,p,"rest",day)<REST_LIMIT) return false;
  return !await first(env.DB,"SELECT 1 AS ok FROM emergency_water WHERE player_id=? AND day_kst=?",p.player_id,day);
}
const cheapestPrice=(list:Snack[])=>Math.min(...list.filter(s=>s.enabled&&s.price_krw>0).map(s=>s.price_krw));
// 물은 카탈로그 회복량 대신 오늘 마신 횟수의 단계 회복량을 쓰고 30%에서 멈춘다.
function gain(p:Player,s:Snack,waterUsed:number,emergency=false):number {
  return s.water?emergency?WATER_HP-p.health_u:Math.max(0,Math.min(WATER_HP-p.health_u,WATER_STEPS_U[waterUsed]??0)):Math.min(MAX_HP-p.health_u,s.recovery_hp_u);
}
function snackReason(p:Player,s:Snack,waterUsed:number,emergency=false):string|null {
  if (!s.enabled) return "RULE_PENDING";
  if (s.water && p.health_u>=WATER_HP) return "ABOVE_WATER_THRESHOLD";
  if (s.water && waterUsed>=WATER_STEPS_U.length && !emergency) return "WATER_LIMIT";
  if (p.health_u>=MAX_HP) return "FULL_HEALTH";
  if (p.balance_krw<s.price_krw) return "INSUFFICIENT_FUNDS";
  return null;
}
async function waterUsage(db:Database,p:Player,day:string) {
  const row=await first<{used_count:number}>(db,"SELECT used_count FROM water_daily_usage WHERE player_id=? AND day_kst=?",p.player_id,day);
  return row?.used_count??0;
}
export async function pantry(env:Env,p:Player) {
  const db=env.DB, day=kstDay();
  const [list,used,waterUsed,active]=await Promise.all([products(db),adUsage(db,p,"rest",day),waterUsage(db,p,day),openShift(db,p.player_id)]);
  const emergency=await emergencyWater(env,p,day,waterUsed,cheapestPrice(list));
  return {player:snapshot(p),products:list.map(s=>{
    const reason=active?"SHIFT_LOCKED":snackReason(p,s,waterUsed,emergency);
    return {id:s.product_id,name:s.name,asset_id:s.asset_id,group:s.category,price_krw:s.price_krw,gain_hp_u:gain(p,s,waterUsed,emergency),alcohol:Boolean(s.alcohol),available:reason===null,blocked_reason:reason};
  }),filters:["all","basic","alcohol_and_side","comic"],water:{steps_hp_u:WATER_STEPS_U,cap_hp_u:WATER_HP,remaining:Math.max(0,WATER_STEPS_U.length-waterUsed),emergency_available:emergency,reset_at:resetAt(day)},rest:{options_hp_u:REST_OPTIONS_U,remaining:Math.max(0,REST_LIMIT-used),reset_at:resetAt(day),available:adsEnabled(env,"rest")&&!active&&p.health_u<MAX_HP&&used<REST_LIMIT},pending_operations:[]};
}
export async function buySnack(env:Env,c:Change) {
  checkRevision(c);await ensureUnlocked(c.db,c.player.player_id);
  const id=str(c.body.product_id,"product_id");
  const list=await products(c.db),s=list.find(x=>x.product_id===id);
  if (!s) reject(422,"LOCKED_ITEM","판매하지 않는 간식입니다.");
  const day=kstDay(new Date(c.time)),waterUsed=s.water?await waterUsage(c.db,c.player,day):0;
  const emergency=s.water?await emergencyWater(env,c.player,day,waterUsed,cheapestPrice(list)):false;
  const reason=snackReason(c.player,s,waterUsed,emergency);
  if (reason) reject(422,reason,"현재 구매 또는 회복할 수 없습니다.");
  const next=nextPlayer(c.player,{health_u:c.player.health_u+gain(c.player,s,waterUsed,emergency),balance_krw:c.player.balance_krw-s.price_krw,alcohol_pending: s.alcohol?1:c.player.alcohol_pending});
  const writes=[wallet(c,next,"snack",-s.price_krw),health(c,next,"snack")];
  if(emergency) writes.push(stmt(c.db,"INSERT INTO emergency_water VALUES(?,?,?)",c.player.player_id,day,c.time));
  else if(s.water) writes.push(stmt(c.db,"INSERT INTO water_daily_usage VALUES(?,?,1) ON CONFLICT(player_id,day_kst) DO UPDATE SET used_count=used_count+1",c.player.player_id,day));
  return commit(c,next,{operation_id:c.key,product_id:id,before_hp_u:c.player.health_u,after_hp_u:next.health_u,spent_krw:s.price_krw,alcohol:Boolean(s.alcohol),emergency,water_remaining:s.water?Math.max(0,WATER_STEPS_U.length-waterUsed-1):null},writes);
}
interface RankRow {
 player_id:string; nickname:string; level:number; metric_value:number; sort_metric:number; misses:number; achieved_at:string;
}
export async function rankings(db:Database,p:Player,url:URL) {
  const category=url.searchParams.get("category")??"delivery";
  const period=url.searchParams.get("period")??"weekly";
  const units:Record<string,string>={delivery:"count",speed:"ms",stamina:"hp_u",collection:"count",wage:"krw"};
  if(!Object.hasOwn(units,category)||!["all","weekly"].includes(period)||(category==="collection"&&period!=="all")) reject(422,"INVALID_REQUEST","랭킹 분야 및 기간을 확인해 주세요.");
  const start=kstWeek(),periodKey=period==="weekly"?start:"all";
  const offset=Number(url.searchParams.get("cursor")??"0");
  integer(offset,"cursor",0,1000);
  const query="SELECT b.player_id,p.nickname,p.level,b.metric_value,b.sort_metric,b.misses,b.achieved_at FROM ranking_best b JOIN players p ON p.player_id=b.player_id WHERE b.category=? AND b.period=? AND b.period_key=?";
  const args:SQLValue[]=[category,period,periodKey];
  const order=" ORDER BY b.sort_metric,b.misses,b.achieved_at,b.player_id";
  const [top,rows,mine]=await Promise.all([
    all<RankRow>(db,query+order+" LIMIT 3",...args),
    all<RankRow>(db,query+order+" LIMIT 21 OFFSET ?",...args,3+offset),
    first<RankRow>(db,query+" AND b.player_id=?",...args,p.player_id)
  ]);
  const shape=(r:RankRow,rank:number)=>({player_id:r.player_id,name:r.nickname,level:r.level,rank,metric_value:r.metric_value,unit:units[category],misses:r.misses,achieved_at:r.achieved_at,is_me:r.player_id===p.player_id});
  let my=null;
  if(mine){
    const count=await first<{n:number}>(db,"SELECT COUNT(*) AS n FROM ranking_best WHERE category=? AND period=? AND period_key=? AND (sort_metric,misses,achieved_at,player_id)<(?,?,?,?)",...args,mine.sort_metric,mine.misses,mine.achieved_at,mine.player_id);
    my=shape(mine,(count?.n??0)+1);
  }
  const startTime=new Date(Date.parse(start+"T00:00:00Z")-9*3600000);
  return {category,period,as_of:now(),period_start:period==="weekly"?startTime.toISOString():null,period_end:period==="weekly"?new Date(startTime.getTime()+7*86400000).toISOString():null,top3:top.map((r,i)=>shape(r,i+1)),rows:rows.slice(0,20).map((r,i)=>shape(r,offset+i+4)),my_rank:my,next_cursor:rows.length>20&&offset<1000?String(offset+20):null,update_status:"ready"};
}
