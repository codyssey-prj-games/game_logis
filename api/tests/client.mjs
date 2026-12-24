import {readFileSync} from "node:fs";
import assert from "node:assert/strict";
import {randomBytes,randomUUID} from "node:crypto";

export const base=process.env.LOGIS_TEST_BASE ?? "http://127.0.0.1:8787";
export const remote=base==="https://logis-api-trial.smong2.workers.dev";
if(!remote&&!/^http:\/\/(localhost|127\.0\.0\.1|\[::1\])(:[0-9]+)?$/.test(base)) throw Error("Use a local or designated trial Worker");
export const invite=remote?JSON.parse(readFileSync(new URL("../.env.trial.json",import.meta.url),"utf8")).TRIAL_INVITE:undefined;
if(remote&&(!invite||typeof invite!=="string")) throw Error("Missing trial invite");
export const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
export async function call(path,{token,body,key=randomUUID(),method=body===undefined?"GET":"POST"}={}){
  const headers={};
  if(token)headers.Authorization="Bearer "+token;
  if(method==="POST"){
    headers["Content-Type"]="application/json";
    headers["Idempotency-Key"]=key;
  }
  const res=await fetch(base+path,{method,headers,redirect:"error",body:body===undefined?undefined:JSON.stringify(body)});
  if(!res.headers.get("content-type")?.includes("application/json")) throw Error(method+" "+path+" HTTP "+res.status+" (non-JSON)");
  return {status:res.status,body:await res.json(),key,path};
}
export const ok=r=>{assert.equal(r.status,200,r.path+" HTTP "+r.status+" "+(r.body.error?.code??""));return r.body.data;};
export const fail=(r,status,code)=>{assert.equal(r.status,status,r.path+" HTTP "+r.status+" "+(r.body.error?.code??""));assert.equal(r.body.error.code,code);};
export const name=()=> "qa"+randomBytes(3).toString("hex").slice(0,5);
