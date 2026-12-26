// 시험이 만든 계정과 연결된 기록만 삭제한다. 대상은 tests/client.mjs가 남긴 .test-accounts의 계정 ID뿐이다.
// 기본은 조회만 하며 --yes를 붙여야 삭제한다. 로컬 확인: --local [--persist-to 경로]
import {execFileSync} from "node:child_process";
import {existsSync,readFileSync,rmSync} from "node:fs";
import {fileURLToPath} from "node:url";

const args=process.argv.slice(2),option=name=>args.includes(name)?args[args.indexOf(name)+1]:undefined;
const root=fileURLToPath(new URL("..",import.meta.url));
const list=option("--file")??root+".test-accounts";
const target=args.includes("--local")?["--local",...(option("--persist-to")?["--persist-to",option("--persist-to")]:[])]:["--remote"];
if(!existsSync(list)){console.log("정리할 시험 계정이 없습니다.");process.exit(0);}
const ids=[...new Set(readFileSync(list,"utf8").split("\n").filter(Boolean))];
if(!ids.length||ids.some(id=>!/^p_[0-9a-zA-Z-]+$/.test(id))) throw Error("계정 ID 목록이 비었거나 형식이 다릅니다: "+list);
function query(sql){
  const out=execFileSync("npx",["wrangler","d1","execute","logis-db",...target,"--json","--command",sql],{cwd:root,encoding:"utf8",stdio:["ignore","pipe","inherit"]});
  return JSON.parse(out).map(x=>x.results);
}
const accounts=`(${ids.map(id=>`'${id}'`).join(",")})`;
const [found]=query(`SELECT player_id,nickname FROM players WHERE player_id IN ${accounts}`);
const strange=found.filter(p=>p.nickname!==null&&!/^qa[0-9a-f]{5}$/.test(p.nickname));
if(strange.length) throw Error("시험용 이름이 아닌 계정이 있어 중단합니다: "+strange.map(p=>p.player_id).join(", "));
console.log(`대상 ${found.length}개 (목록 ${ids.length}개):`,found.map(p=>p.nickname??"미등록").join(", ")||"없음");
if(!args.includes("--yes")){console.log("조회만 했습니다. 삭제하려면 --yes를 붙이세요.");process.exit(0);}

const shifts=`(SELECT shift_id FROM shifts WHERE player_id IN ${accounts})`;
// 외래키 순서대로 자식부터 지운다. 중간에 멈춰도 같은 목록으로 다시 실행할 수 있다.
query([
  `DELETE FROM ranking_jobs WHERE result_id IN (SELECT result_id FROM shift_results WHERE player_id IN ${accounts})`,
  ...["ad_claims","ranking_best","growth_progress","shift_results"].map(t=>`DELETE FROM ${t} WHERE player_id IN ${accounts}`),
  ...["shift_credits","shift_events"].map(t=>`DELETE FROM ${t} WHERE shift_id IN ${shifts}`),
  ...["shifts","water_daily_usage","emergency_water","ad_daily_usage","gear_purchases","health_ledger","wallet_ledger","equipped_gear","player_gear","operations","sessions","identities","players"].map(t=>`DELETE FROM ${t} WHERE player_id IN ${accounts}`)
].join(";"));
const [[{left}],[{broken}]]=query(`SELECT count(*) AS left FROM players WHERE player_id IN ${accounts};SELECT count(*) AS broken FROM pragma_foreign_key_check`);
if(left||broken) throw Error(`확인 필요: 남은 계정 ${left}개, 외래키 오류 ${broken}건`);
rmSync(list);
console.log(`${found.length}개 삭제 완료, 외래키 오류 0건.`);
