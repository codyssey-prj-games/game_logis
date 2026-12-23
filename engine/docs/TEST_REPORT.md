# 물류왕 검증 보고서 (2026-12-22 · 12개 화면 & 핵심 플레이 루프 반영)

- 기준 환경: Windows · Godot `4.7.2.stable.official.ed1daf0bf` · Compatibility (OpenGL 3.3 · RTX 3090)
- 기준 원본: 통합 기획안 `v2.8`(54쪽) · `Design/README.md`(600 PNG 납품분 중 엔진 WebP 599종 매핑)
- 테스트 격리: 자동 검사는 별도 QA `user://` 디렉터리(`engine/.godot/qa_run`)를 사용하며, 캡처는 Git 제외 경로(`engine/.godot/qa/phase4g/`)에만 저장합니다.

## 1. 최신 검증 결과 요약

| 검사 항목 | 결과 | 검증 내용 |
|---|---:|---|
| 도메인·인게임 규칙 (`rules.gd`) | **Pass 161/161** | 로딩·닉네임·한글 IME·장비·탕비실·랭킹·체력 소모(`0.20 + 0.05×n`, 오분류 `0.50`)·일당 급여·종료 우선순위(`술 > 체력 0`)·수도권 송장·8방향 인접 드래그·분기·중력 낙하·**승급 목표(`25/100`)·정산 지연/복구 멱등성**·`B01.ogg` 루프 |
| 그래픽 630×1400 (`graphics.tscn`) | **Pass 161/161** | 9:20 세로 긴 폰 비율 · 전 화면(`#1`~`#6`, `sorting`, `pause_shutter`, `pause_confirm`, `outbound`, `result`, `result_alcohol`, `result_pending`, `pantry`, `ranking`, `growth`) 캡처 및 육안 검수 |
| 그래픽 720×1280 (`graphics.tscn`) | **Pass 161/161** | 9:16 기준 해상도 · 전 화면 캡처 및 육안 검수 |
| 그래픽 960×1280 (`graphics.tscn`) | **Pass 161/161** | 3:4 태블릿 비율 · 전 화면 캡처 및 육안 검수 |
| Android 실기기 · 서버 HTTP 연동 | Not Run | 실기기 터치/노치/성능, APK/AAB 빌드, Cloudflare Workers 시험 API 실연동 (`api/docs/ENGINE_INTEGRATION.md` 대기) |

### 주요 인게임 검증 반영 사항 (2026-12-22)
- **`#5 분류왕` (`sorting.gd`)**: 9-slice 원목 작업대, 8방향 인접 드래그(빠른 스와이프 경로 보간)·기본 6개(도구 최대 12개)·같은 열 중력 낙하, 4대 탑뷰 트럭 적재(`outline_px = 8.0` + 드롭 섀도우 분리), 배경 경계선 정렬, 배지(`96×96`)·카테고리 필(`162×56`, `24px`)·하단 안내바(`708×68`, `22px`) 3개 해상도 검수 완료.
- **`#5-5` 전환 & `#4 물류왕` (`main.gd`, `outbound.gd`)**: `'분류 완료!'` 도장 → 김반장 트럭 `0.85초` 좌→우 와이프 전환(트럭 뒤로 출고 벨트 실시간 노출, 첫 연결 대사 분기, 두 번째 카운트다운 생략), 상단 HUD 최상위 레이어(`z_index = 20`), 송장 박스(`184×184`) 흰 영역 정렬, 트럭 적재·폭주·잔업 구현.
- **공용 `Pause` (`pause_overlay.gd`) & `#6 결과` (`result.gd`, `mock_api.gd`, `main.gd`)**: 셔터·모달·포기 확인(`0.6초` 잠금)·3·2·1 재개·OS 일시정지 연결, 크라프트 명세서·점선 리더·정산 도장·`NEW!` 배지·금빛 FX·**`급여 입금 확인 중...` 지연/복구 모달 및 미확정 중 출격/상점 잠금** 반영.
- **`#3 물류대통` (`growth.gd`)**: Lv.2 다음 직급 목표(`80개 → 100개`)를 `Data.PROMOTIONS` (`25/100/250/500/1,000개`) 기준으로 통일.

## 2. 재현 명령 (`engine/` 상위 루트에서 실행)

```powershell
$qa = (Resolve-Path 'engine\.godot').Path + '\qa_run'
$env:APPDATA = $qa; $env:LOCALAPPDATA = $qa

# 도메인·인게임 규칙 검증 (Headless)
godot --headless --path engine --script res://tests/rules.gd

# 3개 해상도 렌더링 및 시각 QA 캡처 (.godot/qa/phase4g/)
foreach ($res in @('630x1400','720x1280','960x1280')) {
    godot --path engine --resolution $res res://tests/graphics.tscn
}
```

## 3. 관련 문서

- [화면 흐름](SCREEN_FLOW.md) · [디자인 피드백](DESIGN_FEEDBACK.md) · [애셋 매핑표](ASSET_MANIFEST.md)
- [엔진 API 연동 가이드](../../api/docs/ENGINE_INTEGRATION.md) · [서버 API 계약](../../api/docs/API_CONTRACT.md) · [게임 로직 결정 목록](../../doc_for_ai/GAME_LOGIC.md)
