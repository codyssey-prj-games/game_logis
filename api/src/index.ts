import { ApiError, Env, Player, RULE, authenticate, beginChange, first, now, operation, previous, reject, requireRegistered, snapshot, str } from "./db";
import { badge, buyGear, buySnack, deleteAccount, equip, growth, guestSession, locker, openShift, pantry, profile, rankings, register } from "./account";
import { admobCallback, adsEnabled, bonusRequest, claimReward, restRequest } from "./ads";
import { abandon, briefing, cancel, checkpoint, finish, getResult, getShift, lobby, prepare, start } from "./shift";
import { googleEnabled, linkGoogle } from "./google";
import { rulesFor } from "./rules";

const MAX_BODY_BYTES=65536;
async function readBody(request:Request):Promise<Record<string,unknown>> {
  if(!request.headers.get("content-type")?.startsWith("application/json")) reject(415,"INVALID_CONTENT_TYPE","application/json 요청이 필요합니다.");
  const length=Number(request.headers.get("content-length")??0);
  if(length>MAX_BODY_BYTES) reject(413,"BODY_TOO_LARGE","요청 본문이 너무 큽니다.");
  const reader=request.body?.getReader();
  if(!reader) reject(400,"INVALID_JSON","JSON 본문이 필요합니다.");
  const decoder=new TextDecoder();
  let body="",total=0;
  while(true){
    const result=await reader.read();
    if(result.done) break;
    total+=result.value.byteLength;
    if(total>MAX_BODY_BYTES){await reader.cancel();reject(413,"BODY_TOO_LARGE","요청 본문이 너무 큽니다.");}
    body+=decoder.decode(result.value,{stream:true});
  }
  body+=decoder.decode();
  try{
    const value:unknown=JSON.parse(body);
    if(!value||typeof value!=="object"||Array.isArray(value)) reject(400,"INVALID_JSON","JSON 객체가 필요합니다.");
    return value as Record<string,unknown>;
  }catch(error){if(error instanceof ApiError) throw error;reject(400,"INVALID_JSON","JSON 형식을 확인해 주세요.");}
}
function cors(request:Request,env:Env):Headers {
  const headers=new Headers({"Content-Type":"application/json; charset=utf-8","Cache-Control":"no-store","Vary":"Origin"});
  const origin=request.headers.get("Origin");
  if(origin&&env.ALLOWED_ORIGINS?.split(",").map(s=>s.trim()).includes(origin)){
    headers.set("Access-Control-Allow-Origin",origin);
    headers.set("Access-Control-Allow-Methods","GET, POST, OPTIONS");
    headers.set("Access-Control-Allow-Headers","Content-Type, Authorization, Idempotency-Key");
    headers.set("Access-Control-Max-Age","600");
  }
  return headers;
}
const response=(headers:Headers,data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers});
async function bootstrap(env:Env,request:Request,url:URL){
  const p=await authenticate(env.DB,request,true);
  const build=Number(url.searchParams.get("build")??0);
  const config=await first<{catalog:string|null,min_build:string|null}>(env.DB,"SELECT (SELECT value_json FROM app_config WHERE key='catalog_version') AS catalog,(SELECT value_json FROM app_config WHERE key='min_build') AS min_build");
  const min=Number(JSON.parse(config?.min_build??"0"));
  return {app:{min_build:min,update_required:Number.isFinite(build)&&build<min,store_url:null},session:{authenticated:p!==null},player:p?snapshot(p):null,
    rule_version:RULE,catalog_version:JSON.parse(config?.catalog??'""'),active_shift:p?await openShift(env.DB,p.player_id):null,pending_operations:[],features:{trial_mode:env.TRIAL_MODE==="true",guest_login:env.TRIAL_MODE==="true",google_login:googleEnabled(env),test_ads:env.TEST_ADS==="true",ads:{rest:adsEnabled(env,"rest"),shift_bonus:adsEnabled(env,"shift_bonus")},integrated_work:rulesFor(RULE).integrated!==null},links:{download_url:null}};
}
async function dispatch(request:Request,env:Env):Promise<unknown> {
  const url=new URL(request.url), path=url.pathname.replace(/\/$/,"");
  if (!["localhost","127.0.0.1","[::1]"].includes(url.hostname) && env.TEST_ADS==="true") env={...env,TEST_ADS:"false"};
  if(request.method==="GET"&&path==="/health"){
    const row=await first<{ok:number}>(env.DB,"SELECT 1 AS ok");
    return {ok:row?.ok===1,service:"logis-api",rule_version:RULE,trial_mode:env.TRIAL_MODE==="true"};
  }
  if(!path.startsWith("/v1/")) reject(404,"NOT_FOUND","API 경로를 확인해 주세요.");
  if(request.method==="GET"&&path==="/v1/bootstrap") return bootstrap(env,request,url);
  if(request.method==="GET"&&path==="/v1/ads/admob/callback") return admobCallback(env,url);
  if(request.method==="POST"&&path==="/v1/auth/session") return guestSession(env,request,await readBody(request));
  if(!["GET","POST"].includes(request.method)) reject(405,"METHOD_NOT_ALLOWED","허용되지 않은 요청 방식입니다.");
  const p=await authenticate(env.DB,request) as Player;
  if(path!=="/v1/players/register"&&path!=="/v1/players/delete"&&!path.startsWith("/v1/operations/")) requireRegistered(p);
  const shiftMatch=path.match(/^\/v1\/shifts\/([0-9a-f-]{36})(?:\/(start|cancel|checkpoints|finish|abandon|result|bonus))?$/);
  if(request.method==="GET"){
    switch(path){
      case "/v1/lobby": return lobby(env.DB,p);
      case "/v1/badge": return badge(env.DB,p);
      case "/v1/locker": return locker(env.DB,p);
      case "/v1/briefing": return briefing(env,p);
      case "/v1/pantry": return pantry(env,p);
      case "/v1/rankings": return rankings(env.DB,p,url);
      case "/v1/growth": return growth(env.DB,p);
    }
    if(shiftMatch&&shiftMatch[2]==="result") return getResult(env,p,shiftMatch[1]);
    if(shiftMatch&&!shiftMatch[2]) return getShift(env.DB,p,shiftMatch[1]);
    if(path.startsWith("/v1/operations/")){
      const key=str(path.slice("/v1/operations/".length),"key",36).toLowerCase();
      const row=await operation(env.DB,p.player_id,key);
      if(!row) reject(404,"OPERATION_NOT_FOUND","아직 확인된 거래가 없습니다.",true);
      return {operation_id:key,status:row.status,response:JSON.parse(row.result_json)};
    }
    reject(404,"NOT_FOUND","API 경로를 확인해 주세요.");
  }
  if(env.TRIAL_MODE!=="true") reject(422,"RULE_PENDING","승인된 운영 규칙을 설정해 주세요.");
  const body=await readBody(request),change=await beginChange(env.DB,p,request,path,body,env.LOGIS_D1_METRICS==="true");
  const saved=await previous(change);
  if(saved) return saved;
  switch(path){
    case "/v1/players/register": return register(change);
    case "/v1/players/profile": return profile(change);
    case "/v1/players/delete": return deleteAccount(change);
    case "/v1/auth/link": return linkGoogle(env,request,change);
    case "/v1/gear/purchases": return buyGear(change);
    case "/v1/gear/equipment": return equip(change);
    case "/v1/pantry/purchases": return buySnack(env,change);
    case "/v1/rest/requests": return restRequest(env,change);
    case "/v1/rest/claim":
    case "/v1/ads/claim": return claimReward(env,change);
    case "/v1/shifts/prepare": return prepare(env,change);
  }
  if(shiftMatch){
    const [,id,action]=shiftMatch;
    switch(action){
      case "start": return start(change,id);
      case "cancel": return cancel(change,id);
      case "checkpoints": return checkpoint(change,id);
      case "finish": return finish(env,change,id);
      case "bonus": return bonusRequest(env,change,id);
      case "abandon": return abandon(change,id);
    }
  }
  reject(404,"NOT_FOUND","API 경로를 확인해 주세요.");
}
export default {
  async fetch(request:Request,env:Env):Promise<Response>{
    const headers=cors(request,env);
    try{
      if(request.headers.get("Origin")&&!headers.has("Access-Control-Allow-Origin")) reject(403,"ORIGIN_NOT_ALLOWED","허용된 클라이언트 주소가 아닙니다.");
      if(request.method==="OPTIONS") return new Response(null,{status:204,headers});
      const data=await dispatch(request,env);
      return response(headers,{data,server_time:now()});
    }catch(error){
      const message=String(error);
      const err=error instanceof ApiError?error:
        new ApiError(503,/exceed|quota|limit/i.test(message)?"CAPACITY_LIMIT":"TEMPORARY_UNAVAILABLE","서비스 상태를 확인하고 같은 요청 키로 다시 시도해 주세요.",true);
      // Never log authorization headers, guest credentials, or submitted gameplay.
      if(!(error instanceof ApiError)) console.error("logis API failure:",err.code);
      return response(headers,{error:{code:err.code,message:err.message,retryable:err.retryable},server_time:now()},err.status);
    }
  }
};
