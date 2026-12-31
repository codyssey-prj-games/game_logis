# 물류왕 검증 보고서 (2026-12-29 · 사운드 23종 일괄 연결 · 물류왕 컨베이어/FX 안정화 & `http_api.gd` API 연동)

- 기준 환경: Windows · Godot `4.7.2.stable.official.ed1daf0bf` · Compatibility (OpenGL 3.3 · RTX 3090)
- 기준 원본: `Design/README.md` (`v2.11` · 615 PNG 전량 WebP 변환 / `asset_catalog.json` 616슬롯) · `doc_for_ai/DECISIONS.md` (`trial-api-2026-12-27`) · `api/docs/{ENGINE_API_ROLES,ENGINE_INTEGRATION,API_CONTRACT,SAVE_AND_RECOVERY}.md`
- 테스트 격리: 자동 검사는 별도 QA `user://` 디렉터리(`engine/.godot/qa_run`)를 사용하며, 캡처는 Git 제외 경로(`engine/.godot/qa/phase4g/`)에만 저장합니다.

## 0. 2026-12-31 · 폰트·먹색 통일, 배치 오류 3건, 설정 화면 정리

- 환경: macOS · Godot `4.7.2` · Mock API. 캡처 검사는 저장소 사본에서 실행했다.

| 검사 | 결과 |
|---|---|
| `rules.gd` / `parse.tscn` / `flow.tscn` | **238/238 · 60/60 · 74/74** |
| `graphics.tscn` 720×1280 · 960×1280 · 630×1400 | **각 175/175** (전체 통과까지 720은 2회, 960은 4회, 630은 5회 실행. 실패 지점은 이름 등록·소리·출격 클릭 등으로 매번 달랐고, 630은 변경 전 코드에서도 이름 등록 구간에서 실패했다. 원인은 확정하지 못했다) |
| 설정 → 계정 삭제 | Google 표시/숨김 모두 버튼이 카드 안에 있고 `delete_confirm` 확인 창으로 이동 |
| `http_api_test.tscn` | **미검증** — 로컬 모의 서버 없이 실행해 변경 전 코드와 똑같이 첫 연결에서 실패 |
| `screens.tscn` | **미검증** — 변경 전부터 랭킹 저체력 단계에서 멈춘다. 개발용 버튼에 의존하던 부분만 수정했다 |

- 서체: 제목·대표 버튼·핵심 숫자는 Jua(`ui/display_font.tres`), 본문·유저 이름은 Pretendard Bold. 라이선스는 `assets/fonts/OFL-*.txt`.
- 배치: 브리핑 목표/시간 숫자가 이미지 글자와 겹침, 설정 버전 줄 넘침, 급여 명세서 마지막 행이 입금액 상자에 닿음을 수정.
- 설정: 개발용 체력 버튼과 음악 표기 제거, 계정 삭제는 오른쪽 아래 작은 글자(누르는 영역 160×56).

### 0-1. Mock 사번 발급 (2026-12-31)

- `mock_api.gd`: 이름 등록·계정 복원 때 서버와 같은 `C-` + 숫자 6자리 사번을 발급해 저장한다. 이름 변경·재실행에도 유지되고, 사번 없이 등록된 기존 저장 데이터에는 다음 실행 때 한 번 발급한다.
- 검증: `rules.gd` **245/245**(사번 7개 추가), `flow.tscn` **74/74**, 사원증 화면 캡처 확인.
- 한계: Mock 사번은 기기별 무작위라 확률적으로만 고유하다. 고유성 보장은 서버 순번 발급(`api/src/account.ts`)이 담당한다.

## 1. 이전 검증 결과 요약 (2026-12-29)

| 검사 항목 | 결과 | 검증 내용 |
|---|---:|---|
| 도메인·인게임 규칙 (`rules.gd`) | **Pass 238/238** | 로딩·닉네임·한글 IME·장비 54종·탕비실 20종·무료 물 3회+비상 급수·랭킹·일당 급여·서버 동일 벨트/배치/폭주·승급·물류대통·정산 지연·광고 보너스·Google 계정 + **`health_u` 정밀도·`ApiDto`·`ShiftJournal` + BGM 3종(`B01~B03` 루프)·SFX 20종(`S03~S32`) 임포트/로드 검증** |
| 씬·스크립트 파싱 (`parse.tscn`) | **Pass 59/59** | 전 씬·스크립트 로드 및 문법 무결성 검증 |
| 핵심 흐름 (`flow.tscn`) | **Pass 74/74** | 타이틀·등록·로비·포즈·체력 문턱·오프라인/업데이트/타임아웃 재시도 + **물류왕 50초 60fps 연속 흐름(멈춤 0프레임·역행 0px·오분류 가속 해제·일시정지 재개 정상 속도)** E2E |
| HTTP API 통합 (`http_api_test.tscn`) | **Pass 34/34** | 로컬 HTTP 모의 서버 대상 `/health`·`/v1/bootstrap`·자동 게스트 인증(초대키 미저장)·전 12개 화면 API·`401` 자동 재인증·`503` 동일 `Idempotency-Key` 재시도·`422` 아웃박스 정리·`/v1/operations/{key}` 복구·`revision` 역행 차단·근무 `prepare→start→48+4 배치 checkpoint→SEQ_CONFLICT 리베이스→finish`·`FINISH_REQUIRED` 폴백·냉기동 복구·계정 삭제 + **실제 원격 Worker(`https://logis-api-trial.smong2.workers.dev`) TLS `/health`·`/v1/bootstrap` 프로브 통과** |
| 그래픽 630×1400 (`graphics.tscn`) | **Pass 175/175** | 9:20 세로 긴 폰 비율 · 전 화면 캡처 및 E2E 회귀 검증 |
| 그래픽 720×1280 (`graphics.tscn`) | **Pass 175/175** | 9:16 기준 해상도 · 전 화면 캡처 및 E2E 회귀 검증 |
| 그래픽 960×1280 (`graphics.tscn`) | **Pass 175/175** | 3:4 태블릿 비율 · 전 화면 캡처 및 E2E 회귀 검증 |
| 원격 초대키 실플레이 · Android 실기기 | Pending | 시험 초대키(`-- --api=remote --invite=<KEY>`) 실계정 전체 근무 E2E, Android 실기기 터치/노치/APK·AAB 빌드 및 AdMob/Google SDK 연결 |

### 주요 반영 사항 (2026-12-29)
- **③ 사운드(BGM 3종 · SFX 20종) 일괄 연결 및 인게임 안정화 (`c16bf78`, `d17b969`)**:
  - `app_state.gd`: `SFX_POOL_SIZE = 8`, Master 버스 `AudioEffectLimiter(-1.0dB)`, `BGM_VOLUMES`(`B01~B03`)·`SFX_VOLUMES`(`S03~S32` 20종), `play_sfx(..., force)` 쿨다운 우회 및 `S15` 컨베이어 심리스 루프(`start/set_pitch/stop_loop_sfx`) 구현.
  - 전 화면 사운드 매핑: `B01/B02/B03` BGM 전환, `S15` 컨베이어 루프(`×2` 피치 `1.35`), `S16` 이어 쓸기 피치 스텝(`+0.06`), `S17` 스위치/장비 착탈/설정 토글, `S20` 물류왕 상자 적재, `S21` 분류왕 적재, `S22` 분류왕·물류왕 10/10 만차 교대, `S23` 전환 트럭 주행, `S24` 보너스·목표·분류 20개 클리어, `S26` 근무 종료 벨(직접 포기 제외), `S28` 자판기 배출, `S29` 승급·신기록·완료 팡파르, `S32+S04` 락커 장비 구매 동시 재생(+ 구매 즉시 자동 착용/교체 진입), `S14` 일시정지 해제 셔터 열림, `S07` 사원증·브리핑 진입, `S05`/`S03` 클릭·닫기 통일, 설정 크레딧 `ACE Music (https://acemusic.ai)` 추가.
  - `shift_rules.gd`·`outbound.gd`·`sorting.gd`: `outbound_plan_box()` 동적 확장 및 `_sync_belt_boxes()` 서버 `remaining_ms` 1:1 등속 매핑(`BELT_TRAVEL_MS = 1700ms`, 중간 정지·재개 급가속 제거), 오분류 시 가속 자동 해제(`boost_end` 기록), 분류→출고 전환 도장 단독 출력, FX 트윈 노드 소유권 분리(`Lambda capture freed` 에러 제거), 트럭 적재 아웃라인 셰이더 `TEXTURE` 인라인(`custom_samplers` 경고 제거), 물류왕 잔업 노란 배너 텍스트 대비 보강(`#2b1e17` + `#fff7d6` 외곽선).
  - [DESIGN_FEEDBACK.md](DESIGN_FEEDBACK.md): `#7 랭킹` 상단 1·2행 탭 버튼 `active`/`default` 크기·형태 불일치 디자인 수정 요청서 작성.
- **① `PERFECT` 조건 · `health_u` 정밀도 수정 (`rules.gd`, `shift_rules.gd`, `sorting.gd`, `outbound.gd`, `mock_api.gd`, `app_state.gd`)**:
  - `sorting.gd`: 잔업 보드 완료 시 `PERFECT` 스탬프 발동 조건을 서버·기획(`ENGINE_API_ROLES.md`) 기준인 **20개 판을 4회 이하 드롭으로 비웠을 때(`_wave_drops <= 4`)**로 수정.
  - `rules.gd`·`shift_rules.gd`·인게임 2종: 체력을 서버와 동일한 정수 `health_u`(`0..1,000,000`, `1 = 0.0001%p`)로 관리하고 화면 표시는 내림(`floor(health_u / 10000)`), 출격 가능 판정은 `health_u >= 300000` 기준으로 통일. `MockApi.settle_shift()` 정수 반올림 손실 제거.
- **② `http_api.gd` 실제 HTTP API 연동 구현 (`api_dto.gd`, `shift_journal.gd`, `http_api.gd`, `page.gd`, `modal.gd`, `main.gd`, 전 12개 화면)**:
  - `api_dto.gd`: CSPRNG UUID v4(`Idempotency-Key`)·43자 base64url 게스트 비밀값 생성, `features.ads`(`{rest, shift_bonus}` 객체) 호환 판정, 플레이어·결과·랭킹·물류대통·탕비실·락커룸 DTO 정규화 및 서버 오류 코드 한국어 매핑.
  - `shift_journal.gd`: `LocalStore` 원자 쓰기 기반 환경(`local`/`remote`)·계정별 분리 저장(`auth`, `ops`, `shift`, `cache`), 초대키 미저장 원칙 준수.
  - `http_api.gd`: 요청별 `HTTPRequest`(12초 타임아웃), `401 AUTH_REQUIRED` 동일 credential 자동 재인증, `429/503`/네트워크 오류 지수 백오프(동일 `Idempotency-Key` 유지), 아웃박스 + `GET /v1/operations/{key}` 복구, 체크포인트 48건 배치 + `SEQ_CONFLICT` 리베이스, `FINISH_REQUIRED` abandon→finish 폴백, `AD_PENDING` 1·2·4초 폴링, 냉기동 복구(`recover_startup_async`).
  - `main.gd` 및 전 화면: `MockApi`와 `HttpApi`를 동일한 `*_async` 인터페이스로 통합(`-- --api=mock|local|remote`, `--api-url=...`, `--invite=...` 런타임 전환), 원격 모드 설정 창 개발용 체력 토글 숨김, `AppState.apply_player()` 구버전 `revision` 역행 차단, 브리핑 `prepare → 3·2·1 → start ACK` 후 입장 및 취소 시 `/cancel`, 인게임 이벤트 즉시 저널 기록·주기/정지/전환 체크포인트 전송.

### 주요 반영 사항 (2026-12-28)
- **Design 최종 보완 애셋 8종 반영 (`60475fe`, `asset_catalog.json`, `result.gd`, `modal.gd`)**: `btn_recheck_{default,pressed,disabled}`(정산 대기·업데이트/점검 모달), `btn_result_ad_bonus_{default,pressed,disabled}`(결과 보너스 광고), `ui_result_reason_pill`(돌출 수정), `ui_result_ribbon_clear`(빈 골드 리본 통일 + `"목표 달성!"` 라벨). 완료된 `DESIGN_FEEDBACK.md` 정리 삭제.
- **`DECISIONS.md` (`trial-api-2026-12-27`) 엔진 작업 9건 반영 (`mock_catalog.gd`, `shift_rules.gd`, `mock_api.gd`, `app_state.gd`, `main.gd`, `sorting.gd`, `outbound.gd`, `growth.gd`, `badge.gd`, `locker.gd`, `pantry.gd`, `result.gd`, `modal.gd`)**:
  - 가속 이벤트(`boost_start`/`boost_end`)·서버 동일 벨트 계산식(`min 500ms`), 서버 `sorting_boards`/`outbound_plan` 직접 표시(로컬 랜덤 황금/폭주 제거), 두 번째 근무 목표 `15개`, 도크 명칭(`1번 도크`/`2번 도크`), 정지·마감 충돌 시 마감 우선.
  - 물류대통 4갈래 실기록 연동(`/v1/growth` 구조), 승급 누적(`25·100·300·900·2,500`) 및 Lv.6 도전(`통합 110개, 오분류 ≤5`), 장비 54종 확정 가격·효과·해금 직급, 간식 20종 5배 가격·v2.11 회복량, 무료 물 3회+비상 급수, Google 계정 연결·불러오기·계정 삭제, 결과 `ranking_status == "held"` `"랭킹 확인 중"` 및 결과 광고 보너스(`+₩10,000`, 3/일) 버튼.

### 주요 인게임 · v2.10 애셋 검증 반영 사항 (2026-12-23)
- **Design v2.10 WebP 일괄 반영 (`asset_catalog.json`, `engine/assets/`)**: 신규 9종(`icon_box_shape_01~04`, `icon_dock_shape_01~04`, `ui_boost_indicator_x2`) + 교체 10종(`bg_outbound_warehouse_v2_3x4`, `bg_sorting_warehouse_v2_3x4`, `box_parcel_{default,gold,hint_metro,hint_other}`, `ui_badge_free_water`, `ui_pause_modal_panel`, `ui_giveup_confirm_panel`, `ui_result_envelope_receipt`) 변환 및 Godot 임포트 완료.
- **`#4 물류왕` (`outbound.gd`)**: 손그림 하이-탑뷰 배경 경계선(`curb_src=1930`) 및 2베이(`22.6%`/`77.4%`) 트럭·분기 레일 정렬, 상단 HUD 라벨(`출고 목표`·`남은 시간`·`체력`)·숫자 프레임 중앙 정렬, **안 2-B 대형 도형(`01~04`) 송장 박스(지역명 제거)**, 트럭 지붕 도형(`01~04`) 2개씩 분리 배치, 활성 도크 낙하 화살표(`fx_drop_arrow`), 좌측 `김반장` 상시 카드 + 우측 피드백·`x2 가속`(`ui_boost_indicator_x2`), 곡선 분기 레일 궤적, 하단 `0 / 10` 필, 짧은 탭(전환)/길게 누르기(`x2`·오분류 시 복귀) 구현.
- **`#5 분류왕` (`sorting.gd`)**: 손그림 하이-탑뷰 배경 경계선(`curb_src=1930`) 및 4베이(`BAY_X_FRAC`) 트럭 위치 3해상도 정렬.
- **공용 `Pause` (`pause_overlay.gd`), `#6 결과` (`result.gd`), `#2-4 탕비실` (`pantry.gd`)**: 확대된 2줄 현황 박스·3줄 경고 박스 내 문구 정렬, 고정 점선 제거 명세서 내부 `ScrollContainer` 적용, 무료 물 카드 상단 `ui_badge_free_water`(`WaterBadge`) 배지 배치. (※ 무료 물 10%p×3회·18~24%p 체력 소모 등 미확정 서버 정책은 [결정 목록](../../doc_for_ai/GAME_LOGIC.md) 및 `mock_api.gd`/`api/` 동기화 대기 유지)
- **다해상도 UI/UX·접근성 P0+P1 일괄 반영 (`main.gd`, `page.gd`, `skin.gd`, `modal.gd`, 10개 화면)**:
  - P0: `630×1400` 락커룸 상단 스크림·외곽선/그림자 대비 보강, `TEAL(#187e80 → #146d6f)`·결과 총액(`#c47112 → #a85b0a`) WCAG AA 대비 상향, 18px 미만 라벨(`outbound` HUD 제목·`pantry` `WaterBadge`·`lobby` 직급 배지·`badge` 사번/QR/피커·`growth` 상태 필) 최소 18px+ 보강.
  - P1: `main.gd`·`page.gd` `safe_canvas()` 도입 및 5개 화면(`ranking`, `growth`, `sorting`, `outbound`, `locker`) 음수 `top_y` 안전영역 기반 전환, `630×1400` `settings`/`badge`/`brief` 모달 확대 보정, `ranking` 리스트 높이 행 간격 정수배 정렬(11위 하단 절반 잘림 제거), 나머지 7개 화면 + 모달 `size_changed` 동적 리사이즈 연결.
- **기획 v2.11 `#6` 결과 동선 & `#4` 물류왕 조작감 보완 (`main.gd`, `result.gd`, `outbound.gd`, `shift_rules.gd`, `mock_api.gd`)**:
  - `#6 결과`: 탕비실 이동 시 명세서를 유지(`suspended`)했다가 회복 복귀 시 **재정산 없이 동일 명세서 복귀 + 하단 CTA 버튼만 현재 체력 기준 갱신**, 랭킹만 지연 시 `'랭킹 갱신 중'` 필 표시(`NEW!` 배지 억제), 출고 단독(`outbound_only`)은 `최대 묶음` 대신 `최대 연속` 표시, 동일 프레임 페이지 교체 시 노드 이름 충돌(`_dispose_page`) 수정, `combo5_count` 급여 전달 보완.
  - `#4 물류왕`: 방향 전환(벨트 영역 **터치 다운 즉시 전환**)과 우측 `x2 가속` 버튼(누르는 동안 가속 · 상단 HUD/트럭·도크 제외) **영역 분리 + 멀티터치 동시 조작** 지원, 폭주(`0.72초`)×가속(`×2`) 겹침 시 **최소 상자 간격 하한 `0.50초`**(`ShiftRules.outbound_spawn_interval`) 적용, 오분류 코치 문구를 도형 기준(`파랑 동그라미 → 왼쪽 트럭!` 등)으로 갱신.
- **통합 전환 연출·물류왕 폴리싱 (`main.gd`, `outbound.gd`, `sorting.gd`, `page.gd`, `graphics.gd`)**:
  - **분류→출고 핸드오프 전환**: `page.gd` `_find_stage()` 조상 탐색으로 클립 컨테이너 장착 중 좌표 오프셋(`+240, +240`) 제거, 양 페이지 고정 + 안전기둥(`z=30`)·김반장 트럭·불투명 연기·말풍선 좌→우 단일 연속 감속·가속 곡선(`1.32s`, 2프레임 GPU 워밍업, `TOP_LEFT` 앵커 고정, 상단 상태바 유지), 전환 시작부터 물류왕 롤러 벨트 가동 및 전환 완료 직후 첫 박스 입구 게이트(`z=8`) 안쪽 출현.
  - **분류 완료 도장 & 물류왕 UX**: `sorting.gd` 빨간 도장 `쾅!` 내리찍기(`2.65× → 0.90× → 1.0×` + 테이블 쉐이크), `outbound.gd` `x2 가속` 실루엣 3D 그림자·알파 마스크 글로시 광택 셰이더·탄성 눌림 트윈, 이벤트 배너/김반장 말풍선 세로 중앙 보정, `960×1280` 아스팔트 노란 주차선 트럭 중심 정렬, `630×1400` 하단 도크 상태바 노란 주차선 중앙 정렬.
- **`/godot-animation` + `/game-ui-ux` 전수 감사 Batch 1~3 일괄 반영 (2026-12-23)**:
  - **Batch 1 (P0 버그·기획 v2.11 정합)**: `outbound.gd` `x2` 대기 부유 트윈 `.chain()` 수정, 분류/출고 트럭 출발 시 신규 적재 화물 증발 레이스 수정, 브리핑 `GO` 제거 및 2회차 출고 이중 카운트다운 제거, 일시정지 작업명·단계 목표·`계속 근무` 즉시 재개·일반/잔업/음주 조건별 경고 분기, 분류 단독 잔업 1차 스킵·배너 트윈 충돌·추가 입고 `0.25s` 정지·`mode` 누락 수정, 출고 체력 `0.35%p`·가속 유지·통합 `0/40` 표기, 결과 7행(`연속 수당` 분리)·도장 트윈 소유권 수정, 로비/모달/랭킹 입력·포커스 누수 차단.
  - **Batch 2 (미사용 FX 6종 & 핵심 모션)**: `fx_overtime_perfect`, `fx_sparkle_burst_gold`, `fx_truck_depart_speedlines`, `icon_truck_selected_check`, `fx_sunburst_rays_gold` 연결, 일시정지 셔터 슬라이드·모달 팝인/거절 흔들림, 분류왕 멀티터치 차단·드래그 렌더링 최적화·말풍선 클램프·오분류 트럭 쉐이크·트럭 밖 취소 안내, 출고왕 슈트 기울기/오분류 튕김·5연속 팝, 결과 영수증 슬라이드·입금액 카운트업·낙하 컨페티.
  - **Batch 3 (UI/UX 마감 & 디자인 피드백)**: 탕비실 4종 필터 탭·태블릿 3열 그리드·토스트 상품 썸네일·드롭 스쿼시·안전영역 적용, 라커 효과 합산 3셀 클릭 안내 연결·캡슐/테두리 통일, 랭킹 실패 시 이전 탭 행 오염 방지, 결과 `ReCheckBtn` 진갈색 테두리/비활성 스타일 보강, 성장 노선도 선택 링 슬라이드, 이벤트 기반 타이머(초 단위 갱신), 모바일 포커스 상실 자동 일시정지, [DESIGN_FEEDBACK.md](DESIGN_FEEDBACK.md) 디자인 애셋 불일치 15건 정리.

## 2. 재현 명령 (`engine/` 상위 루트에서 실행)

```powershell
$qa = (Resolve-Path 'engine\.godot').Path + '\qa_run'
$env:APPDATA = $qa; $env:LOCALAPPDATA = $qa

# 도메인·인게임 규칙 및 HTTP 통합 검증 (Headless)
godot --headless --path engine --script res://tests/rules.gd
godot --headless --path engine res://tests/parse.tscn
godot --headless --path engine res://tests/flow.tscn
godot --headless --path engine res://tests/http_api_test.tscn -- --api-url=http://127.0.0.1:18787 --probe-remote

# 실제 서버 모드 실행 예시 (초대키는 저장·로그 금지)
godot --path engine -- --api=local
godot --path engine -- --api=remote --invite=<TRIAL_INVITE>

# 3개 해상도 렌더링 및 시각 QA 캡처 (.godot/qa/phase4g/)
foreach ($res in @('630x1400','720x1280','960x1280')) {
    godot --path engine --resolution $res res://tests/graphics.tscn
}
```

## 3. 관련 문서

- [화면 흐름](SCREEN_FLOW.md) · [애셋 매핑표](ASSET_MANIFEST.md)
- [엔진 API 연동 가이드](../../api/docs/ENGINE_INTEGRATION.md) · [서버 API 계약](../../api/docs/API_CONTRACT.md) · [게임 로직 결정 목록](../../doc_for_ai/GAME_LOGIC.md)
