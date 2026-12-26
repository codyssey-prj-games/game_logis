# 물류왕 · API / 저장 / DB 한눈에 보기

> **개발 계약 v1 초안 · 2026-12-24**  
> Cloudflare Free 배포 완료 · 원격 API 28개(조회 12, 변경 16) · 원격 D1 게임 테이블 24개 · 저장·재로그인 검증 통과
>
> v2.11 시험값·물 하루 3회는 원격 배포·검증 완료(2026-12-24)
>
> 시험 주소 `https://logis-api-trial.smong2.workers.dev/v1` · [상태 확인](https://logis-api-trial.smong2.workers.dev/health) · [초기 데이터](https://logis-api-trial.smong2.workers.dev/v1/bootstrap)

**[엔진·API 역할 설명서](ENGINE_API_ROLES.md)** · **[엔진 AI 연동 가이드](ENGINE_INTEGRATION.md)** · [그래픽 요약 열기](https://codyssey-prj-games.github.io/game_logis/api/docs/overview.html) · [프로젝트 현황](../../README.md) · [무료 운영·실행 가이드](../README.md) · [API 전체 계약](API_CONTRACT.md) · [저장 전체 규칙](SAVE_AND_RECOVERY.md) · [DB 전체 스키마](DATA_MODEL.md)

## 1. API는 어떤 화면에서 쓰는가?

**GET**은 페이지 진입 정보 조회, **POST**는 버튼 조작과 상태 변경, 정산을 요청한다. 모든 경로 앞에는 `/v1`을 사용한다.

### 페이지 진입 API · GET 11개

| 화면/상황 | API | 주요 기능 및 반환 필드 |
|---|---|---|
| #1 인트로 | `/bootstrap` | 버전/로그인 상태, 사용자, 미확정 거래·근무. `app, session, player, rule_version, catalog_version, active_shift, pending_operations` |
| #2 로비 | `/lobby` | 이름·사번·레벨·체력·잔고, 출격 가능 여부. `player, actions, last_result, active_shift` |
| #2-1 사원증 | `/badge` | 프로필·사진 해금, 승급 남은 물량, 다운로드 QR. `player, photos, promotion, download_url` |
| #2-2 락커룸 | `/locker` | 전체 장비, 소유·착용·구매 가능·효과. `items, owned_ids, slot_limit, effects, player` |
| #2-3 브리핑 | `/briefing` | 모드, 근무 목표·시간, 장비 효과, 대사. `offer, boss, can_start, blocked_reason, player` |
| #2-4 탕비실 | `/pantry` | 간식·가격·실제 회복량, 필터, 물·광고 남은 횟수. `products, filters, water, rest, player, pending_operations` |
| #2-5 랭킹 | `/rankings` | 분야/기간, TOP3, 순위/내 순위. `category, period, top3, rows, my_rank, next_cursor, update_status` |
| #3 물류대통 | `/growth` | 성장 갈래별 최고 기록과 단계·다음 승급. `branches, promotion, policy_status, player` |
| #4·#5 메인게임 | `/shifts/{id}` | 근무 상태, 모드/단계, 규칙 버전, 배치 seed, 속성, 목표/제한, 승인 seq, checkpoint. `shift, player` |
| #6 결과 | `/shifts/{id}/result` | 완료/잔업·체력·급여 상세, 승급, 랭킹 반영. `status, result, player, ranking_status, allowed_actions` |
| 거래·시작·정산 복구 | `/operations/{key}` | 기존 요청 확인. `status, 저장된 기존 응답` |

- 화면 최초 진입, 변경 성공, 필요 시 앱 복귀에 호출한다. 랭킹은 분야/기간 변경 시 추가 호출하며 목록 페이지네이션을 지원한다.
- 일시정지 화면은 동일 실행 내 로컬 상태를 이용한다. 멈춤·이어하기에서 매번 페이지 진입 API를 호출하지 않으며 필요 시 체크포인트를 전송한다.

### 사용자 행동 API · POST 14개

| 화면/버튼 | API | 주요 요청 → 반환 |
|---|---|---|
| #1 로그인 | `/auth/session` | guest credential, platform, 원격 invite → session.access_token, player, registration_required |
| #1 이름 등록 | `/players/register` | name → player |
| #2-1 프로필 수정 | `/players/profile` | revision, name 또는 photo_id → player |
| #2-2 장비 구매 | `/gear/purchases` | revision, item_id → operation_id, spent_krw, player |
| #2-2 장비 장착/해제 | `/gear/equipment` | revision, equipped_ids → effects, player |
| #2-4 간식 구매 | `/pantry/purchases` | revision, product_id → before_hp_u, after_hp_u, spent_krw, alcohol, water_remaining, player |
| #2-4 휴식 광고 요청 | `/rest/requests` | revision, selected_reward_hp_u → claim_id, status |
| #2-4 휴식 광고 보상 | `/rest/claim` | claim_id → player, before/after, remaining |
| #6 결과 보너스 광고 요청 | `/shifts/{id}/bonus` | revision → claim_id, custom_data, reward |
| #6·#2 광고 보상 받기(공통) | `/ads/claim` | claim_id → player, reward_krw, remaining |
| #2-3 준비 | `/shifts/prepare` | offer_id, revision → shift_id, config, prepared |
| #2-3 카운트다운 끝 | `/shifts/{id}/start` | 준비 식별값, revision → active, started_at, player, checkpoint |
| #2-3 준비 취소 | `/shifts/{id}/cancel` | reason → cancelled, player |
| #4·#5 근무/정지/전환 | `/shifts/{id}/checkpoints` | from_seq, events[], client_checkpoint → accepted_seq, checkpoint, player |
| #4·#5 종료 → #6 | `/shifts/{id}/finish` | 최근 events[], end_reason, client_metrics → result/status, player |
| 공용 정지/재실행 중단 | `/shifts/{id}/abandon` | events[], reason(gave_up/interrupted) → status, player, discarded_result |

### 핵심 데이터 묶음

| 이름 | 대표 필드 | 화면 공통 용도 |
|---|---|---|
| player | id, employee_no, name, level, rank, health_u, balance_krw, photo_id, equipped_ids, cumulative_delivered, completed_shifts, alcohol_pending, revision | 로비·사원증·장비·탕비실·결과의 단일 사용자 상태 |
| offer | offer_id, rule_version, mode, goal, phase_targets, total_time_ms, bundle_limit, expires_at | 브리핑, 실제 근무 준비 |
| shift | shift_id, status, mode, phase, seed, rule_version, limits, initial_hp_u, accepted_seq, checkpoint | 메인게임·일시정지·복구 |
| events | seq, elapsed_ms, type, item_ids/box_id, target/path/switch | 서버 판정 검증 및 중복 방지 |
| result | id, shift_id, delivered, base_count, overtime_count, misses, hp_used_u, first_40, wages, promotion, ended_at | 최종 정산·성장·랭킹 |

공통 단위는 원(정수), ms(정수), 체력 0.0001%p(정수), UTC 타임스탬프다. 예: health_u 750000 = 75%. 모든 변경 요청은 같은 요청의 멱등 key와 최신 revision/seq를 보낸다. 무응답 때는 같은 key를 조회한다. 서버의 최신 player를 적용한다.

현재 API는 단독 30초 근무, 통합 120초 근무와 중립 도크 01/02를 판정한다. 광고는 AdMob 보상형 두 종류(휴식, 결과 보너스)가 배포됐고 AdMob 콘솔의 확인 신호를 통과했다. 앱 연결 후 지급 확인이 남았다. Google은 `GET /ads/admob/callback`으로 시청 완료를 알린다. 노선 개선안 L20이 승인되면 기존 route/target의 ID, 도크 개수 및 판정 이벤트를 규칙 버전에 반영해야 한다. 현재 계약 경로와 화면 매핑은 유지하는 것을 기본안으로 한다.

## 2. 저장은 어디서, 언제 하는가?

```mermaid
flowchart LR
 O["준비·시작"] --> P["플레이<br/>분류→출고"]
 P --> Q["종료 데이터<br/>기기 저장"]
 Q --> R["서버 확정 정산"]
 R --> S["결과·성장·랭킹"]
 P --> L["로컬 행동 로그"]
 L -->|배치 전송| K["D1 체크포인트"]
 K --> R
 classDef local fill:#dceefe,stroke:#4183b5,color:#123c5b
 classDef server fill:#dff4e8,stroke:#27875e,color:#174b33
 class L,Q local
 class K,R,S server
```

### 로컬 vs DB 서버 저장 단위

| 로컬 기기 | DB 서버(D1) |
|---|---|
| 소리·진동 등 기기 설정, 보안 토큰·사용자 캐시 | 실제 계정·사번·인증·레벨·잔고·체력·장비 소유/착용·술 예약 |
| 진행 중 근무 ID·고정 config·현재 선택/배치·타이머·판정 로그·체크포인트 | 근무 상태, 규칙 버전·seed·시작 정보, 서버가 검증한 이벤트·seq·진행 체크포인트 |
| 미전송 행동, 거래/정산 key, 종료 결과 요청 내용 | 구매/광고·체력·지급 원장, 확정 결과, 누적 실적, 성장·랭킹 |

### 플레이 흐름별 저장 시점

| 시점 | 로컬 기기 | DB 서버 |
|---|---|---|
| 로그인·로비 진입 | 사용자 최신 캐시, 설정, 보안 토큰 | 계정/미확정 상태 조회, 게스트 인증 시 계정 생성, 등록 시 닉네임 확정 |
| 간식·장비·광고 | 요청 key 선저장, 성공 응답 캐시 | 성공 거래마다 체력·잔고·장비·영수증 함께 확정 |
| 브리핑 준비 | offer, shift_id, config | 근무 예약, 체력·술 미소모 |
| 카운트다운 종료 | start key 선저장 | 시작 시간, 활성 상태, 술 예약 1회 소비 |
| 메인게임 판정마다 | 정상/오분류 이벤트를 즉시 영속 저장. 애니메이션·드래그 중 임시 선택은 메모리 | 일괄 검증·체크포인트. 제안 주기 5초 또는 판정 10건 |
| 분류→출고, 일시정지·백그라운드 | 진행 상태·이벤트 즉시 저장 시도 | 최근 이벤트 진행 저장 및 확인 응답(연결 가능 시) |
| 게임 종료/포기 | 종료 결과 요청과 key 먼저 저장 | 정상 종료는 shift_id당 1회 정산·지급·성장 확정. 포기는 해당 급여/기록 제외 및 사용 HP/술 보존 |
| 오프라인/응답 유실 | 미전송 로그·종료 요청 유지 | 연결 재개 시 같은 ID·key로 검증 및 정산 조회 |
| 앱 완전 종료 후 실행 | 이미 종료한 결과 있으면 복구, 미완료 판은 이어하지 않음 | 상태 확인 후 완료 결과 반환 또는 중단 처리 |
| 서버 정산 후 | 최신 player 적용, 전송 확인 로그 정리 | 영구 결과·원장 유지, 랭킹 재집계 |

미확정인 경제 상태에서는 새 판과 구매·회복 요청을 잠근다. 랭킹만 지연되면 확정된 경제 상태로 다음 판을 허용한다. `shift_id`는 한 판, `operation key`는 한 거래, `seq`는 한 행동의 중복 방지 기준이다.

## 3. D1 DB 테이블 목록 (24개)

| 구분 | 테이블 | 역할 · 대표 필드 |
|---|---|---|
| 계정 | `players` | 이름/사번·레벨·잔고·체력·누적·revision |
| 계정 | `identities` | 로그인 서비스 계정 식별자와 player 연결 |
| 계정 | `sessions` | 세션 토큰 해시/만료/폐기 |
| 게임 기준 | `rule_versions` | 목표·제한시간·판정·정산·승급 설정의 버전 |
| 게임 기준 | `gear_catalog` | 장비 카탈로그 54종, 가격·효과·asset_id |
| 게임 기준 | `snack_catalog` | 판매 간식 20종, 가격·회복·술 여부 |
| 게임 기준 | `photo_catalog` | 프로필 사진 18종, 해금 레벨 |
| 장비 | `player_gear` | 계정 소유 장비·획득 경로 |
| 장비 | `equipped_gear` | 현재 장착 목록 |
| 거래 | `operations` | 요청 key·상태·결과, 재요청 중복 처리 |
| 거래 | `wallet_ledger` | 모든 잔고 증감 원장 |
| 거래 | `health_ledger` | 체력 증감과 출처·전후 값 |
| 거래 | `gear_purchases` | 유료 장비 구매·환불 이력, 구매왕 집계 원천 |
| 광고 | `ad_claims` | 광고 종류·검증 요청·공급자 이벤트 ID·확인/지급 시각 |
| 광고 | `ad_daily_usage` | 계정별 당일 광고 사용 횟수 |
| 회복 | `water_daily_usage` | 계정별 당일 무료 물 횟수 |
| 메인게임 | `shifts` | 근무 ID, 상태, 고정 config, 승인 seq, checkpoint |
| 메인게임 | `shift_events` | 판정·입력 행동 로그, shift_id+seq |
| 메인게임 | `shift_credits` | 물품 ID당 운반 인정/중복 지급 방지 |
| 메인게임 | `shift_results` | 기본·잔업·급여·체력·종료 사유, 한 판에 1개 |
| 랭킹 | `ranking_best` | 분야·기간별 개인 최고·등수 집계 기준 |
| 랭킹 | `ranking_jobs` | 정산 후 순위 업데이트 및 재시도 |
| 성장 | `growth_progress` | 현재 미사용. `/growth`가 정산 기록에서 계산 |
| 운영 | `app_config` | 최소 빌드·다운로드 URL·운영 기능 토글 |

### 핵심 관계

```mermaid
flowchart LR
 U["players"] --> G["player_gear / equipped_gear"]
 U --> O["operations"]
 O --> W["wallet_ledger / health_ledger"]
 U --> M["shifts"]
 V["rule_versions"] --> M
 M --> E["shift_events / shift_credits"]
 M --> R["shift_results (1판 1행)"]
 R --> W
 R --> P["growth_progress / ranking_best"]
```

Cloudflare Worker `logis-api-trial`가 인증·검증·응답을 처리하며 D1 `logis-db`가 최종 확정값을 저장한다. 정산 결과, 지급 원장, 누적 성장 갱신은 한 트랜잭션에 연결한다.

**문서 상세** · [API 요청/응답](API_CONTRACT.md) · [한 판의 저장 및 복구](SAVE_AND_RECOVERY.md) · [DB 제약·인덱스·인프라](DATA_MODEL.md)
