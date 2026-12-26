import { Change, Env, commit, first, hash, nextPlayer, reject, stmt, str } from "./db";

/** 앱이 Google 로그인으로 받은 ID 토큰 확인. https://developers.google.com/identity/sign-in/android/backend-auth */
const GOOGLE_KEYS_URL="https://www.googleapis.com/oauth2/v3/certs";
const CACHE_MS=3600000, REFETCH_MS=60000;
interface Jwk extends JsonWebKey { kid:string }
let cache:{url:string;at:number;keys:Map<string,Jwk>}|null=null;

const decode=(part:string)=>Uint8Array.from(atob(part.replace(/-/g,"+").replace(/_/g,"/")),c=>c.charCodeAt(0));
const json=(part:string):Record<string,unknown>=>JSON.parse(new TextDecoder().decode(decode(part)));
async function publicKey(url:string,id:string):Promise<Jwk|null> {
  const age=cache?.url===url?Date.now()-cache.at:Infinity;
  if(age>CACHE_MS||(!cache!.keys.has(id)&&age>REFETCH_MS)){
    const response=await fetch(url);
    if(!response.ok) reject(503,"TEMPORARY_UNAVAILABLE","로그인 검증 키를 확인할 수 없습니다.",true);
    const {keys}=await response.json() as {keys:Jwk[]};
    cache={url,at:Date.now(),keys:new Map(keys.map(k=>[k.kid,k]))};
  }
  return cache!.keys.get(id)??null;
}
export const googleEnabled=(env:Env)=>Boolean(env.GOOGLE_CLIENT_ID);
const invalid=():never=>reject(401,"INVALID_CREDENTIAL","Google 로그인을 다시 진행해 주세요.");
/** 확인된 Google 계정의 저장용 해시. 이메일과 이름은 읽거나 저장하지 않는다. */
export async function googleSubject(env:Env,request:Request,raw:unknown):Promise<string> {
  if(!env.GOOGLE_CLIENT_ID) reject(422,"AUTH_PROVIDER_UNAVAILABLE","Google 로그인이 아직 설정되지 않았습니다.");
  const token=str(raw,"id_token",4096),match=token.match(/^([\w-]+)\.([\w-]+)\.([\w-]+)$/);
  if(!match) return invalid();
  const local=["localhost","127.0.0.1","[::1]"].includes(new URL(request.url).hostname);
  let claims:Record<string,unknown>;
  try{
    const head=json(match[1]);claims=json(match[2]);
    if(head.alg!=="RS256"||typeof head.kid!=="string") return invalid();
    const jwk=await publicKey(local&&env.GOOGLE_KEYS_URL||GOOGLE_KEYS_URL,head.kid);
    if(!jwk) return invalid();
    const key=await crypto.subtle.importKey("jwk",{kty:jwk.kty,n:jwk.n,e:jwk.e},{name:"RSASSA-PKCS1-v1_5",hash:"SHA-256"},false,["verify"]);
    if(!await crypto.subtle.verify("RSASSA-PKCS1-v1_5",key,decode(match[3]),new TextEncoder().encode(match[1]+"."+match[2]))) return invalid();
  }catch(error){
    if(error instanceof SyntaxError||error instanceof DOMException) return invalid();
    throw error;
  }
  const issuer=claims.iss==="https://accounts.google.com"||claims.iss==="accounts.google.com";
  if(!issuer||claims.aud!==env.GOOGLE_CLIENT_ID||typeof claims.exp!=="number"||claims.exp*1000<=Date.now()||typeof claims.sub!=="string"||!claims.sub) return invalid();
  return hash("logis-google:"+claims.sub);
}
/** 지금 게스트 계정에 Google 계정을 연결한다. 한 계정에 하나씩만 연결한다. */
export async function linkGoogle(env:Env,request:Request,c:Change) {
  const subject=await googleSubject(env,request,c.body.id_token),id=c.player.player_id;
  const taken=await first<{player_id:string}>(c.db,"SELECT player_id FROM identities WHERE provider='google' AND subject_hash=?",subject);
  if(taken&&taken.player_id!==id) reject(409,"ACCOUNT_ALREADY_LINKED","다른 게임 계정에 연결된 Google 계정입니다.");
  if(taken) return commit(c,c.player,{linked:["google"]});
  if(await first(c.db,"SELECT 1 AS ok FROM identities WHERE provider='google' AND player_id=?",id)) reject(409,"ACCOUNT_ALREADY_LINKED","이미 다른 Google 계정이 연결되어 있습니다.");
  return commit(c,nextPlayer(c.player),{linked:["google"]},[stmt(c.db,"INSERT INTO identities(provider,subject_hash,player_id) VALUES('google',?,?)",subject,id)]);
}
