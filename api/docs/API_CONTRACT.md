# API v1 초안 · 엔진 공용 계약

기준: Plan v2.8, [공통 기준](../../doc_for_ai/WORKING_STANDARD.md), [결정 목록](../../doc_for_ai/GAME_LOGIC.md). 게임 수치와 예시는 시험 데이터다. API 경로·필드·오류 기준 초안이다. Cloudflare Free에 시험 배포했다. 네이티브 시험 주소는 `https://logis-api-trial.smong2.workers.dev/v1`이다. [실행·무료 운영](../README.md).

엔진 작업자는 [엔진 API 연동 가이드](ENGINE_INTEGRATION.md)의 기존 Mock 매핑과 검증 기준을 함께 확인한다.

## 공통

- Base `/v1`, HTTPS, JSON UTF-8. 인증된 계정은 서버 발행 세션 토큰 `Authorization: Bearer ...` 사용. 로그인 공급자는 L18 결정 후 확정한다.
- 금액 `*_krw` 정수, 수량 정수, `*_ms` 정수, 시각 UTC ISO 8601, 체력 `*_hp_u` 정수(1 = 0.0001%p, 100%=1,000,000). UI는 unit을 %로 변환한다.
- 응답에는 서버 기준 player revision과 server_time 포함. 쓰기 성공 시 동일 원자적 player 스냅샷을 반환한다. 엔진은 최신 revision만 적용하며 실패 때 마지막 확정값을 유지한다.
- 모든 상태 변경 POST는 `Idempotency-Key`(UUID, 클라이언트 영속 저장), 예상 player revision 또는 shift seq 포함. 동일 key·내용 재요청은 동일 결과이며 바뀐 내용은 409. 무응답은 같은 key로 조회·재시도하며 UI를 성공 처리하지 않는다.
- 자산은 앱 번들 asset_id. 카탈로그와 규칙 버전이 맞지 않으면 갱신 안내. 서버에서 화면 배치/텍스처 URL 대신 상태와 ID를 제공한다.

성공 형식 예시:

```json
{"data":{"player":{"id":"p_123","employee_no":"C-000001","registered":true,"name":"유잭맨","level":1,"rank":"물류 인턴 아조씨","health_u":750000,"balance_krw":1200,"photo_id":"1A","avatar_asset_id":"profile.lv1","equipped_ids":["G00"],"cumulative_delivered":0,"completed_shifts":0,"alcohol_pending":false,"revision":7}},"server_time":"2026-12-22T01:00:00Z"}
```

오류 형식 `{"error":{"code":"REVISION_CONFLICT","message":"상태를 다시 확인해 주세요","retryable":true},"server_time":"..."}`. 거래 미확정은 HTTP 202 + `operation_id,status:"pending"`. 401 AUTH_REQUIRED, 409 REVISION_CONFLICT/SHIFT_LOCKED/KEY_CONFLICT/RULE_UNSUPPORTED, 422 INVALID_NAME/DUPLICATE_NAME/BLOCKED_NAME/LOCKED_ITEM/INSUFFICIENT_FUNDS/LOW_HEALTH/ABOVE_WATER_THRESHOLD/WATER_LIMIT/FULL_HEALTH/INVALID_EVENT/AD_NOT_VERIFIED, 426 UPDATE_REQUIRED, 429 RATE_LIMITED, 503 TEMPORARY_UNAVAILABLE. 실제 확정 실패와 결과 확인 불가를 구분한다.

## 1. 페이지 진입 조회

각 페이지는 1개 주 API와 로컬 에셋으로 초기 화면을 구성한다. 리스트·상세의 추가 요청은 사용자 행동에 따라 수행한다. 엔진 내부 Mock의 화면 번호가 구 #2-6이어도 API에서는 최신 #2-5 랭킹이다.

| 화면 / GET | data 내부 구조 | 갱신 기준 |
|---|---|---|
| #1 `/bootstrap?platform=android&build=10` | `app{min_build,update_required,store_url},session{authenticated},player|null,rule_version,catalog_version,active_shift|null,pending_operations[],features,links{download_url}` | 최초·재접속·백그라운드 복귀 |
| #2 `/lobby` | `player,actions{can_work,blocked_reason},last_result{result_id,shift_id,promoted,new_best}|null,active_shift,unclaimed_ad_rewards[{claim_id,kind,hp_u,krw}],pending_operations` | 진입·정산·회복·장비/프로필 수정 후 |
| #2-1 `/badge` | `player,photos[{id,asset_id,required_level,unlocked}],promotion{next_level,next_rank,remaining_delivered,required_challenge,unlock_text},download_url|null` | 진입·사진/이름·승급 후 |
| #2-2 `/locker` | `player,slot_limit,owned_ids,effects{extra_time_ms,hp_discount_pct,extra_capacity},items[{id,name,category,asset_id,price_krw,effect,owned,equipped,purchasable,blocked_reason}]` | 구매·장착·레벨 변경 후 |
| #2-3 `/briefing` | `player,offer{offer_id,rule_version,mode,goal,phase_targets,base_time_ms,extra_time_ms,total_time_ms,bundle_limit,alcohol_pending,expires_at},boss{asset_id,name,line},can_start,blocked_reason` | 화면 진입·revision 변경·offer 만료 후 |
| #2-4 `/pantry` | `player,products[{id,name,asset_id,group,price_krw,gain_hp_u,alcohol,available,blocked_reason}],filters[],water{steps_hp_u[],cap_hp_u,remaining,emergency_available,reset_at},rest{options_hp_u,remaining,reset_at},pending_operations` | 회복·구매 후, 재입장·일자 전환 |
| #2-5 `/rankings?category=delivery&period=weekly&cursor=...` | `category,period,as_of,period_start,period_end,top3[],rows[],my_rank|null,next_cursor|null,update_status` (행: player_id,name,level,rank,metric_value,unit,misses,achieved_at,is_me) | 진입·탭 변경·더보기·다시 확인. collection은 all만 |
| #3 `/growth` | `player,branches[{id:stamina\|income\|speed\|accuracy,metric,better:lower\|higher,best\|null,level,steps[{step,target,achieved}]}],promotion,policy_status` | 진입·정산/승급 후 |
| #4/#5 `/shifts/{shift_id}` | `shift{status,mode,phase,rule_version,seed,phase_targets,limits,stamina_cost,drop_timing,initial_hp_u,accepted_seq,checkpoint,alcohol_active,deadline_policy},player` | 시작 승인, 단계 이동 전 확인 필요 시, 연결 복구 |
| Pause | 같은 실행 내 로컬 `shift_state` 및 서버 `accepted_seq` | 멈춤/재개는 로컬, 저장은 [SAVE](SAVE_AND_RECOVERY.md) |
| #6 `/shifts/{shift_id}/result` | `status,result|null,player,ranking_status,bonus_ad{available,blocked_reason,reward_krw,remaining,reset_at}|null,allowed_actions` | 종료 제출/다시 확인/재실행 복구 |

예시 (필드는 테스트 환경용, 1개의 데이터 객체 안에 위 구조를 사용):

```json
{
  "player": {"id":"p_123","revision":7,"health_u":750000,"balance_krw":1200,"completed_shifts":0},
  "offer": {
    "offer_id":"offer_01","rule_version":"trial-2026-12-20","mode":"sorting_only","goal":20,
    "phase_targets":{"sorting":20,"outbound":0},"base_time_ms":30000,"extra_time_ms":0,
    "total_time_ms":30000,"bundle_limit":6,"alcohol_pending":false,"expires_at":"2026-12-22T01:05:00Z"
  },
  "boss":{"asset_id":"brief.boss_lv1","name":"김반장","line":"형님, 첫 근무입니다!"},
  "can_start":true,"blocked_reason":null
}
```

```json
{
  "products":[
    {"id":"snack-1","name":"물","asset_id":"snack.s01","group":"basic","price_krw":0,"gain_hp_u":0,"alcohol":false,"available":false,"blocked_reason":"ABOVE_WATER_THRESHOLD"},
    {"id":"snack-4","name":"초코바","asset_id":"snack.s04","group":"basic","price_krw":1200,"gain_hp_u":130000,"alcohol":false,"available":true,"blocked_reason":null}
  ],
  "filters":["all","basic","alcohol_and_side","comic"],
  "water":{"steps_hp_u":[100000,40000,16000],"cap_hp_u":300000,"remaining":3,"reset_at":"2026-12-22T15:00:00Z"},
  "rest":{"options_hp_u":[100000,300000],"remaining":5,"reset_at":"2026-12-22T15:00:00Z"}
}
```

## 2. 상태 변경

| POST | 요청 본문 핵심 | 반환 data |
|---|---|---|
| `/auth/session` | 게스트: provider=guest, credential, platform, invite. Google 복원: provider=google, id_token | session/access token, player 또는 등록 요구 |
| `/auth/link` | provider=google, id_token | linked, player. 이미 다른 계정에 연결됐으면 409 ACCOUNT_ALREADY_LINKED |
| `/players/delete` | revision, confirm="DELETE" | deleted=true. 계정과 모든 기록을 지우며 되돌릴 수 없다 |
| `/players/register` | name | player (고정 player_id·employee_no) |
| `/players/profile` | revision, name 또는 photo_id | player |
| `/gear/purchases` | revision, item_id | operation_id,item_id,spent_krw,player |
| `/gear/equipment` | revision, equipped_ids(최종 목록) | player,effects |
| `/pantry/purchases` | revision, product_id | operation_id,product_id,before_hp_u,after_hp_u,spent_krw,alcohol,emergency,water_remaining(물만, 그 외 null),player |
| `/rest/requests` | revision, selected_reward_hp_u | claim_id,kind,custom_data,verification_mode,reward{hp_u,krw} |
| `/shifts/{id}/bonus` | revision | 위와 같음. 가장 최근에 정산한 근무만 가능 |
| `/ads/claim` (`/rest/claim`도 동일) | claim_id | kind,before_hp_u,after_hp_u,reward_krw,remaining,player |
| `/shifts/prepare` | offer_id,revision | shift_id,status=prepared, config(고정 rule/version/seed/배치/효과) |
| `/shifts/{id}/start` | prepare_token 또는 준비 식별값,revision | status=active,started_at,player,checkpoint(seq=0) |
| `/shifts/{id}/cancel` | prepared 상태, reason | status=cancelled,player |
| `/shifts/{id}/checkpoints` | from_seq, events[], client_checkpoint | status,accepted_seq,checkpoint,player |
| `/shifts/{id}/finish` | from_seq,events[],end_reason,client_metrics(대조용) | status,result_id?,player; 확정 시 result |
| `/shifts/{id}/abandon` | from_seq,events[],reason=gave_up 또는 interrupted | status,player,discarded_result |
| `/operations/{key}` (GET) | 인증 계정 + 저장한 key | pending/succeeded/failed, 이전 응답 또는 미확인 안내 |

prepare는 예약/설정 고정 단계. 카운트다운 끝에서 start 확정 후 GO; 시작 응답이 모호하면 같은 요청을 조회한다. 활성 중 gear/회복/새 판/거래는 SHIFT_LOCKED. 종료 미확정도 동일하다. 랭킹만 지연되면 다음 판을 허용한다.

## 3. 메인게임 전송 계약

클라이언트가 판정 자연 시간·좌표/스위치 등의 행동을 일련번호로 기록하되 서버가 동일 규칙으로 재검산한다. 프레임마다 HTTP 요청하지 않는다. 상세 저장 주기는 [저장 및 복구](SAVE_AND_RECOVERY.md).

```json
{
 "from_seq":0,
 "events":[
   {"seq":1,"elapsed_ms":1200,"type":"sorting_drop","item_ids":["s1","s2"],"target":"fruit","path":[[12,50],[35,50],[52,60]]},
   {"seq":2,"elapsed_ms":1900,"type":"pause"},
   {"seq":3,"elapsed_ms":1900,"type":"resume"}
 ],
 "client_checkpoint":{"phase":"sorting","health_u":747000,"delivered":2,"misses":0}
}
```

- 이벤트: sorting_drop(item_ids, path, target), cancel_selection(선택 해제/디버그 필요 시), switch_toggle, outbound_judgement(box_id, switch 상태·시간), pause/resume. 분류→출고 전환은 별도 이벤트 없이 40번째 물건을 실은 `sorting_drop`에서 서버가 처리한다. 서버는 배치/아이템 ID/종류·경로/경과시간·노선 스케줄·한도·판정 결과·종료 여부를 규칙 버전으로 검증한다. 공급/황금/입고는 seed 기반 결정론적 규칙이며 보상 집계는 서버가 계산한다.
- checkpoint 요약은 대조용. 중복 seq는 무효화 대신 기존 결과 반환, 누락/다른 내용은 409 또는 INVALID_EVENT. ACK 이후 로컬 기록을 정리한다.
- 종료 예시: end_reason = time_limit / exhausted / alcohol / gave_up / interrupted. gave_up/interrupted는 abandon, 정상 종료는 finish. 종료 입력 이후 추가 이벤트 거절.

정산 확정 data 예시(100개 통합 시험값 p46):

```json
{
 "status":"settled",
 "result":{
   "id":"r_01","shift_id":"s_01","rule_version":"trial-2026-12-20","end_reason":"time_limit",
   "goal_reached":true,"base_count":80,"overtime_count":20,"delivered":100,"misses":1,
   "max_bundle":6,"hp_before_u":1000000,"hp_after_u":875000,"hp_used_u":125000,
   "first_40":{"elapsed_ms":39500,"hp_used_u":46000,"misses":0},
   "wages":{"base_krw":80000,"goal_krw":20000,"overtime_krw":30000,"bundle_krw":10000,"streak_krw":4000,"golden_krw":0,"penalty_krw":2000,"total_krw":142000,"balance_before_krw":32000,"balance_after_krw":174000},
   "promotion":{"old_level":3,"new_level":4,"new_photo_ids":["4A","4B","4C"]},
   "new_best_categories":[],
   "ended_at":"2026-12-22T01:12:00Z"
 },
 "ranking_status":"pending",
 "allowed_actions":["briefing","pantry","ranking","lobby"]
}
```

정산 응답에는 앞서 정의한 player 전체를 함께 제공한다. 비확정 상태에서는 result를 null 또는 검토용 임시 통계로 반환하되 급여·순위 확정 표시 금지. 상기 예시의 수량/체력/승급은 계약 설명용, 실제 값은 서버가 근무 기록에서 계산한다.

## 4. 엔진 이관 순서

1. MockApi 인터페이스를 유지할 adapter를 정의하고 화면 단위 DTO/health int 변환을 테스트.
2. bootstrap/auth/player 및 카탈로그, 구매/광고 영수증.
3. prepare/start/checkpoint/finish/abandon, 결과 조회와 앱 종료 복구.
4. ranking/growth 실적, 서버 revision 및 ranking_status 갱신.

## 5. 시험 구현의 계약 확장

- 현재 규칙 `trial-api-2026-12-27`([규칙·로직 결정](../../doc_for_ai/DECISIONS.md))과 이전 `trial-api-2026-12-24-3`, `trial-api-2026-12-24-2`, `trial-api-2026-12-24`, `trial-api-2026-12-22`를 함께 지원한다. 근무는 시작 때의 `rule_version`으로 끝까지 판정하며 `shift.stamina_cost{sorting_base_u,sorting_item_u,outbound_u,mistake_u}`가 그 버전의 장비 적용 전 비용이다.
- 무료 물은 하루 3회 10→4→1.6%p이며 30%를 넘지 않는다. 성공할 때만 1회 차감하고 초기화는 시험값 KST 자정이다. 소진 시 `WATER_LIMIT`. 물 3회를 다 쓰고, 가장 싼 간식도 살 수 없고, 휴식 광고도 남지 않았으면 하루 한 번 30%까지 채운다. 이때 `/pantry`의 `water.emergency_available`이 true이고 구매 응답의 `emergency`가 true다.
- `shift.drop_timing{return_ms,per_item_ms}`는 분류 속도 하한이며 이전 버전에서는 null이다. `sorting_drop.elapsed_ms`가 `checkpoint.drop_ready_ms + per_item_ms × 물건 수`보다 이르면 묶음 전체를 `422 TOO_FAST`로 거부하고 상태를 바꾸지 않는다.
- 단독 분류/출고(30초)와 통합 근무(120초, 분류 40+출고 40)를 판정하며 장비 시간은 한 번만 더한다. 통합 shift에는 `sorting_boards[2][20]`와 `outbound_plan[{id,route,offset_ms}]`가 추가된다. 출고 단계의 `box_schedule[].junction_ms = checkpoint.outbound_started_ms + offset_ms`이고 분류 중에는 빈 배열이다. 시작 스위치는 `checkpoint.switch_route`(첫 상자 방향)다. 광고는 광고 단위 ID가 없으면 `AD_NOT_CONFIGURED`로 잠근다. Lv.6은 누적 2,500개와 한 판 110개 이상·오분류 5회 이하(통합 근무, 보류 기록 제외)를 모두 채워야 한다.
- `shift.belt{min_gap_ms,rush_every,rush_gaps_ms}`가 있으면 가속·폭주 규칙을 쓴다(이전 버전은 null). 이때 `outbound_plan[{id,route,golden,rush,gap_ms,offset_ms}]`를 출고 단독 근무에도 내려준다. `offset_ms`는 가속하지 않을 때의 시각이다. `checkpoint.belt{clock_ms,remaining_ms,boost}`와 `box_schedule`은 아직 판정하지 않은 상자만 담는다. 첫 상자의 시각은 현재 가속 상태를, 그 뒤는 기본 속도를 기준으로 한다. 이벤트는 `boost_start`, `boost_end`이며 `pause`는 가속을 끝낸다. 시각이 다른 판정은 `INVALID_EVENT`다.
- 통합 근무의 `sorting_boards[][]`에는 `golden`이 있고 배치는 직급에 따라 다르다.
- 시작한 지 24시간이 지난 근무는 `abandoned`로 조회되고 제출은 `SHIFT_STATE`다. 준비한 뒤 5분 안에 시작하지 않은 근무는 다음 준비를 막지 않는다.
- 첫 40개를 10초 안에 끝낸 판은 `ranking_status:"held"`다. 급여와 누적은 인정하고 랭킹·도전·성장 목표에서 뺀다. 분류왕과 체력왕은 통합 근무만 기록한다.
- Google 연결은 `GOOGLE_CLIENT_ID`를 설정하기 전에는 `AUTH_PROVIDER_UNAVAILABLE`이다(`bootstrap.features.google_login`). 서버는 ID 토큰의 서명·발급자·대상·만료를 확인하고 계정 번호의 해시만 저장한다. 연결된 적이 없는 Google 계정으로 복원하면 `404 ACCOUNT_NOT_LINKED`이며 새 계정을 만들지 않는다.
- 시험 게스트 로그인은 `provider:"guest"`, 보안 저장소의 32바이트 CSPRNG base64url `credential`, 원격 시험 초대키 `invite`, UUID 헤더를 쓴다. 성공 응답의 `session.access_token`을 Bearer 토큰으로 사용한다.
- 이벤트는 1~48개 배치이며 `from_seq`와 순차 seq를 확인한다. 분류 시험 `path`는 5열×4행의 **격자 셀 좌표 [x,y]** 순서(건너뛰기 불가), 서버가 현재 board에서 물품 ID·동일 종류·연결을 검증한다. 출고 시험은 server config의 box_schedule과 중립 `dock_01/dock_02` 판정. `switch_toggle` 뒤 정확한 junction_ms에서 `outbound_judgement`를 제출한다. 황금 물건은 통합 근무마다 3개다.
- 종료 이유는 서버가 체력·술·시계에서 확인한다. time_limit은 클라이언트 `client_metrics.elapsed_ms`가 고정 제한시간과 같고 서버 경과시간도 충족해야 한다. 출고는 마감 전 모든 상자 판정을 제출한다. 지급 근거는 서버 계산이며 클라이언트 급여·총량 보고는 사용하지 않는다.
- 동일 성공 요청 키는 D1 영수증에서 응답 복구. 검증 실패는 상태 변경 전에 오류로 반환한다. 새 의미의 요청은 새 UUID를 사용한다. 동시 상태 변경은 revision guard로 트랜잭션 전체가 실패한다.
- 오프라인 부정행위 방지 수준은 실제 기록을 본 뒤 강화한다.

## 6. AdMob 보상형 광고

| 종류(`kind`) | 위치 | 보상 | 횟수 |
|---|---|---|---|
| `rest` | #2-4 휴식 | 체력 +10%p 또는 +30%p, 최대 100% | 하루 5회 |
| `shift_bonus` | #6 결과 | ₩10,000, 급여와 별도 | 하루 3회, 근무당 1회 |

- 순서: 요청 → 응답의 `custom_data`를 광고에 설정 → 시청 → Google이 `GET /v1/ads/admob/callback` 호출 → 앱이 `/ads/claim` 호출. 보상은 `/ads/claim`에서만 지급한다.
- 서버는 Google 공개키로 ECDSA 서명을 검증하고, 서명된 `ad_unit`이 해당 종류의 광고 단위인지, `custom_data`가 대기 중인 요청인지 확인한다. 앱이 보낸 시청 완료 주장과 `reward_amount`는 쓰지 않는다.
- 확인 전 `/ads/claim`은 `409 AD_PENDING`(재시도 가능)이다. 그 외 `AD_LIMIT`, `AD_ALREADY_USED`, `AD_NOT_VERIFIED`, `FULL_HEALTH`.
- 요청은 24시간 동안 유효하다. 자정을 넘겨도 요청한 날의 횟수로 지급한다. 확인됐지만 받지 않은 보상은 `/lobby`의 `unclaimed_ad_rewards`에 남는다.
- 보너스는 원장에 `ad_bonus`로 기록하며 급여 결과와 랭킹에 넣지 않는다.
- 콜백은 정상 서명이면 대상이 없어도 200, 서명 오류는 403, 키 조회 실패는 503이다.
- 설정: `ADMOB_REST_UNITS`, `ADMOB_BONUS_UNITS`에 광고 단위의 **숫자 ID**(`/` 뒤)를 넣는다. Android와 iOS는 쉼표로 나눈다.
