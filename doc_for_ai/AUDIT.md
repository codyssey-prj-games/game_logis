# 역할별 정합성 및 진척도

> 아래 진척도·화면별 표는 2026-12-22 점검 기록이다. 이후 엔진이 분류·출고·정지·결과를 Mock으로 구현했다. 최신 현황은 [루트 README](../README.md)와 문서 끝의 날짜별 기록을 따른다.

2026-12-22 · main `2f33852`, 작업 시작 당시 clean. 통합 PDF v2.8(54쪽) 및 HTML, Design README/PNG, engine 실제 씬·스크립트·데이터·Git 이력을 대조했다. 새 런타임 테스트는 미실행(현재 환경에 Godot 실행기 없음). engine/docs/TEST_REPORT.md의 771/771은 12/18 v2.2 기록이며 현 main 검증 수치에 합산하지 않는다.

## 진척도 (근거가 다른 지표)

| 항목 | 현황 |
|---|---|
| 기획 | 12개 큰 화면/화면군의 기본 규칙 존재. 핵심 수치·통합 집계·승급·복구 미결. |
| 디자인 원본 | 12/12 폴더, PNG 600/600(Design 자체 납품 기준). |
| 엔진 이미지 | 460/600(76.7%) 상대 경로+확장자 외 파일명 일치. WebP 변환본의 내용 동일성·런타임 사용까지 의미하지 않는다. |
| 엔진 화면 | 8/12(66.7%) 상위 화면 진입점 존재. 4/12 미구현(출고·분류·정지·결과). |
| 메인게임 | 0/4 작업장/정지/정산 씬, 브리핑 모의 시작까지만 구현. 전체 근무 E2E 0건. |
| 서버 | 2026-12-22 API 역할이 Workers+D1 시험 API 25개 경로 및 게임 테이블 23개를 Cloudflare Free에 배포하고 원격 저장 검증 완료. [실행·무료 운영](../api/README.md). 엔진 HTTP 이관·통합 근무/실광고 정책 대기. |

화면 동일 가중치의 8/12는 개발량 비율의 상한 성격이다. 메인게임과 엔진·서버 연동이 남아 있어 출시 진척률을 단일 %로 평가할 수 없다.

## 화면별 추적 (Plan 번호와 Design → Engine)

| 화면/기획 근거 | Design PNG → Engine 동명 WebP | 엔진 구현 및 차이 | 다음 담당 |
|---|---:|---|---|
| #1 TITLE-01 v1.9 p7,37 | 22→22 | 로딩/6컷/4·5초/이름 Mock, 실제 버전·업데이트·계정 없음. `main.gd,title.gd,loading_gate.gd` | API/엔진 |
| #2 LOBBY-02 v1.10 p8,35–36 | 37→37 | 진입·30%·포즈·설정 Mock, 실제 결과 ID(P02) 미연결, 개발 체력 토글. `lobby.gd,app_state.gd` | API/엔진 |
| #2-1 BADGE v1.10 p9,34,38 | 55→55 | 사진 선택·이름·QR Mock. 승급 남은 수량 대신 시험 목표값, 서버 사번·실적 없음. `badge.gd:_promotion` | API/엔진 |
| #2-2 ITEM v1.6 p10,47–48 | 117→117 | 54종/구매·장착·교체·상한 Mock, 시작 보유·가격 미정 처리 확인 필요. `equipment.gd,mock_catalog.gd,mock_api.gd` | 기획/엔진/API |
| #2-3 BRIEF v1.8 p11,41 | 26→26 | 모드 30/30/120초와 시간 추가·카운트다운. 신규 Mock 기본 2회 완료; GO 뒤 연결 예정 문구. `brief.gd:_prepare` | 엔진/API |
| #2-4 PANTRY v1.6 p12,49 | 100→96 | 20종 시험값·토스트·술·휴식 Mock. 새 필터 2개/술 경고 2개 미이관; 필터 동작·3열 태블릿 검증 필요, 구매 토스트에 상품명·지출·잔고 누락. `pantry.gd` | 디자인→엔진/API |
| #2-5 RANK v2.2 p13,39–40 | 60→60 | 5탭/기간·왕관·목록 Mock; 기록은 합성 값. 구매왕은 현재 보유 ID 기반이며 실제 구매 이력이 아님. `ranking.gd,mock_api.gd` | API/엔진 |
| #3 GROWTH v1.5 p14,34 | 47→47 | 노선과 네 단계 표시 구현. 레벨별 고정 예시 진행/승급 기준 상충(Lv.2 다음 목표 80개 vs p34의 100개). `growth.gd` | 기획/API/엔진 |
| #4~4-6 OUTBOUND p15–21 | 51→0 | 기획 탭·갈림길·교대·폭주·연속·잔업은 있음. 최신 탑뷰 직결 디자인, 엔진 씬/판정 미구현. | 기획↔디자인→엔진 |
| #5~5-5 SORT p22–27,42–44 | 52→0 | 8방향/트럭/입고/잔업/전환 기획 있음. 원목 9slice·탑뷰 트럭 AFTER 디자인, 엔진 미구현. | 기획↔디자인→엔진 |
| 공용 SHIFT-11 p51 | 11→0 | 멈춤/재개/포기 규칙·디자인 완료. 실제 근무 연결 없음. | 엔진/API |
| 결과 #6 SHIFT-06/12/13 p46,52–53 | 22→0 | 급여 명세·금빛 FX·정산 지연 시안 납품. 결과 상세 배치/상태별 동선의 기획 동기화 및 엔진 구현 필요. | 기획↔디자인→엔진/API |

## 역할 간 연결 실증과 부족한 항목

- Git `54027e6`→`462ba28`: 입력창 모서리, 락커 12버튼, 랭킹 3FX 수정 17 PNG가 디자인 피드백에서 엔진 변환으로 이어졌다. `engine/docs/DESIGN_FEEDBACK.md`에 근거가 있다.
- Git `38ad890,7fb7fe5,cba9761`: 탕비실/성장/랭킹의 승인 디자인이 Plan에 반영되었다. PDF p12~14와 HTML 화면도 업데이트되어 양방향 전달 사례 확인.
- Git `ed4c97e,2f33852`: 그 이후 Sorting/Outbound/Pause/Result를 Design에서 최종 납품. PDF p15·22의 개념 도식은 새 탑뷰 트럭/원목 작업대를 설명하는 최신 배치 기준이 아니다. Design의 bed_rect, 차량 베이/바퀴 앵커, 9slice, 결과 모달·금빛 FX를 Plan 화면별 최신 시안/버전에 명시하고 HTML에도 반영할 필요가 있다. 기획 동작 자체는 PDF 기준.
- Design README의 원본 600개·완납은 임포트 완료를 의미하지 않는다. 140개 미이관 = Outbound 51 + Sorting 52 + Pause 11 + Result 22 + Pantry 4.
- 이전 문서 표기가 최신 상태를 오인시킨다. Plan/README.MD(20쪽/8화면/간식 4종), engine/docs/SCREEN_FLOW.md(성장 미구현·구 #2-5 팝업), ENGINE API_CONTRACT.md(4상품/구 계약) 및 TEST_REPORT.md를 해당 담당자가 최신 범위로 갱신해야 한다. 현재 코드가 이미 성장/20상품/54장비를 포함한다.
- 엔진 레포의 main.gd 경로 표에는 badge/locker/brief/pantry/ranking/growth만 존재(타이틀·로비는 별도 노드). 실제 서버 호출 스크립트나 근무 구현/테스트는 발견되지 않았다.

## 연결 작업 완료 기준

| 순서 | 작업 | 완료 증거 |
|---|---|---|
| 1 | 기획: GAME_LOGIC P0 결정, 출시/시험 버전 분리 | PDF/HTML 규칙·수치·예외 일치 |
| 2 | 디자인: 최근 변경 사항을 화면 ID와 연계 | 시안, 140개 변환 및 asset_id 매핑, 상태별 검수 |
| 3 | API: 승인 규칙 반영 및 원격 부하 측정 | 로그인·거래·근무 ID·멱등 정산·랭킹 복구 |
| 4 | 엔진: 분류/출고/정지/결과·페이지 로드·복구 | 첫/둘째/통합 근무, 예외 및 실제 서버 연동 E2E |
| 5 | 전 역할: 문서/빌드/테스트 재대조 | 현재 main과 시험 환경·결과·남은 항목 기록 |

## 2026-12-22 · API 배포 인계

- API 담당이 `api/wrangler.jsonc`에 D1 `logis-db`를 연결하고 `logis-api-trial`을 배포했다. `api/tests/integration.mjs`에 원격 초대·재접속 검증을 추가했다. [접속 정보와 증거](../api/README.md).
- 분류 20개·급여 29,000원 1회 지급, 출고 중단과 술 종료, 재로그인 후 2건 복구 확인. 원격 SQL로 잔액·체력 원장 대조 완료. API 계약과 시험 규칙 버전 유지.
- 다음 담당은 엔진이다. [필수 엔진 API 연동 가이드](../api/docs/ENGINE_INTEGRATION.md)의 ①~⑤ 단계와 검증 기준을 따라 네이티브의 게스트 로그인, 기존 페이지, 단독 근무, 체크포인트 및 결과 복구를 연결한다. 기존 Mock API와 서버 필드 차이, 기기별 journal·UUID와 시험 정책을 가이드에 기록했다. 엔진 구현·실기기 검증은 아직 진행 전이다. 초대키는 빌드에 포함하지 않는다. 기획은 L01/L08/L14/L18/L20 결정을 이어간다.

## 2026-12-24 · API v2.11 시험값 및 엔진·API 역할 분리

- 근거: Plan v2.11 p12·15·45·46·49, PM 수치밸런스 작업요청. 규칙 ID L03(출고 비용·간격), L12(물).
- 변경: 규칙 버전 `trial-api-2026-12-24` 추가. `api/src/rules.ts`에서 근무별 버전으로 판정해 진행 중이던 이전 버전 근무의 수치를 유지한다. 출고 성공 0.35%p, 상자 간격 1.35초, 간식 19종 회복량, 물 하루 3회. `api/migrations/0003_plan_v2_11.sql`로 카탈로그와 `water_daily_usage`(게임 테이블 24개) 추가.
- 역할 분리: [공통 작업 기준](WORKING_STANDARD.md#엔진api-역할-분리)에 AI 규칙, [역할 설명서](../api/docs/ENGINE_API_ROLES.md)에 사람용 설명을 둔다.
- 검증: 타입 검사, 규칙 단위 시험 3건, 로컬 Worker+D1 통합 시험 2건 통과. 체력 12%에서 물 세 잔 27.6%, 네 번째 거부, 동시 요청 1건만 성공, 재시도 중복 없음 확인. 간식 가격·회복량 19종 PM 문서와 일치.
- 원격 배포: `logis-db`에 0003 적용, `logis-api-trial` 버전 `98d87978-c6f6-4f2f-ade3-ba0e0384f720`. 원격 통합 시험 2건 통과, 잔액·체력 원장 불일치 0건. 이전 버전 근무 유지는 단위 시험으로만 확인했다.
- 영향: 엔진은 `/pantry`의 `water`, `WATER_LIMIT`, shift의 `stamina_cost`를 사용한다. Mock의 물·간식 수치는 아직 이전 값이다.
- 남은 항목: 통합 근무(API), 가속·폭주 이벤트 계약(엔진·API), 비상 급수(엔진·API), 황금 빈도·초기화 시각(기획).

## 2026-12-24 · API 통합 근무 (엔진 변경 없음)

- 근거: Plan v2.11 p16·25·27·41·43·46·52. 규칙 ID L01, L02, L04.
- 변경: 규칙 버전 `trial-api-2026-12-24-2`, `api/migrations/0004_integrated_shift.sql`. 세 번째 근무부터 120초, 분류 20개씩 2회 → 출고 40 → 출고 잔업 → 정산 1회. 출고 시작 스위치를 첫 상자 방향에 맞춘다(단독 출고 포함). 이전 두 버전의 판정은 그대로다.
- 검증: 규칙 단위 시험 7건, 로컬 통합 시험 2건 통과. p46 급여 예시 ₩150,000, 전환·잔업·첫 40개·체력 0%·술 종료·중복 정산을 확인했다. 120초 시간 마감은 단위 시험으로만 확인했다.
- 원격 배포: `logis-db`에 0004 적용, `logis-api-trial` 버전 `489bfd5b-403e-45de-9a84-1aa75976bd98`. 원격 통합 시험 2건 통과, 잔액·체력 원장 불일치 0건.
- 영향: 엔진은 [연동 가이드의 통합 근무](../api/docs/ENGINE_INTEGRATION.md#통합-근무)를 따라 `sorting_boards`, `outbound_plan`, `outbound_started_ms`를 사용한다.
- 남은 항목: 가속·폭주 이벤트(엔진·API), 황금 빈도(기획), 직급별 배치(API), 플레이 속도 상한 검증(L15).

## 2026-12-24 · README·대시보드 API·로직 재점검 (문서만 변경)

- 근거: `api/src/{game,rules,shift}.ts`, `engine/scripts/{sorting,outbound,mock_api}.gd`, Plan v2.11 p27·40·43·46, 원격 랭킹 조회.
- 변경: `README.md`, `dashboard.html`에 점검 결과 7건(P0 3, P1 4)을 추가하고 해소된 서술을 고쳤다. 상세는 [결정 목록](GAME_LOGIC.md#2026-12-24-api로직-점검에서-추가된-확인-항목).
- 검증: 서버 규칙 코드를 실행해 상자 수와 비정상 속도 기록의 통과를 확인했다. 게임 플레이 측정은 하지 않았다.
- 남은 항목: 비정상 속도 차단(API), 가속·폭주 계약(기획·API·엔진), 출고 목표 여유·황금 빈도·Lv.6 조건(기획).

## 2026-12-24 · API 분류 속도 하한 (엔진 변경 없음)

- 근거: L15, Plan v2.11 p40·43(입고 중 시계 정지). 기획서에 속도 하한 수치는 없어 **시험값**으로 정했다.
- 변경: 규칙 버전 `trial-api-2026-12-24-3`, `api/migrations/0005_drop_timing.sql`. 분류 놓기마다 직전 놓기 뒤 100ms + 물건당 30ms가 필요하며, 어기면 `422 TOO_FAST`다. 첫 놓기와 입고·정지 직후에는 100ms를 요구하지 않는다. 이전 버전 근무에는 적용하지 않는다.
- 검증: 타입 검사, 단위 시험 9건, 로컬 통합 시험 2건 통과. 경계값과 이전 버전 유지를 확인했다. 실제 사람의 조작 속도는 측정하지 않았다.
- 원격 배포: `logis-db`에 0005 적용, `logis-api-trial` 버전 `f07b3156-90f6-4f72-b300-ca5466cfde96`. 원격 통합 시험 2건 통과, 잔액·체력 원장 불일치 0건.
- 영향: 엔진은 `shift.drop_timing`보다 빠른 놓기를 기록하지 않아야 한다. 거부된 묶음은 그대로 재전송해도 통과하지 않는다.
- 남은 항목: 하한에 맞춘 자동 조작의 판별 기준과 랭킹 보류 정책(기획·API).

## 2026-12-24 · API 새 기기에서 마지막 결과 찾기 (엔진 변경 없음)

- 변경: `/v1/lobby`의 `last_result`에 `shift_id` 추가. 기존 필드, 규칙 버전, DB는 그대로다.
- 검증: 타입 검사, 단위 시험 9건, 로컬 통합 시험 2건 통과. 새 세션에서 로비만으로 마지막 결과를 찾고, 다른 계정은 조회할 수 없음을 확인했다.
- 원격 배포: `logis-api-trial` 버전 `e6d484f2-f373-4146-81c0-da905effc64c`. 원격 통합 시험 2건 통과.
- 영향: 엔진은 저장된 shift_id가 없을 때 이 값으로 결과를 조회한다. 게스트 자격 증명까지 잃은 경우의 계정 복원은 L18에서 정한다.

## 2026-12-24 · 원격 시험 계정 정리 (엔진·서버 코드 변경 없음)

- 사용자 승인에 따라 `logis-db`의 시험 계정 14개와 연결 기록을 모두 삭제했다. 계정·거래·근무·랭킹은 0행이며 카탈로그, 규칙 버전, 서버 설정은 유지했다. 외래키 오류 0건.
- 삭제 직전 D1 bookmark: `00000008-00000000-0000514b-2111ec153f2c43bd46337aa6c8873664`.
- 변경: 원격 시험이 만든 계정 ID를 기록하고 `npm run clean:trial`로 그 계정만 삭제한다. 원격 시험 뒤에는 이 명령으로 정리한다. [사용법](../api/README.md#원격-시험-서버와-재검증).

## 2026-12-26 · AdMob 보상형 광고 서버 (엔진·Plan·Design 변경 없음)

- 근거: 사용자 결정(결과 화면 보너스 추가, 전면 광고 제외, AdMob 사용), Plan v2.11 p12·40·49, L14, [AdMob SSV 문서](https://developers.google.com/admob/android/ssv).
- 변경: `api/src/{admob,ads}.ts`, `api/migrations/0006_admob_rewards.sql`. 서명 검증, 휴식·보너스 지급, 자정 넘김과 받지 않은 보상 복구. 근무 규칙 버전은 그대로다.
- 검증: 타입 검사와 전체 시험 13건 통과(로컬). 보너스 하루 3회 상한도 시험에 포함한다. 12-27 AdMob 콘솔의 확인 신호 4건이 실제 Google 서명으로 통과했다. 이 신호에는 실제 광고 단위 ID가 없다.
- 2026-12-27 원격 `logis-db`에 `0006`을 적용하고 Worker `669d9502-b38c-4f21-8397-27ca7b905029`를 배포했다. 원격 시험 13건 중 12건 통과, 서명 시험 1건은 로컬 전용이라 건너뜀. 시험 계정 3개 삭제, 외래키 오류 0건.
- 사용자 결정: 휴식은 +10%p·+30%p 모두 유지, 대상 연령은 우선 16세 이상.
- 영향: 엔진은 [광고 연동](../api/docs/ENGINE_INTEGRATION.md#광고-연동)을 따른다. 디자인은 결과 화면 보너스 버튼, 기획은 p57에 버튼 위치·문구 반영이 필요하다.
- 남은 항목: 앱 SDK 연결 후 광고 시청부터 지급까지 확인, 이용 등급 설문, 개인정보 동의, iOS 정책 확인.

## 2026-12-27 · 대시보드 구조 변경

- 대시보드를 현황·일정·광고·이용 연령·화면별 상세·게임성 탭으로 나눴다. 분야별 진행률과 일정은 [progress.json](progress.json)과 자동 집계 스크립트로 만든다.
- 작업을 끝낸 역할은 `progress.json`의 해당 항목을 `done: true`로 바꾸고 일정의 `start`·`end`에 실제 날짜를 적는다. 계획일(`plan_start`·`plan_end`)은 팀이 정한 날짜만 적는다. 화면별 계획일은 12/22에 정리된 엔진 문서(`fbbb102:engine/docs/SCREEN_FLOW.md`)에서 되살렸다. 서버 셋팅은 엔진 개발이 끝난 뒤 시작하고 엔진 마무리 예정일은 2026-12-31, 전체 완료 예정일은 2027-01-08이다(2026-12-27 사용자 확인). Android 실기기 시험과 스토어 등록·등급 설문은 개발 담당이 맡는다. 일정은 진행 순서로 배열하고 앱 포팅(Android 내보내기 설정·APK·AAB)을 추가했다. `engine/export_presets.cfg`가 없고 APK/AAB는 아직 만들지 않았다.
- 이슈 목록은 `dashboard.html`의 `#issues`에서 고친다. 판정 근거는 계속 [GAME_LOGIC.md](GAME_LOGIC.md)가 기준이다.

## 2026-12-27 · 규칙·로직 결정과 서버 구현

- 근거: 사용자(개발·총괄)가 결정안을 승인했고 미정 장비 28종은 출시 전에 가격·효과를 정하도록 했다. 전체 값은 [DECISIONS.md](DECISIONS.md)에 있다.
- 변경: 규칙 버전 `trial-api-2026-12-27`, migration `0007_decisions.sql`, 가속·폭주·황금·직급별 배치 판정, 비상 급수, 24시간 정리, Lv.6 도전, 랭킹 보류, 성장 목표, Google 계정 연결·복원, 계정 삭제. 이전 버전으로 시작한 근무는 그 버전으로 판정한다.
- 검증: 타입 검사와 로컬 시험 통과. 자세한 기록은 [api/README.md](../api/README.md#검증-기록)에 있다. 같은 날 원격에 배포했다. 실제 Google 로그인은 확인하지 않았다.
- 영향: 엔진은 DECISIONS.md의 요청 목록, 기획은 규칙 반영, 디자인은 도크 표기를 맡는다.

## 2026-12-28 · 엔진 최종 보완 애셋 및 `DECISIONS.md` 9대 규칙·UI 반영

- 근거: [DECISIONS.md](DECISIONS.md) (`trial-api-2026-12-27`), `Design/Result/ui/` 최종 납품 8종, [ENGINE_INTEGRATION.md](../api/docs/ENGINE_INTEGRATION.md).
- 변경:
  - 결과 화면 애셋 8종(`btn_recheck_*`, `btn_result_ad_bonus_*`, `ui_result_reason_pill`, `ui_result_ribbon_clear`) WebP 변환·카탈로그(616슬롯) 등록 및 `result.gd`/`modal.gd` 연결(`60475fe`). 완료된 `engine/docs/DESIGN_FEEDBACK.md` 삭제.
  - `DECISIONS.md` 엔진 요청 9건 반영(`mock_catalog.gd`, `shift_rules.gd`, `mock_api.gd`, `app_state.gd`, `main.gd`, `sorting.gd`, `outbound.gd`, `growth.gd`, `badge.gd`, `locker.gd`, `pantry.gd`, `result.gd`, `modal.gd`): 가속 이벤트·서버 동일 벨트 계산식, `sorting_boards`/`outbound_plan` 직접 재생, 2회차 목표 15개, `1번 도크`/`2번 도크` 명칭, 정지·마감 충돌 시 마감 우선, 물류대통 4갈래 실기록 및 승급 목표(`25·100·300·900·2,500`)·Lv.6 도전, 장비 54종 확정 가격·효과·해금 직급, 간식 20종 5배 가격·v2.11 회복량, 무료 물 3회+비상 급수, Google 계정 연결·불러오기·계정 삭제, 결과 `ranking_status == "held"` 표시 및 광고 보너스(`+₩10,000`, 3/일) 버튼.
- 검증: `rules.gd` **191/191**, `parse.tscn` **54/54**, `graphics.tscn` 3개 해상도(`630×1400`, `720×1280`, `960×1280`) 전부 **175/175** 통과 및 주요 화면 육안 검수 완료([TEST_REPORT.md](../engine/docs/TEST_REPORT.md)).
- 남은 항목: 실제 HTTP API 클라이언트(`http_api.gd`) 연결·원격 시험 E2E, Android 내보내기/AdMob·Google SDK 연결(엔진·개발).

## 2026-12-29 · 엔진 PERFECT·`health_u` 정밀도 수정 및 실제 HTTP API 연동 구현

- 근거: [엔진·API 역할 설명서](../api/docs/ENGINE_API_ROLES.md), [엔진 API 연동 가이드](../api/docs/ENGINE_INTEGRATION.md), [API 계약](../api/docs/API_CONTRACT.md), [저장·복구](../api/docs/SAVE_AND_RECOVERY.md).
- 변경:
  - **정밀도·규칙 일치**: `sorting.gd` `PERFECT` 스탬프 조건을 20개 판 4회 이하 드롭(`_wave_drops <= 4`)으로 수정. `rules.gd`·`shift_rules.gd`·`sorting.gd`·`outbound.gd`·`mock_api.gd`·`app_state.gd` 전반에 정수 `health_u`(`0..1,000,000`), 내림 표시(`floor`), `300000` 출격 문턱 및 정수 체력 차감 적용.
  - **HTTP API 클라이언트 & 저널**: `engine/scripts/api_dto.gd`, `engine/scripts/shift_journal.gd`, `engine/scripts/http_api.gd` 신규 구현(`--api=mock|local|remote`, `--api-url=...`, `--invite=...` 런타임 전환; 초대키 미저장; CSPRNG UUID v4 `Idempotency-Key` 및 43자 base64url 게스트 자격증명; `401` 재인증·`429/503` 동일 키 재시도·`/v1/operations/{key}` 복구·48건 체크포인트 배치·`SEQ_CONFLICT` 리베이스·`FINISH_REQUIRED` 폴백·냉기동 복구).
  - **전 화면 비동기 통합**: `main.gd`, `page.gd`, `modal.gd`, `lobby.gd`, `badge.gd`, `locker.gd`, `brief.gd`, `pantry.gd`, `ranking.gd`, `growth.gd`, `result.gd`를 공통 `*_async` API로 통합(Mock 개발 모드 유지, 원격 모드 개발 토글 숨김, `revision` 역행 차단).
- 검증: `rules.gd` **216/216**, `parse.tscn` **59/59**, `flow.tscn` **69/69**, `http_api_test.tscn` **34/34**(로컬 모의 서버 전 엔드포인트/오류/복구 + 원격 `logis-api-trial.smong2.workers.dev` TLS `/health`·`/v1/bootstrap` 프로브), `graphics.tscn` 3개 해상도(`630×1400`, `720×1280`, `960×1280`) 전부 **175/175** 통과([TEST_REPORT.md](../engine/docs/TEST_REPORT.md)).
- 남은 항목: 원격 시험 서버 초대키 기반 실계정 전체 근무 E2E 확인(확인 후 `progress.json` 갱신), 사운드 SFX 연결, Android 내보내기(`export_presets.cfg`/아이콘/APK·AAB)·AdMob/Google SDK 연결.

## 2026-12-29 · 엔진 사운드(BGM 3종 · SFX 20종) 일괄 연결, 물류왕 컨베이어·FX 안정화 및 랭킹 탭 디자인 피드백

- 근거: `engine/assets/audio/LICENSES.md`(BGM `B01~B03`, SFX `S03~S32`), `api/src/game.ts`(벨트 `remaining_ms`·`boost_end` 리플레이 규칙), 에디터 실플레이 피드백.
- 변경 (`c16bf78`, `d17b969`):
  - **사운드 풀·믹싱·BGM/SFX 전 화면 연결** (`app_state.gd`, `main.gd`, `lobby.gd`, `badge.gd`, `brief.gd`, `locker.gd`, `pantry.gd`, `ranking.gd`, `growth.gd`, `sorting.gd`, `outbound.gd`, `pause_overlay.gd`, `result.gd`, `modal.gd`, `page.gd`, `engine/assets/audio/`):
    - `SFX_POOL_SIZE = 8`, Master 버스 `AudioEffectLimiter(-1.0dB)`, `B01/B02/B03` 루프 전환, `S15` 컨베이어 심리스 루프(가속 피치 `1.35`, 전환 `begin_after_handoff` 유지), `S16` 이어 쓸기 피치 스텝(`+0.06`), `S17` 분기 스위치·착탈/설정 토글, `S20` 물류왕 상자 적재, `S21` 분류왕 적재, `S22` 분류왕·물류왕 10/10 만차 교대, `S23` 전환 트럭 주행, `S24` 보너스·목표·분류 20개 클리어, `S26` 근무 종료 벨(직접 포기 제외), `S28` 자판기 배출, `S29` 승급·신기록·완료 팡파르, `S32` 정산·장비 구매(`+S04` 동시 재생 및 구매 즉시 자동 착용/교체 진입), `S14` 일시정지 해제 셔터 열림, `S07` 사원증·브리핑 팝업 진입, `S05`/`S03` 클릭·닫기 통일, 설정 크레딧 `ACE Music (https://acemusic.ai)` 표기.
  - **물류왕 컨베이어 연속성·오분류 감속·FX 안정화** (`shift_rules.gd`, `outbound.gd`, `sorting.gd`, `flow.gd`):
    - `ShiftRules.outbound_plan_box()` 추가 및 `_sync_belt_boxes()`로 벨트 위 모든 상자를 서버 `belt_state.remaining_ms`와 1:1 등속(`BELT_TRAVEL_MS = 1700ms`) 매핑하여 중간 정지·유령 상자·일시정지 해제 시 속도 급가속 오류 제거. 오분류 시 가속 자동 해제(`boost_end` 이벤트 기록).
    - 분류→출고 전환 시 도장 단독 출력, FX 트윈 노드 소유권 분리(`Lambda capture freed` 에러 제거), 트럭 적재 아웃라인 셰이더 `TEXTURE` 인라인 처리(`custom_samplers` 경고 제거), 물류왕 잔업 노란 배너 텍스트 대비 보강(`#2b1e17` + `#fff7d6` 외곽선).
  - **디자인 피드백 기록** (`engine/docs/DESIGN_FEEDBACK.md`): `#7 랭킹` 상단 1·2행 탭 버튼의 `active`/`default` 세로 높이·여백·형태 불일치 수정 요청서 작성.
- 검증: `rules.gd` **238/238**(BGM 3종 루프 + SFX 20종 WAV 로드 포함), `parse.tscn` **59/59**, `flow.tscn` **74/74**(50초 60fps 물류왕 연속 흐름·멈춤 `0프레임`·역행 `0px`·오분류 감속·재개 정상 속도 검증 포함), `graphics.tscn` `720×1280` **175/175** 통과, 런타임·셰이더 에러 0건([TEST_REPORT.md](../engine/docs/TEST_REPORT.md)).
- 영향 역할: 디자인(`#7 랭킹` 상단 탭 애셋 통일), API(참고: 일시정지 `resume` 시 상자를 정상 속도로 맨 위부터 재출발시키려면 `api/src/game.ts` `resume`의 `remaining_ms` 리셋 협의 필요).
- 남은 항목: 원격 시험 서버 초대키 기반 실계정 전체 근무 E2E 확인(확인 후 `progress.json` 갱신), 랭킹 탭 디자인 수정분 반영, Android 내보내기(`export_presets.cfg`/아이콘/APK·AAB)·AdMob/Google SDK 연결.

## 2026-12-31 · 엔진 폰트·먹색 통일, 배치 오류 3건, 설정 화면 정리

- 근거: 사용자 요청(UI·폰트 어색함 개선안 승인, 설정의 개발용 버튼·음악 표기 제거, 계정 삭제를 구석에 작게).
- 변경 (`engine/`): Jua·Pretendard Bold 도입(`assets/fonts/`, `ui/display_font.tres`, `ui/theme.tres`), 글자·테두리를 이미지와 같은 갈색 먹 `#2b1e17`로 통일(`ui/skin.gd`, 각 씬), 브리핑·설정·급여 명세서 배치 수정(`brief.gd`, `modal.gd`, `result.gd`), 랭킹 화면을 크림·골드·청록 판으로 재구성(`ranking.gd`), 설정 개발용 체력 버튼 제거(`main.gd`).
- 검증: rules 238/238, parse 60/60, flow 74/74, graphics 3개 해상도 각 175/175(간헐 실패로 재시도). HTTP 통합과 `screens.tscn`은 미검증([TEST_REPORT.md](../engine/docs/TEST_REPORT.md)).
- 영향 역할: 디자인(랭킹 머리판·탭·행은 이제 엔진이 직접 그리므로 `DESIGN_FEEDBACK.md`의 탭 크기 통일 요청은 급하지 않음). API·기획 규칙 변경 없음.
- 남은 항목:
  - **배포 전 결정**: `B02`·`B03` 음원 라이선스가 요구하는 `ACE Music (https://acemusic.ai)` 표기가 현재 게임 안에 없다. 표기 위치를 정하거나 음원을 교체해야 한다.
  - 글자가 그려진 버튼·제목 이미지(약 150장)는 기존 글씨체 그대로다. 통일하려면 디자인의 글자 없는 원본이 필요하다.

## 2026-12-31 · 사원증 "사번 미정" 해소 (엔진 Mock)

- 근거: 사번 발급 담당은 API(`api/docs/ENGINE_API_ROLES.md`)이며 서버는 `C-000001` 형식으로 구현 완료. Mock에만 발급이 없어 시연판에 "사번 미정"으로 표시됐다.
- 변경: `engine/scripts/mock_api.gd`가 같은 형식의 사번을 발급·저장, `engine/tests/rules.gd`에 검사 7개 추가. 서버·계약 변경 없음.
- 기획: 사용자 요청으로 `Plan/index.html` #2-1에 "사번 발급 정책"을 추가하고 `DECISIONS.md`·`GAME_LOGIC.md` L18에 반영했다.
- 남은 항목: 통합 PDF와 기획 원본(`web-src`)에 같은 정책 반영.

## 2026-12-31 · 설정 크레딧 팝업, 진동 연동, 분류왕 드래그 뭉침·히트박스 및 물류왕 가속 해제 안내

- 근거: 사용자 요청(`1안` 설정 내 `정보 · 라이선스` 팝업 + `temp/README.md` P0 항목 + 분류왕 드래그 시 선택 물품 뭉쳐 이동 연출).
- 변경 (`engine/`):
  - **크레딧·라이선스 팝업 (`ui/modal.gd`, `scripts/main.gd`, `assets/audio/LICENSES.md`)**: 설정 모달 왼쪽 아래 `정보 · 라이선스` 버튼(오른쪽 `계정 삭제`와 대칭) 추가 → 전용 `credits` 카드(`604×696`)에 `ACE Music (https://acemusic.ai)`, `Jua` / `Pretendard Bold` (`SIL OFL 1.1`), `MONGDULAB · v<버전>` 표기. 닫기 시 설정 창 복귀.
  - **진동 헬퍼 연결 (`autoload/app_state.gd`, `scripts/sorting.gd`, `scripts/outbound.gd`)**: `AppState.vibrate(duration_ms)` 추가(`vibration` 설정·모바일 플랫폼 가드) 및 설정 토글 ON(`25ms`), 물류왕 스위치(`12ms`), 분류 드롭(`20ms`), 오분류(`65ms`), 트럭 만차 출발(`45ms`), 속도 하한 경고(`15ms`)에 연결.
  - **#5 분류왕 (`scripts/sorting.gd`)**:
    - 인접 트럭 드롭 히트박스 `74px` 겹침 해소(`_hit_truck()`을 트럭 중심 X 최단 거리 + 동적 반폭 판정으로 교체).
    - 드롭 속도 하한 위반 시 무음 취소 해소(`S18` + `15ms` 진동 + `"너무 빨랐어요! 잠깐 후 다시 놓으세요"` 안내).
    - **선택 항목 드래그 뭉침 연출**: `DragCluster` 레이어에 실제 선택된 물품 아이콘(최대 7개, 황금 프레임·외곽선 셰이더·후광 원·수집 시 `1.24→1.0` 탄성 팝·이동 방향 기울기)을 묶어 표시하고, 원본 셀은 반투명·축소 처리, 호버 중인 트럭 강조, 정답 드롭 시 트럭 적재함으로 날아들어가는 연출(`_animate_bundle_into_truck()`) 추가.
  - **#4 물류왕 (`scripts/outbound.gd`)**: 오분류로 `×2 가속`이 자동 해제될 때 피드백 문구를 `"오분류!\n가속 해제!"`로 구분 표시.
- 검증: 현재 Linux 원격 환경에 Godot 실행기가 없어 런타임/헤드리스 테스트는 미실행(`git diff --check` 통과, 정적 코드 점검 완료). Windows/Godot 에디터에서 `rules.gd`·`parse.tscn`·`flow.tscn`·`graphics.tscn` 및 실기기 터치·진동 확인 필요.
- 영향 역할: API·기획 규칙 변경 없음.
- 남은 항목: Godot 실행 환경에서 회귀 테스트 및 실기기 드래그 뭉침/트럭 판정/크레딧 팝업/진동 체감 확인, 웹 산출물(`dashboard.html`, `overview.html`, `Plan/demo`) 접근성 개선 여부 결정.

## 2027-01-01 · 분류왕 실행 불가 수정 및 직전 변경 실행 검증

- 근거: 사용자 요청. 직전 변경(`5a67ec1`)은 Godot 없이 작성돼 실행 검증이 남아 있었다.
- 수정 (`engine/scripts/sorting.gd`):
  - 선언이 빠진 변수 4개(`_drag_cluster`, `_drag_cluster_tween`, `_drag_tilt_ref_x`, `_hovered_truck`)를 추가했다. 누락 상태에서는 스크립트가 컴파일되지 않아 분류왕이 열리지 않는다.
  - 드래그 도중 일시정지·시간 종료·물류왕 전환이 일어나면 물품 뭉치와 트럭 강조가 남던 문제를 `_hide_drag_fx()`로 정리했다.
- 테스트 (`engine/tests/graphics.gd`): 드래그 뭉치·트럭 강조, 일시정지 시 정리, 크레딧 표기·설정 복귀 검사 추가.
- 검증 (Godot 4.7.2, macOS): rules 245/245, parse 60/60, flow 74/74, graphics 720×1280·960×1280·630×1400 각 181/181(720은 1차에서 랭킹→성장 화면 클릭 단계 실패, 코드 변경 없이 재실행해 통과).
- 영향 역할: API·기획 규칙 변경 없음.
- 남은 항목: 실기기 터치·진동 체감, Android 내보내기 설정 시 `VIBRATE` 권한 확인.

## 2027-01-01 · 분류왕 드래그 뭉치가 양 끝 트럭까지 따라가지 않던 문제 수정

- 근거: 사용자 요청.
- 원인: 트럭은 화면 전체 폭에 배치되는데 뭉치·말풍선 위치는 720×1280 안으로 제한돼, 넓은 화면의 양 끝 트럭과 긴 화면의 아래쪽까지 가지 못했다.
- 변경 (`engine/scripts/sorting.gd`): 제한 범위를 실제 화면 범위(`stage_canvas()`)로 바꾸고, 마지막 칸에서 손가락까지 이어지던 선을 없앴다. 고른 칸끼리 잇는 선은 유지한다.
- 테스트 (`engine/tests/graphics.gd`): 뭉치가 트럭 4대까지 따라가는지, 선이 고른 칸에만 남는지 검사 추가. 1600×900·630×1400은 화면 캡처로도 확인.
- 검증: rules 245/245, parse 60/60, flow 74/74, graphics 720×1280·960×1280·630×1400 각 186/186(720은 1차에서 타이틀 로딩 안내 검사 1개 실패, 코드 변경 없이 재실행).
- 영향 역할: API·기획 규칙 변경 없음. 남은 항목: 실기기 터치 확인.
