# Godot 엔진 API 연동 가이드

2026-12-24 · 규칙 `trial-api-2026-12-27`(2026-12-27 구현, 원격 배포 전. 원격은 `trial-api-2026-12-24-3`) · Godot 4 / GDScript

작업 범위는 [엔진·API 역할 분리](../../doc_for_ai/WORKING_STANDARD.md#엔진api-역할-분리)를 따른다.

**엔진 담당 AI 필수 참고 문서.** 현재 Cloudflare Workers와 D1은 배포 및 서버 통합 검증 완료, 엔진은 Mock 사용 중이다. 엔진 작업 요청을 받으면 이 가이드의 순서대로 해당 범위를 구현하고 [검증 기준](#6-검증-및-인계)을 적용한다.

- [실제 API 계약](API_CONTRACT.md) · [화면별 API 표](README.md) · [저장·복구](SAVE_AND_RECOVERY.md) · [게임 규칙 미결 목록](../../doc_for_ai/GAME_LOGIC.md)
- [실행·접속 및 QA 결과](../README.md) · [실제 요청 순서와 검증값](../tests/integration.mjs)
- 시험 규칙은 [버전별 수치](../src/rules.ts), [서버 게임 판정 코드](../src/game.ts)와 [근무 상태 전환 코드](../src/shift.ts)를 대조한다. 엔진에서 필요한 규칙 참조용이며 API 변경은 API 담당에게 전달한다.

## 1. 접속 환경

| 항목 | 설정 |
|---|---|
| 원격 시험 | `https://logis-api-trial.smong2.workers.dev` |
| 로컬 개발 | `http://127.0.0.1:8787` (API 역할이 제공하는 로컬 Worker/D1) |
| 상태 확인 | [GET /health](https://logis-api-trial.smong2.workers.dev/health) |
| 버전·초기 데이터 | [GET /v1/bootstrap?platform=android&build=1](https://logis-api-trial.smong2.workers.dev/v1/bootstrap?platform=android&build=1) |
| 인증 | 게스트 credential + 원격 QA 초대키로 세션 획득, 이후 Bearer 토큰 |
| 원격 브라우저 | 현재 허용 Origin 없음. Godot 네이티브 HTTPS 시험 우선. 웹 빌드는 API 담당이 실제 Origin 허용 후 연결 |

Mock, 로컬 API, 원격 시험 API를 명시적 개발 설정으로 전환한다. 각 환경의 credential·세션·캐시·미결 기록을 별도 저장한다. 온라인 실패 시 화면에 연결 오류와 재시도를 제공한다. Mock의 성공 상태와 실제 잔액을 혼합하면 안 된다. 기존 `user://mock_player.json`의 예시 소유품·잔고·근무 횟수는 서버로 이관하지 않는다.

원격 초대키는 API 담당이 안전하게 제공하는 QA 값이다. 배포 기기의 `api/.env.trial.json`에 보관되어 있다. 개발용 런타임 입력으로 전달한다. 내보낸 PCK/APK, Git, 화면 로그, CLI 인자, 테스트 결과에 값이 포함되지 않게 한다. 게스트 credential과 Bearer 토큰도 OS 보안 저장소에 보관한다. 출시용 계정 연결은 아래 [Google 계정 연결과 삭제](#google-계정-연결과-삭제)를 따른다.

## 2. 공통 HTTP 계층 및 기존 코드 수정 위치

| 파일 | 연동 작업 |
|---|---|
| `engine/scripts/main.gd` | `MockApi.new()`와 `_boot()`, `_confirm()`, `_route()`를 비동기 API 선택 구조로 변경. 로딩 시도 ID, 모달 잠금 유지. 등록/이름 변경 구분 |
| `engine/ui/page.gd` · 각 페이지 | 기존 `page.api = api` 주입 구조를 유지하되 `page.gd`의 `api: RefCounted` 타입과 `main.gd`의 MockApi 추론 타입을 공통 인터페이스에 맞춘다. 원격 호출은 화면 수명과 요청 번호를 확인하고 응답 적용. 닫힌 페이지의 늦은 응답이 새 화면을 덮지 않게 처리 |
| `engine/autoload/app_state.gd` | 서버 `player.id` 및 `revision` 비교 후 확정 스냅샷만 적용. `player_changed`로 로비/페이지 갱신 |
| `engine/scripts/mock_api.gd` · `data/mock_catalog.gd` | 시연/오프라인 테스트 모드 유지. 원격 모드의 가격·효과·순위·구매 가능 여부는 조회 데이터 사용 |
| `engine/scripts/local_store.gd` | 기존 temp-write/flush/rename 방식 검토 후 계정별 거래·근무 journal에 적용. 저장 실패는 UI에서 알리고 입력/거래를 보류 |
| `engine/scripts/asset_catalog.gd` | 서버 ID와 로컬 에셋 ID의 매핑 확인. 알 수 없는 에셋은 기존 대체 표시 |

공통 API 클라이언트(예: `scripts/http_api.gd`)를 Node로 구현하고 Godot `HTTPRequest` 또는 동등한 비동기 호출 방식을 사용한다. 화면마다 HTTP/인증 처리를 복제하지 않는다. 기존 `api.scenario`, `--health`, `--balance`, 개발용 체력 토글은 Mock 모드에서만 제공한다. 하나의 HTTPRequest 노드를 공유한다면 동시 요청은 큐 또는 개별 노드로 처리한다. 타임아웃·취소·네트워크 오류·HTTP 상태·JSON 스키마 확인을 거쳐 아래 응답 형식을 공통 결과로 반환한다.

```http
GET /v1/lobby
Authorization: Bearer <access_token>

POST /v1/pantry/purchases
Authorization: Bearer <access_token>
Content-Type: application/json
Idempotency-Key: <UUID v4>

{"revision":7,"product_id":"snack-2"}
```

- 성공은 HTTP 200의 `{data:{...},server_time}`. 응답의 `data.player`가 있으면 동일 계정의 최신 revision을 적용한다. 영수증 재응답은 과거 revision일 수 있다.
- 실패는 `{error:{code,message,retryable},server_time}`. HTTP 4xx/5xx, Cloudflare 비JSON 오류, 통신 실패를 구분한다.
- POST마다 안전한 무작위 UUID v4를 생성한다. 현재 `pantry.gd:_key()`의 instance/serial 형식은 교체가 필요하다. 참가 계정·경로·body·UUID를 전송 전에 내구 저장한다(인증 비밀이 들어가는 로그인은 보안 저장소의 별도 미결 로그인 기록 사용). 같은 변경은 같은 key와 body로 재전송한다.
- 거래 내역이 미확정이면 새 키 발급/버튼 재구매를 막고 `GET /v1/operations/{key}`에서 `data.status`, `data.response` 확인. `OPERATION_NOT_FOUND`도 처리 완료 여부가 모호할 때는 동일 요청을 재전송한다. 서버 `pending_operations`는 현재 빈 배열이므로 로컬 미결 journal을 반드시 관리한다.
- 서버의 `REVISION_CONFLICT`는 최신 상태 GET 후 사용자 입력을 재검토한다. 의미가 바뀐 새 거래에는 새 UUID. `KEY_CONFLICT`는 저장된 요청을 확인한다. `SHIFT_LOCKED`는 미확정 근무 조회, `SEQ_CONFLICT`는 checkpoint 확인 및 재전송 경계 재조정. `401 AUTH_REQUIRED`는 원래 게스트 credential로 세션 재발급 후 같은 미결 요청 복구.
- `RULE_PENDING`, `AD_NOT_CONFIGURED`, `LOW_HEALTH`, `WATER_LIMIT`, `LOCKED_ITEM`, `INSUFFICIENT_FUNDS`, `DUPLICATE_NAME` 등은 화면에 실제 원인을 표시한다. 429/503·전송 오류는 제한된 지수 백오프로 조회/동일 요청 재시도한다. 프레임마다 폴링하지 않는다.

## 3. 인증과 페이지 API 매핑

1. 앱 시작에서 저장된 세션으로 `GET /v1/bootstrap?platform=android&build=<앱 정수 빌드번호>`. 신규는 인증 헤더 없이 요청한다. `app.update_required`와 `features`를 먼저 판단.
2. 세션이 없거나 만료됐으면 기기에 보관한 32바이트 CSPRNG credential을 base64url(패딩 없이 43자, `+`→`-`, `/`→`_`, 끝 `=` 제거)로 변환해 `POST /v1/auth/session`. 최초 1회 생성한 값은 재실행 시 유지한다. 로그인 요청 자체도 UUID가 필요하며 응답 유실 시 같은 key/body 재시도한다.

```json
{"provider":"guest","credential":"<기기 고유 43자리 base64url>","platform":"android","invite":"<QA 실행 시 주입>"}
```

3. `data.session.access_token`, `expires_at` 보관. `registration_required=true`면 `POST /v1/players/register`에 `{"name":"닉네임"}`. 재로그인은 새 세션 발급이며 신규 계정을 만들지 않는다.
4. 등록된 계정은 로비 GET으로 진입. bootstrap/로비의 `active_shift` 및 로컬 미결 거래가 있으면 먼저 복구 상태를 보여준다.

아래 경로 앞에는 모두 `/v1`을 붙인다. 인증이 필요한 모든 호출에 Bearer 헤더, 표의 모든 POST에 UUID 헤더를 보낸다.

| 화면 · 파일 | 진입 GET 및 필수 표시 필드 | 버튼/쓰기 POST |
|---|---|---|
| #1 타이틀 · `main.gd` | `/bootstrap` → app, session, player, features, active_shift | `/auth/session`, `/players/register` |
| #2 로비 · `lobby.gd` | `/lobby` → player, actions.can_work/blocked_reason, last_result, active_shift | 설정(소리·진동)은 로컬 |
| #2-1 사원증 · `badge.gd`, `main.gd` | `/badge` → photos, promotion, player, download_url(없으면 QR 비활성) | `/players/profile` {revision,name 또는 photo_id} |
| #2-2 장비 · `locker.gd` | `/locker` → items, slot_limit, effects, owned_ids, player | `/gear/purchases` {revision,item_id}, `/gear/equipment` {revision,equipped_ids} (최종 배열) |
| #2-3 브리핑 · `brief.gd` | `/briefing` → offer, boss, can_start, blocked_reason, player | `/shifts/prepare`, `/shifts/{id}/start`, `/shifts/{id}/cancel` |
| #2-4 탕비실 · `pantry.gd` | `/pantry` → products, filters, water(남은 횟수·단계 회복량), rest, player | `/pantry/purchases` {revision,product_id}, `/rest/requests`, `/ads/claim`([광고 순서](#광고-연동)) |
| #2-5 랭킹 · `ranking.gd` | `/rankings?category=delivery&period=weekly` → top3, rows, my_rank, next_cursor | 탭/기간/더보기 GET |
| #3 성장 · `growth.gd` | `/growth` → player, promotion, branches, policy_status | 갈래마다 best, level, steps 4개. 예시 숫자를 쓰지 않는다 |
| #4 출고 / #5 분류 · 신규 씬 | `/shifts/{id}` → shift(설정/체크포인트), player | `/shifts/{id}/checkpoints`, `/finish`, `/abandon` (같은 shift 경로) |
| 일시정지 · 신규 공용 씬 | 로컬 진행 및 마지막 서버 ACK | pause/resume 이벤트, 포기 시 abandon |
| #6 결과 · 신규 씬 | `/shifts/{id}/result` → status, result, player, ranking_status, allowed_actions | 결과 재조회 |

### 기존 Mock UI와 필드 차이

| 기존 엔진 필드/함수 | 실제 API 기준 |
|---|---|
| `health_pct` (정수) | `health_u` 1,000,000 = 100%. 표시용 % = health_u / 10000.0, 정수 게이지는 내림. 판정은 `health_u >= 300000` 및 서버 can_work/can_start |
| `first_shift`, `alcohol_risk` | 각각 `completed_shifts == 0`, `alcohol_pending`. 진행 중은 checkpoint.alcohol_active |
| `rests`, `rest_day` | `rest.remaining`, `rest.reset_at`(서버), `rest.available`. 남은 수를 표시하고 기기 날짜로 초기화하지 않는다 |
| `register(value)` | 최초 register와 이름 변경 profile을 각각 호출 |
| `equip(id, replacement)` | 기존 UI에서 후보 목록 구성 후 최종 `equipped_ids` 전체 제출. 승인 목록으로만 갱신 |
| Mock의 물 30% 무제한 회복 | `water.remaining`과 물 상품의 `gain_hp_u` 표시. 소진은 `WATER_LIMIT`. 구매 응답 `water_remaining` 사용 |
| `shift_rules.gd` 체력 비용 상수 | `shift.stamina_cost`(장비 적용 전 단위값)와 `limits.hp_discount_pct` 사용 |
| ×2 가속·폭주·황금 | [가속·폭주·황금](#가속폭주황금)을 따른다. `shift.belt`가 null이면 가속과 폭주를 끈다 |
| Mock 장비/상품 카탈로그 | 동일 stable item_id와 asset_id. 가격·효과·판매 가능 여부/잠금은 서버 items/products. 장비 54종 모두 가격과 효과가 있다. 상품 group은 서버 basic/alcohol/side/comic 값 기준으로 표시명 변환 |
| `purchase`의 `before` | `before_hp_u`, `after_hp_u`, `spent_krw`, `alcohol`, player. 성공 후 배출·회복 토스트 |
| 랭킹의 고정 ID=4 | 행의 `is_me`, `player_id`, `rank`, `my_rank` 사용. top3와 rows 중복 추가 방지. `next_cursor`를 다음 GET에 전달 |
| 순위 기준 | delivery=count, speed=ms, stamina=hp_u, collection=count, wage=krw. period=weekly/all, collection은 all만. 카드 표시 단위 변환 |
| `brief.gd` 로컬 shift_plan / 가상 시작 | 서버 offer의 goal, total_time_ms, bundle_limit, mode, expires_at. prepare/start ACK 흐름으로 교체 |

서버 데이터와 페이지별 DTO의 공통 필드를 변환하는 계층을 둔다. 가격·성장값·시간 등의 임시 UI 데이터를 운영 데이터로 덮어쓰는 경로를 제거한다.

## 4. 한 판 근무의 생명주기

```mermaid
flowchart TD
 B["브리핑 GET · offer"] --> P["prepare POST · shift_id/prepare_token/config 저장"]
 P --> C["3·2·1"]
 P --> X["cancel · 준비 취소"]
 C --> S["start POST · ACK 확인 후 GO"]
 S --> G["로컬 조작·이벤트 journal"]
 G --> K["checkpoints POST · accepted_seq"]
 K --> G
 G --> F["종료 요청 영속화 → finish POST"]
 G --> A["abandon POST · 직접 포기/강제 종료"]
 F --> R["result GET · 확정 급여와 player"]
```

- prepare 요청 `{"offer_id":"<offer>","revision":7}`. 응답의 `shift_id, prepare_token, config, shift, player` 저장. offer 만료 시 다시 GET. prepared는 취소할 때까지 서버에서 열린 근무이므로 만료된 예약도 cancel로 해제.
- 카운트다운 후 start 요청 `{"prepare_token":"<prepare_token>","revision":8}` (prepare 응답의 최신 revision). `started_at, shift, checkpoint, player` 수신 후 GO. start 응답 유실이면 동일 요청을 조회/재시도한다. 준비 취소는 `{"reason":"cancel"}`.
- 첫 정상 정산 전 `sorting_only`, 두 번째 `outbound_only`. 목표는 분류 20개, 출고 15개, 기본 각 30초 + 장비 효과. 세 번째부터 `integrated`, 목표 80(분류 40+출고 40), 기본 120초 + 장비 효과. 통합을 지원하지 않는 이전 서버는 `RULE_PENDING`을 반환하므로 `can_start`와 `features.integrated_work`로 판단한다.
- 정산/포기/취소 ACK까지 동일 계정의 새 근무와 구매를 잠근다. 시작 ACK 시 술 예약 소비. 취소는 소비 없음.
- 근무 시계는 단조 증가 시간(`Time.get_ticks_msec()`)에서 일시정지 시간을 제외한 정수 ms. 3·2·1 동안 경과시키지 않는다. 판정 시각은 `0 <= elapsed_ms < shift.limits.total_time_ms`이며 서버 시작 후 실제 경과보다 1초 이상 앞서면 거절된다.

### 시험 분류/출고 이벤트

서버 config/체크포인트의 ID와 좌표를 그대로 사용한다. `prepare.config.initial_checkpoint`와 `start.checkpoint` 모두 포함된다. 처음 시작은 start에서 받은 최신 checkpoint가 기준이다.

```json
{"from_seq":0,"events":[{"seq":1,"elapsed_ms":500,"type":"sorting_drop","item_ids":["s0_0","s0_1"],"target":"fruit","path":[[0,0],[1,0]]}]}
```

위 예시는 해당 행이 fruit일 때만 성공한다. 보드에서 실제 ID/category/x/y를 읽어 구성한다. 5열×4행 격자, x=0~4/y=0~3. 경로는 픽셀 좌표 대신 8방향 인접 셀 목록(최대 100점), 동일 종류 물품·중복 제외·bundle_limit 적용 순으로 선택한다. target은 fruit/toy/clothing/ball. 정답 놓기 후 물품 제거 및 열별 아래부터 y=3,2… 낙하, 전부 비면 같은 seed로 새 보드 생성. 잘못된 트럭은 체력 차감 및 실수 1회, 물품 유지. 시험 보드 생성·낙하·체력 계산은 서버 `game.ts`의 boardFor/gravity/applyCost를 동일하게 구현하고 고정 seed 테스트로 일치시킨다. JS 32비트 unsigned 연산은 GDScript 정수 연산에서도 마스크/시프트 결과를 대조한다.

```json
{"from_seq":0,"events":[{"seq":1,"elapsed_ms":100,"type":"switch_toggle"},{"seq":2,"elapsed_ms":750,"type":"outbound_judgement","box_id":"b0","switch_route":"dock_02"}]}
```

출고는 서버 `shift.box_schedule`의 id/route/junction_ms 사용. 초기 스위치는 `checkpoint.switch_route`(첫 상자 방향), 토글은 dock_01↔dock_02. 실제 분기 시점마다 `outbound_judgement`를 누락 없이 추가한다. 위 예의 b0/750ms는 첫 시험 상자의 시각 예시다. 경과 ms가 분기점에 도달하면 해당 상자 판정을 먼저 기록해야 한다. pause 이벤트는 분기 판정 후 처리하며 resume의 경과시간은 pause와 같다.

- seq는 1부터 연속, from_seq는 마지막 server accepted_seq. 이벤트는 제출 후 의미·순서를 변경하지 않는다.
- 전송 기본 주기는 10초 또는 20판정 중 먼저 도달 시점, 추가로 정지·전환·백그라운드·종료에 flush. 최대 48건/64KB. 배치 중에는 다음 배치의 ACK 순서를 보호한다. checkpoint에 새 이벤트가 없으면 보내지 않는다.
- 정상 놓기/상자 판정 등 입력 직후 journal에 즉시 내구 저장하고 조작·연출과 동기화한다. 서버 response의 `accepted_seq,checkpoint,player`를 확인하고 이후 로컬 미전송 이벤트는 유지한다. 서버 ACK가 로컬 예상과 다르면 서버 checkpoint에 미확정 이벤트를 다시 적용해 확인한다. 순서/판정 차이는 기록하고 복구한다.
- 종료 사유 exhausted/alcohol이면 더 이상 이벤트를 만들지 않는다. 정상 제한시간 종료는 `client_metrics.elapsed_ms`를 정확히 전체 제한 ms로 설정, 출고는 모든 마감 전 상자 판정이 필요하다. 정지와 마감이 같은 순간이면 마감을 먼저 처리하고, 정지한 동안에는 시계가 멈춘다.

### 분류 속도 하한

- 놓기를 기록하기 전에 `elapsed_ms >= checkpoint.drop_ready_ms + drop_timing.per_item_ms × 물건 수`인지 확인한다. 이르면 놓기로 처리하지 않고 물건을 제자리에 둔다. 오분류도 같다.
- 놓은 뒤에는 로컬 `drop_ready_ms`를 `elapsed_ms + return_ms`로 바꾼다. 다음 배치가 들어오면 그 놓기의 `elapsed_ms`로, 재개하면 기존 값과 현재 시각 중 이른 값으로 바꾼다.
- `drop_timing`이 null이면 검사하지 않는다. `TOO_FAST`를 받으면 같은 묶음을 재전송하지 말고 이벤트 기록 오류로 다룬다.

### 통합 근무

1. 분류 배치는 `shift.sorting_boards`의 두 개를 순서대로 쓴다. 첫 배치를 비우면 다음 배치가 들어온다. 입고 연출 0.2~0.3초는 `elapsed_ms`에서 제외한다.
2. 40번째 물건을 실은 `sorting_drop`이 접수되면 서버가 바로 출고로 전환한다. 전환 이벤트는 보내지 않는다. 그 이벤트의 `elapsed_ms`가 `checkpoint.outbound_started_ms`이며 전환 연출 동안 시계를 멈춘다.
3. 가속하지 않은 상자 분기 시각은 `outbound_started_ms + outbound_plan[i].offset_ms`다. 가속하면 다음 절의 식을 쓴다. 연결이 끊겨도 이 값으로 이어서 진행한다. 제한 시간 이상인 상자는 판정하지 않는다.
4. 스위치는 첫 상자 방향으로 맞추고 카운트다운을 다시 하지 않는다. 출고 연속 횟수는 0에서 시작한다.
5. 출고 40개를 채우면 같은 상자 일정으로 잔업이 이어진다. 마지막 분류에서 체력이 0%가 되면 전환하지 않고 정산한다.
6. 분류와 출고 이벤트를 같은 배치에 보내도 결과는 같다. `finish`는 근무 전체에서 한 번만 보낸다.

### 가속·폭주·황금

상자는 한 번에 하나씩 분기점으로 온다. 엔진은 `checkpoint.belt`와 같은 값 세 개만 갖고 있으면 된다: 마지막으로 계산한 시각 `clock_ms`, 다음 상자까지 기본 속도로 남은 시간 `remaining_ms`, 가속 여부 `boost`.

- 출고를 시작하면 `clock_ms`는 시작 시각, `remaining_ms`는 첫 상자의 `gap_ms`다.
- 가속 중 간격은 `fast = max(belt.min_gap_ms, ceil(gap_ms / 2))`다. 폭주 상자(0.72초)는 가속해도 0.5초다.
- 다음 상자의 분기 시각은 가속하지 않으면 `clock_ms + remaining_ms`, 가속 중이면 `clock_ms + ceil(remaining_ms × fast / gap_ms)`다.
- 버튼을 누르거나 떼면 `boost_start`, `boost_end`를 기록한다. 이때 지난 시간 `spent = elapsed_ms − clock_ms`만큼 `remaining_ms`를 줄인다. 직전까지 가속 중이었으면 `floor(spent × gap_ms / fast)`를 뺀다. 그다음 `clock_ms = elapsed_ms`로 바꾼다.
- 상자를 판정하면 `clock_ms`는 그 분기 시각, `remaining_ms`는 다음 상자의 `gap_ms`가 된다. 가속 상태는 유지한다.
- 정지하면 서버가 가속을 끝낸다. 재개한 뒤에도 버튼을 누르고 있으면 `boost_start`를 다시 보낸다. 이미 가속 중일 때의 `boost_start`와 아닐 때의 `boost_end`는 오류다.
- 분기 시각이 지난 상자가 있으면 다른 이벤트보다 그 판정을 먼저 기록한다.
- 폭주는 `outbound_plan[].rush`, 황금은 `outbound_plan[].golden`과 `sorting_boards[][].golden`으로 표시한다. 엔진이 새로 뽑지 않는다.
- 같은 계산을 하는 시험 코드는 [tests/play.mjs](../tests/play.mjs), 경계값은 [tests/rules.mjs](../tests/rules.mjs)에 있다.

### Google 계정 연결과 삭제

1. `bootstrap.features.google_login`이 false면 버튼을 숨긴다.
2. 앱에서 Google 로그인으로 ID 토큰을 받아 `POST /v1/auth/link`에 `{"provider":"google","id_token":"..."}`를 보낸다. 토큰을 저장하거나 로그에 남기지 않는다.
3. 새 기기에서는 `POST /v1/auth/session`에 같은 본문을 보낸다. `ACCOUNT_NOT_LINKED`면 게스트로 시작할지 묻는다.
4. 계정 삭제는 유저가 한 번 더 확인한 뒤 `POST /v1/players/delete`에 `{"revision":n,"confirm":"DELETE"}`를 보낸다. 성공하면 기기에 저장한 credential, 토큰, 근무 기록을 지운다. 응답을 받지 못했을 때 `AUTH_REQUIRED`가 나오면 이미 삭제된 것이다.

### 결과 제출

```json
{"from_seq":4,"events":[],"end_reason":"time_limit","client_metrics":{"elapsed_ms":30000}}
```

위 값은 30초 제한, 마지막 seq=4인 경우다. 마지막 미전송 이벤트가 있으면 최대 배치 크기 내에서 finish에 포함한다. 그 이상이면 먼저 checkpoints로 나누어 ACK 받은 후 finish. exhausted/alcohol은 서버가 확인한 종료 이유와 일치해야 한다. 결과 화면은 `status=settled`의 result.wages, delivered, misses, promotion, new_best_categories와 player를 표시한다.

직접 포기/중단은 `POST /v1/shifts/{id}/abandon`에 `{"from_seq":4,"events":[],"reason":"gave_up"}` 또는 `interrupted`. 결과/급여 미지급, 기존 체력·술 소모 유지. 이미 종료 사유가 확정된 근무에 `FINISH_REQUIRED`가 나오면 동일한 미전송 이벤트를 보존하고 서버 ACK 기준으로 정상 finish를 복구한다.

### 광고 연동

1. 버튼은 `/bootstrap`의 `features.ads`와 `/pantry`의 `rest.available`, 결과 응답의 `bonus_ad.available`이 참일 때만 켠다. 사용자가 누르기 전에는 광고를 시작하지 않는다.
2. 광고를 먼저 불러온다. 불러오지 못하면 서버에 요청하지 않고 "지금은 광고가 없어요"로 안내한다.
3. `/rest/requests` 또는 `/shifts/{id}/bonus`를 호출하고, 응답의 `custom_data`를 `ServerSideVerificationOptions.custom_data`에 **광고를 보여주기 전에** 넣는다. `claim_id`는 기기에 저장한다. 닉네임이나 이메일은 넣지 않는다.
4. 광고 중에는 소리와 입력을 멈춘다. 시청 완료 콜백을 받으면 `/ads/claim`을 부른다. `AD_PENDING`이면 1초, 2초, 4초 간격으로 다시 시도하고 "보상 확인 중"을 표시한다. 성공 응답 전에는 체력이나 잔고를 올리지 않는다.
5. 중간에 닫으면 보상 없이 원래 화면으로 돌아간다.
6. 앱을 다시 켜면 `/lobby`의 `unclaimed_ad_rewards`를 확인해 남은 보상을 `/ads/claim`으로 받는다.
7. 보너스 버튼은 `급여 입금 확인 중` 화면과 직접 포기한 근무에는 표시하지 않는다. 문구에는 "게임 머니"라고 적는다.
8. AdMob 앱 ID는 `ca-app-pub-3035062638914262~4581432627`(앱에 하나), 휴식 광고 단위는 `ca-app-pub-3035062638914262/8933253942`다. +10%p와 +30%p는 같은 광고 단위를 쓰고 회복량은 서버가 정한다. 결과 보너스 광고 단위는 `ca-app-pub-3035062638914262/7594929579`다. 모두 Android용이다.
9. 개발 중에는 Google 시험용 광고 단위를 쓴다. 실제 광고를 직접 반복 시청하지 않는다.

## 5. 저장 및 재실행 순서

| 로컬 내구 저장 | 서버 확정(D1) |
|---|---|
| 인증은 OS 보안 저장소, 소리·진동은 user://settings.json | 세션·계정·장비·실적·잔액·체력·규칙 버전 |
| 계정/환경 구분 player 캐시, 미확정 POST의 경로·body·UUID | 거래 영수증, revision, 장비·회복 원장 |
| shift_id/prepare_token/config/ACK seq, 미전송 이벤트, monotonic elapsed, 종료 요청·키 | 근무 상태, 체크포인트, 이벤트 배치 |
| 정산된 shift_id/result_id 및 최근 확인 스냅샷 | 정산 결과·급여/체력 원장·성장·랭킹 |

**앱 완전 종료 뒤 복구** (같은 실행 내 일시정지와 구분).

1. bootstrap → 로컬 journal 읽기 → GET shift/operation/result. 응답 유실이었던 finish는 같은 shift_id·키·body로 확인한다.
2. 서버 settled면 저장된 결과를 복원한다. prepared면 cancel하고, active + 로컬 정상 종료 marker가 있으면 finish를 복구한다.
3. active + 정상 종료 marker가 없으면 완전 종료된 판으로 처리한다. 미전송 이벤트가 있으면 최신 ACK 이후분으로 abandon(interrupted) 제출한다. 서버에 terminal_reason이 있는 경우 정상 finish를 우선 복구한다. 조회 불가 시 미확정·재시도 표시와 거래 잠금을 유지한다.
4. 서버 스냅샷으로 로비를 갱신하고 해당 확정 journal을 정리한다. 캐시·이벤트는 계정과 환경별로 분리한다.
5. 기존 응답의 `last_result.result_id`는 shift_id와 다른 ID다. result GET에는 shift_id를 사용한다. 기기 변경으로 저장된 shift_id가 없으면 `/lobby`의 `last_result.shift_id`로 `/shifts/{shift_id}/result`를 조회한다. 가장 최근에 정산된 1건만 제공하며, 중단·취소한 근무는 포함하지 않는다.

## 6. 검증 및 인계

아래 순서로 역할 작업을 나눈다.

| 단계 | 완료 조건 |
|---|---|
| ① 공통 클라이언트 | Mock 회귀 테스트, HTTP 200/401/422/503, 타임아웃, 서버 오류 응답, UUID 재시도 및 revision 역행 방지 |
| ② 계정·화면 | 신규·재실행·세션 만료 복구, 로비/사원증/장비/브리핑/탕비실/랭킹/성장 실제 조회. 사진/이름/장비 변경과 구매 재조회 |
| ③ 단독 근무 | 준비 취소·GO ACK, 분류 20개 정산·출고 단독 시험, 일시정지/실수/술/체력0/포기, result 재조회. 통합 근무의 두 번째 입고·전환·잔업·정산 1회 확인 |
| ④ 복구 | 같은 POST 중복·응답 유실, 두 기기의 revision 경쟁, 앱 강제 종료, 오프라인 journal, 서버 확정값과 UI 일치 |
| ⑤ 원격 최종 QA | API 담당의 로컬/원격 테스트와 엔진 실제 실행을 각각 확인하고 데이터 저장/결과를 비교. 시연 및 테스트 계정으로만 실행 |

[API 통합 테스트](../tests/integration.mjs)는 API 시험 범위의 HTTP/DB 검증 예제다. 분류 4묶음 20개, 첫 정상 정산 29,000원, 중복 지급 0건이 원격에서 확인됐다. 엔진 실행 검증은 별도 수행한다.

완료 시 `engine/docs/TEST_REPORT.md`에 테스트 환경(Mock/local/remote), 규칙 버전, 검증 기기, 화면별 GET/POST, 결과/실패/미결 사항을 기록한다. 인증 값은 제외한다. [공통 AUDIT](../../doc_for_ai/AUDIT.md)에 전달할 변경·결과를 기록하고 API 필드/게임 정책 문제는 해당 담당에게 전달한다.

현재 원격 시험은 단독·통합 근무, 게스트 인증, 시험 경제를 지원한다. AdMob 서버 검증은 배포됐고 AdMob 콘솔의 확인 신호를 통과했다. 앱에서 광고를 본 뒤의 지급 확인이 남았다. 성장 갈래와 Google 계정 연결은 서버에 구현했고 원격 배포 전이다.
