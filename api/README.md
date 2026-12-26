# 물류왕 API · Cloudflare 무료 운영 시험 서버

**Cloudflare Free 배포 완료** · API 30개 경로(조회 12, 변경 18) · 원격 게임 테이블 24개 · Godot HTTP 연동 대기

**시험 API** `https://logis-api-trial.smong2.workers.dev/v1` · [서버 상태](https://logis-api-trial.smong2.workers.dev/health) · [초기 데이터](https://logis-api-trial.smong2.workers.dev/v1/bootstrap?platform=android&build=1)

[엔진·API 역할 설명서](docs/ENGINE_API_ROLES.md) · [페이지별 API 요약](docs/README.md) · [요청/응답 전체 계약](docs/API_CONTRACT.md) · [DB 설계](docs/DATA_MODEL.md) · [저장/복구](docs/SAVE_AND_RECOVERY.md)

## 구현 범위

| 기능 | 상태 |
|---|---|
| 계정·사원증·설정 조회, 게스트 세션 | 게스트 구현. Google 계정 연결·복원·계정 삭제 구현, `GOOGLE_CLIENT_ID` 설정 전에는 연결 잠금 |
| 장비 54종 및 간식 20종 카탈로그 | 54종 모두 가격·효과 확정(2026-12-27) |
| 라커룸 구매/착용·간식 회복·영수증 | D1 트랜잭션 및 멱등 처리 |
| 브리핑·준비·시작·정지/이벤트·포기·결과 조회 | 시험 단독 분류/출고 30초, 한 계정 한 활성 근무 |
| 근무 정산·누적·랭킹 | 서버 replay에서 급여·체력 산출. 승급 Lv.2~6, 빠른 기록은 랭킹 보류 |
| 통합 근무 | 분류 20+20 → 출고 40 → 잔업 → 정산 1회. 원격 검증 완료 |
| 가속·폭주·황금·직급별 배치 | 서버 판정 구현, 엔진 연결 전 |
| 성장 네 갈래 | 정산 기록에서 단계 계산 |
| 광고 | AdMob 서버 검증, 휴식·결과 보너스 지급 배포됨(Android 광고 단위 2개). 콘솔 확인 신호의 Google 서명 통과. 앱에서 광고 시청 후 지급은 미확인 |
| Cloudflare 원격 | Workers Free `logis-api-trial` · D1 `logis-db` (APAC) · 바인딩 `DB` |

로컬과 원격의 규칙은 `trial-api-2026-12-27`([규칙·로직 결정](../doc_for_ai/DECISIONS.md))이다. 이전 버전으로 시작한 근무는 그 버전으로 정산한다. 신규 게스트의 체력 75%, 잔고 1,200원, G00은 엔진 Mock의 시험값이며 서버에서 지급한다. 시험 출고는 중립 도크 01/02를 사용하고, 3번 도크는 출시 후 검토한다. 공개 출시용 최종 규칙은 아니다.

## 무료 운영 기준 (2026-12-22 확인)

| Cloudflare Free | 일일/저장 한도 | 설계 대응 |
|---|---:|---|
| Workers 요청 | 100,000/일 | 한 화면의 데이터는 진입 API 1회. 라운드는 이벤트 배치 |
| Workers CPU | 10ms/요청 | 프레임 계산은 Godot, 서버는 제한된 구간 검증과 SQL |
| D1 읽기 | 5,000,000행/일 | 계정·상태·기간별 인덱스, 순위 페이지 최대 20행 |
| D1 쓰기 | 100,000행/일 | 한 행동 1행 전송 대신 배치 1행, 영구 정산 원장 |
| D1 저장 | DB당 500MB / 계정당 5GB / DB 10개 | 실제 사용량 관찰, 승인된 로그 보존·내보내기 정책 |
| D1 쿼리 | 요청당 50개 | 조건 검증 및 D1 batch 활용 |

한도는 계정의 다른 Worker/D1 사용량과 공유된다. 무료 일일 한도 소진 시 서비스 오류가 발생하며 자동 유료 전환을 전제로 하지 않는다. UTC 00:00에 초기화. remote D1 실제 사용량은 Dashboard의 Row Metrics와 Worker 요청/CPU를 확인한다.

### 비용 절감 구조

- Godot는 60FPS 로컬 실행. 판정된 행동만 기록하고 초기 무료 시험에서는 **10초 또는 20행동** 중 먼저 충족하는 시점에 전송하는 설정을 권장한다. 정지·단계 전환·종료에서 전송을 시도하고 오프라인에서는 로컬 로그를 보존한다. 실제 서버는 배치당 최대 48 이벤트/64KB 요청을 받는다.
- `shift_events`는 배치별 1행, `shifts`에 승인된 seq와 체크포인트 저장. 각 물품 ID를 중복 인정하지 않도록 보드/순서/상태에서 검증한다. `shift_credits`는 통합 단계의 중복 물품 제약을 위해 스키마를 준비했다.
- 선택적 `LOGIS_D1_METRICS=true`로 상태 변경 batch의 rows_read/rows_written과 statement 수를 계정 정보 없이 로깅한다. D1 인덱스 쓰기도 사용량에 포함. 로컬 지표로 예산을 계산하고 원격 Free의 CPU·행 사용량으로 재검증한다.
- 랭킹은 확정 정산 transaction에 개인 최고만 upsert. 랭킹 전체 순위를 판마다 전부 재계산하거나 불필요한 크론·KV·R2·DO를 일단 도입하지 않는다.
- 시험 서버는 초대키로 게스트 등록을 제한한다. 정산·구매 영수증을 유지하며 완료된 근무의 체크포인트 로그 보존 길이는 운영에서 확정 후 관리한다.

공식 자료: [Workers 제한](https://developers.cloudflare.com/workers/platform/limits/), [D1 가격 및 무료 한도](https://developers.cloudflare.com/d1/platform/pricing/), [D1 제한](https://developers.cloudflare.com/d1/platform/limits/), [D1 로컬 개발](https://developers.cloudflare.com/d1/best-practices/local-development/).

### 무료 운영 규모 추정 (로컬 측정)

Wrangler 4.171.0/로컬 D1의 실제 batch meta를 확인한 값이다. 원격 Cloudflare에서 실행 시간과 사용량을 재측정해야 한다.

| 상태 변경 | 로컬 측정 D1 쓰기 행 |
|---|---:|
| 게스트 이름 등록 | 9 |
| 일반 프로필 수정 | 5 |
| 간식 구매 | 11 |
| 장비 구매 | 17 |
| 준비 / 시작 | 9 / 7 |
| 새 근무 이벤트 체크포인트 | 12 |
| 정상 정산 | 13~25 |
| 이미 확정된 정산의 다른 요청 키 조회/영수증 | 5 |

예를 들어 향후 120초 통합 판에서 10초마다 체크포인트를 12회 보낸다고 가정하면 준비(9)+시작(7)+체크포인트(12×12)+정산(38, 로컬 실측)=**198행/판**이다. 일일 쓰기 한도 100,000행을 이 작업에만 쓴다면 약 500판/일 이론값이다. 실제 로그인·구매·인덱스·추가 이벤트 등을 고려해 약 250판/일 이하부터 시험하고 원격 지표로 조정하는 방향을 권장한다. 통합 근무는 배치와 상자 일정 때문에 준비·시작 영수증이 각각 약 11KB이므로 저장 용량도 함께 관찰한다. 원격 부하는 미측정이므로 보장된 용량은 아니다.

## 검증 기록

2026-12-22: TypeScript 타입 검사 통과. Wrangler 로컬 D1 migration 2개 적용 통과(게임 테이블 23개). 로컬 Worker+D1 통합 시나리오 2회 실행, 모두 통과(각 약 31초, 최종 변경 재검증 완료). 테스트에는 게스트/등록/중복 이름, 54장비·20상품·18프로필 조회, 동시 간식 구매 1건만 성공, 광고 시험 회복, 근무 준비·취소·시작, 잘못된 이벤트 거부, 분류 20개 정상 정산, 중복 지급 방지, 장비 구매·착용, 출고 중단 및 술 종료, 랭킹, 통합 미확정 규칙 차단을 포함한다. 원격 Cloudflare Free의 CPU·한도 및 실제 엔진 연동은 미검증.

2026-12-24: v2.11 시험값·버전별 판정·무료 물 하루 3회를 추가했다. 타입 검사, `tests/rules.mjs` 3건, 로컬 통합 시험 2건 통과(약 31초). D1 쓰기는 일반 간식 11행, 물 12~13행. 같은 날 원격에 `0003`을 적용하고 Worker `98d87978-c6f6-4f2f-ade3-ba0e0384f720`을 배포했다. 원격 통합 시험 2건 통과(약 60초), 전체 계정의 잔액·체력 원장 불일치 0건, 외래키 오류 0건. 배포 전 버전은 `95017f5b-ca37-4661-b17b-d4416aae0322`.

2026-12-24 통합 근무: 0003까지 적용된 로컬 DB에 `0004`를 추가 적용해 단위 시험 7건, 통합 시험 2건 통과(약 34초). 이어서 원격에 `0004`를 적용하고 Worker `489bfd5b-403e-45de-9a84-1aa75976bd98`을 배포했으며 원격 시험도 모두 통과했다(약 56초). 원격 원장 불일치와 외래키 오류는 0건이다.

2026-12-24 분류 속도 하한: 로컬 DB에 `0005`를 적용해 단위 시험 9건, 통합 시험 2건 통과(약 35초). 이어서 원격에 `0005`를 적용하고 Worker `f07b3156-90f6-4f72-b300-ca5466cfde96`를 배포했으며 원격 시험도 모두 통과했다(약 58초). 원격 원장 불일치와 외래키 오류는 0건이다.

2026-12-24 마지막 결과 찾기: `/v1/lobby`의 `last_result`에 `shift_id`를 추가해 Worker `e6d484f2-f373-4146-81c0-da905effc64c`로 배포했다. migration은 없으며 로컬·원격 시험 모두 통과했다.

2026-12-26 AdMob 보상형 광고: 로컬 DB에 `0006`을 적용해 전체 시험 13건 통과(약 35초). 시험용 키로 서명·위조·변조·중복·횟수를 확인했고 자정 넘김은 DB 날짜를 바꿔 확인했다. 이어서 12-27 원격에 `0006`을 적용하고 Worker `669d9502-b38c-4f21-8397-27ca7b905029`를 배포했다. 원격 시험은 12건 통과, 서명 시험 1건은 로컬 전용이라 건너뛰었다(약 59초). 배포 직후 몇 초간 이전 버전 응답과 연결 거부가 있었고 재실행에서 통과했다. 같은 날 AdMob 콘솔의 URL 확인 신호 4건이 실제 Google 서명으로 통과했다(모두 200, 광고 단위는 시험값 `1234567890`). 보너스 하루 3회 상한은 로컬 시험에 추가해 통과했다. 앱에서 광고를 본 뒤의 지급은 미확인.

2026-12-27 규칙·로직 결정: 새 로컬 DB에 `0001`~`0007`을 적용해 타입 검사와 시험 통과. 규칙 단위 시험 13건, 서버 시험 7건(통합 시나리오, 물, 광고 2건, 근무 만료·승급, 계정 삭제, Google 연결)과 광고를 끈 서버의 비상 급수, 설정 전 Google 잠금을 확인했다. 가속한 출고 근무는 `tests/play.mjs`가 서버 응답만으로 만든 기록을 그대로 제출해 모든 상자가 맞는지 확인한다. Google은 시험용 키로 확인했고 실제 Google 로그인은 미확인. 이어서 원격에 `0007`을 적용하고 Worker `dba5afd9-3447-4608-a56a-53e39a640654`를 배포했다(이전 버전 `669d9502-b38c-4f21-8397-27ca7b905029`). 원격 시험은 통합 시나리오, 물, 미서명 광고 거부, 설정 전 Google 잠금이 통과했고 계정 삭제도 따로 확인했다. 24시간 만료, Lv.6 승급, 비상 급수, 광고 서명, Google 연결은 로컬에서만 확인했다.

## 로컬 실행

Node.js 22 이상 및 npm 권장. 프로젝트는 고정 Wrangler/TypeScript 의존성과 D1 migration을 포함한다.

```sh
cd api
npm ci
npm run typecheck
npm run db:local
npm run dev
```

로컬 접속: `http://127.0.0.1:8787/health`, `GET /v1/bootstrap?platform=android&build=1`. 근무 만료·승급·계정 삭제 시험은 로컬 DB를 직접 바꾸므로 `LOGIS_TEST_PERSIST=<--persist-to 경로>`가 필요하고, Google 시험은 서버에 `--var GOOGLE_CLIENT_ID:test-client.apps.googleusercontent.com --var GOOGLE_KEYS_URL:http://127.0.0.1:8799/`, 시험에 `LOGIS_TEST_GOOGLE=1`을 준다. `npm run test:rules`는 서버 없이 규칙만 검사한다. 별도 터미널에서 `npm test`로 전체 테스트 실행. 약 30초 걸리며 다른 테스트 계정을 생성하므로 오직 로컬/시험 DB에서만 실행한다. 로컬 광고까지 검사하려면 `npx wrangler dev --local --var TEST_ADS:true --var LOGIS_D1_METRICS:true --var ADMOB_KEYS_URL:http://127.0.0.1:8798/`로 서버를 실행하고 시험에 `LOGIS_TEST_ADMOB=1`을 준다.

## 원격 시험 서버와 재검증

2026-12-22 Cloudflare 대시보드에서 Workers Free를 확인했다. 최초 배포 버전은 `95017f5b-ca37-4661-b17b-d4416aae0322`이다. D1 마이그레이션 2개를 적용하고 원격 SQL로 게임 테이블 23개, 장비 54종, 간식 20종, 사진 18종을 확인했다.

| 원격 검사 | 결과 |
|---|---|
| 로그인·접근 제한 | 초대키 누락 403, 미인증 로비 401, 다른 계정의 근무 조회 404 |
| 동시 구매 | 같은 revision으로 보낸 2건 중 1건만 성공, 500원 1회 차감 |
| 진행 저장 | 분류 행동 4개·운반 20개를 1개 배치로 저장. 진행 중 D1과 API에서 seq 4 확인 |
| 정산·재시도 | 분류 급여 29,000원 1회 지급. 취소·중단은 결과 없음. 술 종료는 0원 정산 |
| 새 세션 복구 | 정산 2건 재조회. 잔액 12,200원·체력 99.5%·revision 19가 D1과 일치 |
| 원장 검증 | 초기값에 각 원장 증감을 합산해 잔액·체력 대조. 외래키 오류 0건 |

초대키는 Worker secret `TRIAL_INVITE`와 이 배포 기기의 `api/.env.trial.json`에 보관한다. 파일은 소유자만 읽고 쓸 수 있으며 Git에서 제외했다. 키를 빌드·문서·로그에 넣지 않는다. 브라우저용 Origin은 현재 허용하지 않는다. HTML 빌드 도입 시 `ALLOWED_ORIGINS`에 실제 출처를 등록한다.

```sh
cd api
LOGIS_TEST_BASE=https://logis-api-trial.smong2.workers.dev npm test
```

약 50초가 걸리며 실행마다 원격 QA 계정 3개와 거래·랭킹 기록이 생긴다. 시험이 끝나면 `npm run clean:trial`로 대상을 확인하고 `npm run clean:trial -- --yes`로 삭제한다. 시험이 `.test-accounts`(Git 제외)에 남긴 계정 ID만 지우며, 이름이 시험용 형식이 아니면 중단한다. Cloudflare 로그인이 필요하다. 기본 `npm test`는 로컬에서 실행한다. 원격 시험은 이 배포 주소에만 초대키를 전송한다.

### 같은 서버에 변경 사항 배포

`api`에서 Wrangler 로그인 계정과 Free 요금제, 기존 DB ID를 확인한다. 새 마이그레이션은 검토 후 적용한다. 일반 재배포 시 기존 초대키가 유지된다.

```sh
npm ci
npm run typecheck
npx wrangler whoami
npx wrangler d1 migrations list logis-db --remote
npx wrangler d1 migrations apply logis-db --remote
npm run deploy:trial
```

## 엔진 연동 핵심

엔진 담당 AI는 [엔진 API 연동 가이드](docs/ENGINE_INTEGRATION.md)를 먼저 읽는다. Mock 이관 위치와 페이지 호출 순서 및 저장·재시도·검증 기준을 담았다.

1. 게스트 등록 요청 `POST /v1/auth/session`: `provider:"guest", credential:<기기에서 CSPRNG로 생성한 32바이트 base64url 비밀값>, platform:"android", invite:<원격 QA 서버일 때>`. UUID Idempotency-Key 헤더. 비밀값은 OS 보안 저장소에 보관한다. 서버는 해시로 게스트 식별, 세션 토큰을 발급한다.
2. 세션 토큰은 `Authorization: Bearer <access_token>` 헤더. 최초에는 `/players/register` 후 로비. 만료 시 원래 비밀값과 새 요청 키로 인증.
3. 각 화면 진입 GET과 구매/수정 POST는 [API 요약](docs/README.md) 사용. 정상 변경은 최신 `player.revision` 및 UUID key, 재시도는 동일 key. 확정 실패 수신 시 정책/최신 상태를 확인하고 새 변경은 새 key.
4. 메인게임은 `prepare → start → checkpoints → finish` 또는 `abandon`. 첫 근무는 분류, 두 번째는 출고, 세 번째부터 통합이다. 이벤트는 같은 근무 ID·연속 seq로 전송. 결과는 서버 확인 전 확정 표시하지 않는다.

### 디렉토리

| 폴더 | 역할 |
|---|---|
| src/index.ts | Worker 라우팅·인증·CORS·요청 제한·오류 |
| src/db.ts | D1 접근, player revision 및 멱등 트랜잭션 |
| src/account.ts | 계정·카탈로그·장비·탕비실·랭킹 |
| src/rules.ts | 규칙 버전별 체력·상자 간격·급여 수치 |
| src/game.ts | 시험 분류/출고 결정적 생성·판정·정산 계산 |
| src/shift.ts | 근무 상태·체크포인트·정산 저장 |
| migrations/ | 24개 테이블 및 버전별 seed SQL |
| tests/ads.mjs | 광고 서명 검증·지급 시험. 시험 키 주소를 준 로컬 서버에서 전체 실행 |
| scripts/clean-test-accounts.mjs | 원격 시험이 만든 계정과 연결 기록 삭제 |
| tests/rules.mjs | 규칙 버전별 판정 단위 시험 |
| tests/integration.mjs, water.mjs | Worker+D1 end-to-end 검증. 공용 호출은 client.mjs |

## 미결 항목

원격 배포, Google 로그인 설정, 정산 보존 정책, 엔진 연결 및 Cloudflare 원격 CPU/할당량 실측이 남아 있다. 공개 출시 승인 전에 기획의 승인 버전으로 시험 수치와 시제품 이벤트 규칙을 교체해야 한다.
