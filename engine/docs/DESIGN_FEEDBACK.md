# 디자인 애셋 수정 요청 목록

---

## 1. 필수 수정·추가 요청 (3건 · 2026-12-28 전부 납품 및 엔진 반영 완료)

### 1) [완료] `다시 확인` 버튼 신규 추가 (`#6 결과` 정산 대기 · `#0 타이틀` 업데이트/점검 공용)
- **대상(신규)**: `Design/Result/ui/btn_recheck_default.png`, `btn_recheck_pressed.png`, `btn_recheck_disabled.png` (`620×156`, `"다시 확인"` 문구 포함 골드 버튼)
- **반영**: WebP 변환 및 `result.gd` 정산 대기 모달·`modal.gd` 업데이트/점검 모달 연결 완료.

### 2) [완료] `#6 결과` 종료 사유 필 상단 하이라이트 외곽선 돌출 수정
- **대상**: [ui_result_reason_pill.png](file:///c:/Users/ds/Documents/Godot/game_logis/Design/Result/ui/ui_result_reason_pill.png) (`520×110`)
- **반영**: 수정본 WebP 교체 및 3개 해상도 QA 확인 완료.

### 3) [완료] `#6 결과` 목표 달성 리본 문구 통일 (빈 골드 리본)
- **대상**: [ui_result_ribbon_clear.png](file:///c:/Users/ds/Documents/Godot/game_logis/Design/Result/ui/ui_result_ribbon_clear.png) (`1240×280`)
- **반영**: 빈 골드 리본 WebP 교체 및 `result.gd` `"목표 달성!"` 외곽선 라벨 통일 완료.

---

## 2. 향후 신규 애셋 제작 참고

- 해상도(`630`/`720`/`960`)별로 애셋 사이즈 조정이 필요한 버튼·리본·배지류에 한해 **빈 프레임**으로 주시면 엔진에서 폰트·상태를 일괄 대응합니다.
