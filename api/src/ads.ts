import {
  all, first, stmt, now, reject, str, integer, Change, Database, Env, Player, MAX_HP,
  checkRevision, nextPlayer, commit, health, wallet, kstDay, resetAt
} from "./db";
import { ensureUnlocked } from "./account";
import { ADMOB_KEYS_URL, verifyCallback } from "./admob";

export type AdKind = "rest" | "shift_bonus";
export const REST_LIMIT = 5;
export const REST_OPTIONS_U = [100_000, 300_000];
/** 근무 결과 보너스 시험값. 급여와 별도이며 정산왕 기록에 넣지 않는다. */
export const BONUS = { reward_krw: 10_000, daily_limit: 3 };
const CLAIM_TTL_MS = 24 * 3600000;

const units=(env:Env,kind:AdKind)=>((kind==="rest"?env.ADMOB_REST_UNITS:env.ADMOB_BONUS_UNITS)??"").split(",").map(s=>s.trim()).filter(Boolean);
export const adsEnabled=(env:Env,kind:AdKind)=>env.TEST_ADS==="true"||units(env,kind).length>0;

/** 그날 요청한 광고 중 지급했거나 시청이 확인된 횟수. */
export async function adUsage(db:Database,p:Player,kind:AdKind,day=kstDay()) {
  const row=await first<{n:number}>(db,"SELECT count(*) AS n FROM ad_claims WHERE player_id=? AND kind=? AND day_kst=? AND status='verified'",p.player_id,kind,day);
  return row?.n??0;
}
/** 시청은 확인됐지만 아직 받지 않은 보상. */
export const unclaimedRewards=(db:Database,p:Player)=>
  all<{claim_id:string;kind:AdKind;hp_u:number;krw:number}>(db,"SELECT claim_id,kind,selected_gain_u AS hp_u,reward_krw AS krw FROM ad_claims WHERE player_id=? AND status='verified' AND claimed_at IS NULL ORDER BY created_at LIMIT 10",p.player_id);
export async function bonusOffer(env:Env,db:Database,p:Player,shiftId:string) {
  const day=kstDay();
  const [used,state]=await Promise.all([adUsage(db,p,"shift_bonus",day),
    first<{latest:string|null,taken:number}>(db,"SELECT (SELECT shift_id FROM shift_results WHERE player_id=? ORDER BY ended_at DESC LIMIT 1) AS latest,(SELECT count(*) FROM ad_claims WHERE shift_id=? AND status='verified') AS taken",p.player_id,shiftId)]);
  const reason=!adsEnabled(env,"shift_bonus")?"AD_NOT_CONFIGURED":state?.taken?"AD_ALREADY_USED":state?.latest!==shiftId?"SHIFT_STATE":used>=BONUS.daily_limit?"AD_LIMIT":null;
  return {available:reason===null,blocked_reason:reason,reward_krw:BONUS.reward_krw,remaining:Math.max(0,BONUS.daily_limit-used),reset_at:resetAt(day)};
}
async function openClaim(env:Env,c:Change,kind:AdKind,hp:number,krw:number,shiftId:string|null) {
  const id=crypto.randomUUID();
  return commit(c,nextPlayer(c.player),{claim_id:id,kind,status:"pending",verification_mode:env.TEST_ADS==="true"&&!units(env,kind).length?"test":"admob",custom_data:id,reward:{hp_u:hp,krw}},[
    stmt(c.db,"INSERT INTO ad_claims(claim_id,player_id,selected_gain_u,status,created_at,day_kst,kind,shift_id,reward_krw) VALUES(?,?,?,'pending',?,?,?,?,?)",id,c.player.player_id,hp,c.time,kstDay(new Date(c.time)),kind,shiftId,krw)]);
}
export async function restRequest(env:Env,c:Change) {
  if(!adsEnabled(env,"rest")) reject(422,"AD_NOT_CONFIGURED","실제 광고 검증 제공자가 설정되지 않았습니다.");
  checkRevision(c);await ensureUnlocked(c.db,c.player.player_id);
  const selected=integer(c.body.selected_reward_hp_u,"selected_reward_hp_u");
  if(!REST_OPTIONS_U.includes(selected)) reject(422,"INVALID_REQUEST","광고 회복량을 선택해 주세요.");
  if(c.player.health_u>=MAX_HP) reject(422,"FULL_HEALTH","체력이 최대입니다.");
  if(await adUsage(c.db,c.player,"rest")>=REST_LIMIT) reject(422,"AD_LIMIT","오늘의 광고 보상을 모두 받았습니다.");
  return openClaim(env,c,"rest",selected,0,null);
}
export async function bonusRequest(env:Env,c:Change,shiftId:string) {
  if(!adsEnabled(env,"shift_bonus")) reject(422,"AD_NOT_CONFIGURED","실제 광고 검증 제공자가 설정되지 않았습니다.");
  checkRevision(c);await ensureUnlocked(c.db,c.player.player_id);
  const own=await first(c.db,"SELECT 1 AS ok FROM shift_results WHERE shift_id=? AND player_id=?",shiftId,c.player.player_id);
  if(!own) reject(404,"SHIFT_NOT_FOUND","정산이 끝난 근무를 확인할 수 없습니다.");
  const {blocked_reason:reason}=await bonusOffer(env,c.db,c.player,shiftId);
  if(reason) reject(reason==="SHIFT_STATE"?409:422,reason,"이 근무의 보너스 광고를 이용할 수 없습니다.");
  return openClaim(env,c,"shift_bonus",0,BONUS.reward_krw,shiftId);
}
interface ClaimRow { kind:AdKind; selected_gain_u:number; reward_krw:number; shift_id:string|null; day_kst:string; status:string; claimed_at:string|null }
/** 시청이 확인된 광고의 보상을 한 번만 지급한다. 자정을 넘겨도 요청한 날의 횟수로 처리한다. */
export async function claimReward(env:Env,c:Change) {
  await ensureUnlocked(c.db,c.player.player_id);
  const id=str(c.body.claim_id,"claim_id");
  const claim=await first<ClaimRow>(c.db,"SELECT kind,selected_gain_u,reward_krw,shift_id,day_kst,status,claimed_at FROM ad_claims WHERE claim_id=? AND player_id=?",id,c.player.player_id);
  if(!claim||claim.claimed_at||claim.status==="failed") reject(422,"AD_NOT_VERIFIED","처리 가능한 광고 요청이 없습니다.");
  const test=env.TEST_ADS==="true"&&c.body.provider_verification==="local-test-only";
  if(claim.status!=="verified"&&!test) reject(409,"AD_PENDING","광고 시청을 확인하고 있습니다. 잠시 후 다시 시도해 주세요.",true);
  const rest=claim.kind==="rest",limit=rest?REST_LIMIT:BONUS.daily_limit;
  const paid=await first<{day:number,shift:number}>(c.db,"SELECT (SELECT count(*) FROM ad_claims WHERE player_id=? AND kind=? AND day_kst=? AND claimed_at IS NOT NULL) AS day,(SELECT count(*) FROM ad_claims WHERE shift_id=? AND claimed_at IS NOT NULL) AS shift",c.player.player_id,claim.kind,claim.day_kst,claim.shift_id);
  const used=paid?.day??0;
  if(used>=limit) reject(422,"AD_LIMIT","오늘의 광고 보상을 모두 받았습니다.");
  if(paid?.shift) reject(422,"AD_ALREADY_USED","이 근무의 보너스를 이미 받았습니다.");
  // 확인된 보상은 남겨 두므로 체력을 쓴 뒤 다시 받을 수 있다.
  if(rest&&c.player.health_u>=MAX_HP) reject(422,"FULL_HEALTH","체력이 최대입니다.");
  const next=nextPlayer(c.player,{health_u:Math.min(MAX_HP,c.player.health_u+claim.selected_gain_u),balance_krw:c.player.balance_krw+claim.reward_krw});
  const writes=[
    stmt(c.db,"UPDATE ad_claims SET status='verified',provider_event_id=coalesce(provider_event_id,?),verified_at=coalesce(verified_at,?),claimed_at=? WHERE claim_id=?","test:"+id,c.time,c.time,id),
    rest?health(c,next,"rest"):wallet(c,next,"ad_bonus",claim.reward_krw)
  ];
  if(rest) writes.push(stmt(c.db,"INSERT INTO ad_daily_usage VALUES(?,?,1) ON CONFLICT(player_id,day_kst) DO UPDATE SET used_count=used_count+1",c.player.player_id,claim.day_kst));
  return commit(c,next,{claim_id:id,kind:claim.kind,status:"verified",before_hp_u:c.player.health_u,after_hp_u:next.health_u,reward_krw:claim.reward_krw,remaining:limit-1-used},writes);
}
/** Google이 직접 부르는 시청 완료 신호. 보상은 지급하지 않고 확인 상태만 남긴다. */
export async function admobCallback(env:Env,url:URL) {
  const local=["localhost","127.0.0.1","[::1]"].includes(url.hostname);
  const params=await verifyCallback(url.search,local&&env.ADMOB_KEYS_URL||ADMOB_KEYS_URL);
  if(!params) reject(403,"AD_NOT_VERIFIED","광고 서명을 확인할 수 없습니다.");
  const unit=params.get("ad_unit")??"",claim=params.get("custom_data"),event=params.get("transaction_id");
  const kind=(["rest","shift_bonus"] as const).find(k=>units(env,k).includes(unit));
  // 콘솔의 URL 확인 요청처럼 대상이 없는 정상 서명은 재전송되지 않도록 200으로 끝낸다.
  if(kind&&claim&&event) await stmt(env.DB,"UPDATE ad_claims SET status='verified',provider_event_id=?,verified_at=? WHERE claim_id=? AND kind=? AND status='pending' AND created_at>?",event,now(),claim,kind,new Date(Date.now()-CLAIM_TTL_MS).toISOString()).run();
  return {received:true};
}
