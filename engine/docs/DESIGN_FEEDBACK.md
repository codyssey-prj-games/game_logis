# 디자인 애셋 수정 요청 목록 (엔진 처리 불가 · 필수 3건)

엔진(Godot 4.7.2)에서 자체 해결 가능한 UI 항목은 모두 엔진에서 처리했으며, **원본 이미지 수정·추가가 필요한 3건만** 정리했습니다.

---

## 1. 필수 수정·추가 요청 (3건)

### 1) `다시 확인` 버튼 신규 추가 (`#6 결과` 정산 대기 · `#0 타이틀` 업데이트/점검 공용)
- **대상(신규)**: `Design/Result/ui/btn_recheck_default.png`, `btn_recheck_pressed.png`, `btn_recheck_disabled.png` (`620×156`, `"다시 확인"` 문구 포함 골드 버튼)
- **비교 참조**: [btn_go_lobby_default.png](file:///c:/Users/ds/Documents/Godot/game_logis/Design/Result/ui/btn_go_lobby_default.png)
- **사유**:
  - `#6 결과` 정산 대기 모달(`result_pending`)에서 우측 `로비로`는 투명 여백이 포함된 일러스트(`btn_go_lobby`)인 반면, 좌측 `다시 확인`은 전용 애셋이 없어 엔진 코드 버튼이 영역을 꽉 채워 그려지면서 **하단 두 버튼의 세로 크기·여백·질감이 서로 다르게 보임**.
  - `#0 타이틀`의 업데이트(`"업데이트가 필요해요"`)·점검(`"연결 준비 중"`) 모달에서도 현재 `"다시 시도"` 버튼(`btn_retry`)을 임시 공용 중이라 문구가 어긋남.
- **요청**: [btn_go_lobby_default.png](file:///c:/Users/ds/Documents/Godot/game_logis/Design/Result/ui/btn_go_lobby_default.png)(`620×156`)와 **동일한 캔버스 크기·내부 투명 여백·실제 버튼 크기·곡률·광택**으로 `"다시 확인"` 골드 버튼(`default / pressed / disabled`) 1세트 제작 요청 (정산 대기·업데이트/점검 모달 공용 적용).

### 2) `#6 결과` 종료 사유 필 상단 하이라이트 외곽선 돌출 수정
- **대상**: [ui_result_reason_pill.png](file:///c:/Users/ds/Documents/Godot/game_logis/Design/Result/ui/ui_result_reason_pill.png) (`520×110`)
- **사유**: 상단 흰색 광택 하이라이트가 둥근 진갈색 테두리 바깥으로 돌출되어 좌·우상단 모서리가 잘려 보임.
- **요청**: 광택 하이라이트를 바깥 진갈색 둥근 테두리 안쪽 마스크 내부로만 클리핑 처리.

### 3) `#6 결과` 목표 달성 리본 문구 통일 (빈 골드 리본 권장)
- **대상**: [ui_result_ribbon_clear.png](file:///c:/Users/ds/Documents/Godot/game_logis/Design/Result/ui/ui_result_ribbon_clear.png) (`1240×280`)
- **사유**: `ui_result_ribbon_fail/danger.png`는 빈 리본으로 엔진에서 굵은 외곽선 폰트를 올리지만, `clear`만 작은 `"목표 달성!"` 문구가 이미지에 구워져 있어 3종 리본 타이틀 스타일이 다름.
- **요청**: **문구 없는 빈 골드 리본**으로 제공(또는 시안 수준으로 크고 굵은 외곽선 타이틀 교체).

---

## 2. 향후 신규 애셋 제작 참고

- 해상도(`630`/`720`/`960`)별로 애셋 사이즈 조정이 필요한 버튼·리본·배지류에 한해 **빈 프레임**으로 주시면 엔진에서 폰트·상태를 일괄 대응합니다.
