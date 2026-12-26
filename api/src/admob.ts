import { reject } from "./db";

/** AdMob 보상형 광고 서버 검증(SSV). https://developers.google.com/admob/android/ssv */
export const ADMOB_KEYS_URL="https://www.gstatic.com/admob/reward/verifier-keys.json";
// Google은 공개키를 24시간 넘게 보관하지 말라고 안내한다.
const CACHE_MS=6*3600000, REFETCH_MS=60000;
let cache:{url:string;at:number;keys:Map<string,string>}|null=null;

const bytes=(base64:string)=>Uint8Array.from(atob(base64.replace(/-/g,"+").replace(/_/g,"/")),c=>c.charCodeAt(0));
/** WebCrypto가 받는 r||s 64바이트로 바꾼다. 형식이 다르면 null. */
export function derToRaw(der:Uint8Array):Uint8Array<ArrayBuffer>|null {
  if(der.length<8||der[0]!==0x30||der[1]!==der.length-2) return null;
  const raw=new Uint8Array(64);
  let at=2;
  for(const end of [32,64]){
    const length=der[at+1];
    if(der[at]!==2||!length||at+2+length>der.length) return null;
    let value=der.subarray(at+2,at+2+length);
    while(value.length>1&&value[0]===0) value=value.subarray(1);
    if(value.length>32) return null;
    raw.set(value,end-value.length);
    at+=2+length;
  }
  return at===der.length?raw:null;
}
async function publicKey(url:string,id:string):Promise<string|null> {
  const age=cache?.url===url?Date.now()-cache.at:Infinity;
  // 모르는 key_id는 키 교체일 수 있어 다시 받되, 가짜 요청이 반복 조회를 일으키지 않게 간격을 둔다.
  if(age>CACHE_MS||(!cache!.keys.has(id)&&age>REFETCH_MS)){
    const response=await fetch(url);
    if(!response.ok) reject(503,"TEMPORARY_UNAVAILABLE","광고 검증 키를 확인할 수 없습니다.",true);
    const {keys}=await response.json() as {keys:{keyId:number;base64:string}[]};
    cache={url,at:Date.now(),keys:new Map(keys.map(k=>[String(k.keyId),k.base64]))};
  }
  return cache!.keys.get(id)??null;
}
/** 서명이 맞으면 서명된 매개변수를, 아니면 null을 돌려준다. */
export async function verifyCallback(search:string,keysUrl=ADMOB_KEYS_URL):Promise<URLSearchParams|null> {
  // signature와 key_id는 항상 마지막 두 매개변수이고 그 앞부분 전체가 서명 대상이다.
  const match=search.length<=4096?search.match(/^\?(.+)&signature=([A-Za-z0-9_-]+=*)&key_id=(\d{1,20})$/):null;
  if(!match) return null;
  const [,content,signature,id]=match;
  try{
    const raw=derToRaw(bytes(signature)),signed=new TextEncoder().encode(decodeURIComponent(content));
    if(!raw) return null;
    const spki=await publicKey(keysUrl,id);
    if(!spki) return null;
    const key=await crypto.subtle.importKey("spki",bytes(spki),{name:"ECDSA",namedCurve:"P-256"},false,["verify"]);
    return await crypto.subtle.verify({name:"ECDSA",hash:"SHA-256"},key,raw,signed)?new URLSearchParams(content):null;
  }catch(error){
    if(error instanceof URIError||(error instanceof DOMException&&error.name==="InvalidCharacterError")) return null;
    throw error;
  }
}
