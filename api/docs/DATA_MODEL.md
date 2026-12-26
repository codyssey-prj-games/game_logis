# Cloudflare DB 및 API 서버 설계 v1 초안

Cloudflare Workers(TypeScript) + D1(SQLite)을 Free 요금제에 시험 배포했다. APAC의 `logis-db`에 게임 테이블 24개와 시험 데이터를 적용하고 저장·복구를 검증했다. 모바일 Godot의 HTTPS 연결은 다음 단계다.

```mermaid
flowchart LR
    E["Godot 엔진<br/>로컬 이벤트 및 outbox"] -->|HTTPS JSON| W["Cloudflare Worker<br/>인증·API·게임 검증"]
    W -->|D1 binding| D[(D1<br/>계정·재화·근무·정산)]
    W --> R["정산 후 랭킹 집계"]
    R --> D
```

D1은 계정·게임 데이터의 관계와 고유 제약, 조회 및 SQL 트랜잭션을 제공한다. Worker binding으로 직접 호출한다. 실시간 60fps 로직은 엔진에서 처리하고 서버에는 이벤트 배치 및 정산 요청을 전송한다. Durable Objects는 동시 플레이/실시간 상태 조정이 필요하거나 D1 경합 병목이 측정될 때 계정 단위 도입을 고려한다. 동일 경제 상태를 D1과 DO에 이중 기록하지 않는다.

## 1. D1 논리 스키마

PK/UK=고유 키, FK=외래키, JSON=버전이 지정된 구조 텍스트. 별도 부여된 player_id로 모든 개인 데이터를 소유권 검증한다.

| 테이블 | 핵심 컬럼/제약 | 용도 |
|---|---|---|
| players | player_id PK, employee_no UK, nickname_norm UK, nickname, level 1~6, health_u 0~1e6, balance_krw ≥0, photo_id, cumulative_delivered, completed_shifts, alcohol_pending, revision, created_at | 확정 계정 스냅샷 |
| identities / sessions | provider+subject UK, player_id FK; session_id PK, token_hash UK, player_id, expires_at, revoked_at | 인증·복원, 기기 식별과 계정 분리 |
| rule_versions | rule_version PK, status(trial/approved/retired), config_json, published_at | 목표·시간·HP/급여 산식, 단계별 공급, 승급·랭킹 정책, 해시 |
| gear_catalog | rule_version+gear_id PK, category, name, price_krw NULL, effect_type, effect_value NULL, unlock_level NULL, enabled, asset_id | 54종; 미정은 판매/효과 비활성 |
| snack_catalog | rule_version+product_id PK, group, price_krw, recovery_hp_u, water, alcohol, enabled, asset_id | 20종, 추가 30종 제안 비활성 |
| photo_catalog | photo_id PK, required_level, asset_id, enabled | 18종, 프로필 꾸미기 |
| player_gear | player_id+gear_id PK, acquired_source, acquired_at, acquisition_operation_id | 소유권. 장비 구매 이력 별도 |
| equipped_gear | player_id+gear_id PK/FK(player_gear), equipped_at | 장갑 하나, H/F/G/S 각 하나, 복수 도구·전체 2/3/4 한도(서버 검증) |
| operations | player_id+key PK, type, request_hash, status, result_json, created_at, completed_at | 멱등 거래 영수증, 늦은 응답 복구 |
| wallet_ledger | entry_id PK, player_id, source_operation_id, source_type, delta_krw, balance_after_krw, created_at; UK(player_id,source_operation_id,source_type) | 구매·지급·환불 원장 |
| health_ledger | entry_id PK, player_id, source_type, source_id, before_u, delta_u, after_u, created_at; UK(player_id,source_type,source_id) | 회복·근무 체크포인트 체력 변화 증거 |
| gear_purchases | purchase_id PK, player_id, gear_id, operation_id UK, price_krw, purchased_at, refunded_at NULL | 구매왕 유효 구매, 환불 및 중복 제외 |
| ad_claims / ad_daily_usage | claim_id PK, provider_event_id UK, player_id, kind(rest/shift_bonus), shift_id NULL, selected_gain_u, reward_krw, status, verified_at, claimed_at; player_id+day_kst PK, used_count CHECK 0~5 | 광고 검증, 일일 횟수 |
| water_daily_usage | player_id+day_kst PK, used_count CHECK 0~3 | 무료 물 일일 횟수. 성공한 구매와 같은 transaction에서 증가 |
| shifts | shift_id PK, player_id FK, mode, status, rule_version FK, config_json, seed, initial_hp_u, alcohol_active, started_at, ended_at, terminal_reason, accepted_seq, checkpoint_json, checkpoint_revision, last_ack_at | 한 판 ID, 상태 및 고정 config. partial UK(player_id) WHERE status IN ('prepared','active','settling','giving_up')로 1개 미확정 판 |
| shift_events | shift_id+seq PK, event_hash, type, elapsed_ms, payload_json, created_at | 행동 중복 방지와 replay. 체크포인트 이후 구간 저장/감사 |
| shift_credits | shift_id+credit_id PK, stage, item_id, credited_at_seq, credit_kind | 승인된 운반 인정 ID 중복 금지(L01 결정 후 정의) |
| shift_results | result_id PK, shift_id UK/FK, player_id, ended_at, rule_version, reason, goal_reached, delivered, sorting_count, outbound_count, base_count, overtime_count, misses, max_bundle, golden_count, bundle_bonus_count, streak_awards, first40_ms NULL, first40_hp_u NULL, first40_misses NULL, health_before_u, health_after_u, hp_used_u, wage_detail_json, total_krw, ranking_status | 정상 정산 불변 결과, 1회 반영 |
| ranking_best | category+period+period_key+player_id PK, source_result_id NULL, metric_value, sort_metric, misses, achieved_at | 개인 최고 및 집계. 작은 값/큰 값 방향을 sort_metric으로 정규화 |
| ranking_jobs | result_id PK, status, attempts, last_error, next_retry_at | 동일 결과를 재집계해도 중복 없음 |
| growth_progress | player_id+goal_id PK, progress_value, achieved_at NULL | 성장 노드 진행도. 현재는 쓰지 않고 `/growth`가 정산 기록에서 계산한다 |
| emergency_water | player_id+day_kst PK, used_at | 하루 한 번의 비상 급수 |
| app_config | key PK, value_json, revision | 최소 빌드, 다운로드 URL, 운영 기능 토글 |

기본 지급/무료 획득/취소/환불과 단순 장비 보유는 구매왕에서 제외. 근무 정산에 성공한 정상 종료만 성장, 4종 근무 랭킹 기록 생성. 지연된 랭킹은 서버가 보관한 종료 UTC로 KST 주간분류한다(오프라인 시간 검증 정책 L15). 별도 XP 테이블은 기획에서 XP를 제외하므로 생성하지 않는다.

## 2. 트랜잭션 및 인덱스

- 잔고·체력·소유·착용·광고·근무 상태는 조회 후 덮어쓰는 대신 DB 조건부 UPDATE(revision/상태/잔고)와 고유 제약으로 경쟁을 막는다. D1 batch를 사용해 검증한 상태의 변경·원장·영수증을 하나의 트랜잭션으로 함께 반영한다.
- 조건부 UPDATE가 0건인 것 자체는 SQL 오류가 아니다. 후속 지급/변경도 같은 성공 guard에 연결하고 만족하지 않으면 constraint/trigger로 전체 batch 중단하는 구조를 테스트한다. transaction 외부의 읽기→쓰기 사이의 경쟁을 전제로 설계한다.
- 정산 단일 트랜잭션: shift event/검증 기준 확인 → 유일 shift_result 삽입 → HP(동일 checkpoint 이후 delta)·잔고·성장·완료 횟수 갱신 → 원장/영수증 → settled 전환/랭킹 job 등록. 같은 shift_id의 다음 요청에는 기존 결과 반환.
- 주 인덱스: shifts(player_id,status), shift_events(shift_id,seq), shift_results(player_id,ended_at), gear_purchases(player_id,gear_id,refunded_at), ranking_best(category,period,period_key,sort_metric,misses,achieved_at,player_id), ranking_jobs(status,next_retry_at).
- 서버 검증이 필요한 비동기 광고/랭킹은 검증 결과를 영속화한 후 대상 D1 변경을 처리한다. 광고 콜백 중복은 provider_event_id, 근무 지급은 shift_id, 일반 변경은 operation key로 방어한다.

## 3. Cloudflare 배치 계획

| 환경/리소스(제안명) | 내용 |
|---|---|
| local / staging / production | 별개 환경·데이터·토큰, 테스트 값은 staging에서만 사용 |
| Workers `logis-api-trial` | 인증, route, 카탈로그/페이지 데이터, 경제 검증, 근무 replay·결과 |
| D1 `logis-db` | versioned migrations, seed(시험/승인 분리), `DB` binding |
| Cron(후속) | ranking_jobs 재시도, 미해결 shift 감시 및 보존 정책. 급여 임의 지급 금지 |
| R2/DO(후속 검토) | R2는 대용량 감사 로그/원격 에셋 필요 시, DO는 계정별 고경합·실시간 조정 필요가 확인되면 도입 |

작업 순서: Wrangler 로컬 Worker/D1 → migrations 및 제약 테스트 → 인증·페이지 Mock 교체 → 거래 트랜잭션 → 실제 근무 정산·복구 → 랭킹·부하/동시성 검증 → staging Cloudflare 리소스 → 엔진 연결·기기 테스트 → 생산 배포 승인.

D1의 primary 기반 조회를 우선 사용한다. 읽기 복제 도입 시 D1 Sessions와 bookmark로 연속 조회에서 최신 확정값이 뒤로 가지 않게 한다. 큰 이벤트 배치·쿼리는 제한 및 비용을 측정해 분할한다.

공식 기술 자료(2026-12-22 확인):

- [D1 Worker binding·batch](https://developers.cloudflare.com/d1/worker-api/d1-database/)
- [D1 사용 제한](https://developers.cloudflare.com/d1/platform/limits/)
- [D1 읽기 복제와 Sessions](https://developers.cloudflare.com/d1/best-practices/read-replication/)
- [Durable Objects SQLite 저장](https://developers.cloudflare.com/durable-objects/api/sqlite-storage-api/)

## 4. 시험 구현 반영

- 실제 migration은 api/migrations/0001_schema.sql, 0002_trial_catalog.sql, 0003_plan_v2_11.sql, 0004_integrated_shift.sql, 0005_drop_timing.sql, 0006_admob_rewards.sql, 0007_decisions.sql. 카탈로그는 규칙 버전별로 추가하고 이전 버전 행을 유지한다. 근무 판정 수치는 src/rules.ts가 기준이다. `operations_revision_guard` 트리거로 player CAS와 동일 영수증 batch를 보호한다.
- 무료 쓰기 절감을 위해 shift_events는 배치당 한 행(from_seq와 종료 seq)이며, 단독 시험은 checkpoint의 배치·상자 순서로 중복 물품을 방지한다. 통합 근무도 배치 ID와 상자 순서로 중복을 막으므로 shift_credits는 아직 쓰지 않는다.
- 현재 trial은 정산에 순위별 개인 최고 upsert를 같은 transaction에 연결한다. 부하나 운영 정책에 따라 ranking_jobs 기반 후속 재시도를 도입할 수 있다.
- 무료 제한·실행: [Cloudflare Free 운영](../README.md).
