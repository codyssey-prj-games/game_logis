# 물류왕 — Android 앱 아이콘 최종 납품 패키지 (A안 확정본 · 2026-12-28)

대시보드 자동 집계(`Design/` 615 PNG WebP 이관 분모)에 영향을 주지 않도록 `Design/` 외부의 `Store/app_icon/`에 납품한 출시용 앱 아이콘 4종입니다.

## 파일 구성 및 적용 위치

| 파일명 | 해상도 · 포맷 | 적용 위치 |
|---|---:|---|
| `app_icon_playstore_512.png` | `512×512` RGB | Google Play Console → 스토어 등록정보 → 앱 아이콘 *(불투명 정사각 필수 규격)* |
| `app_icon_legacy_1024.png` | `1024×1024` RGB | Godot 4 `project.godot` 프로젝트 아이콘 및 Android Legacy Launcher Icon |
| `app_icon_adaptive_foreground_1024.png` | `1024×1024` RGBA | Godot 4 Android Export → Launcher Icons → Adaptive Foreground *(중앙 66% 원형 안전영역 내부 정렬)* |
| `app_icon_adaptive_background_1024.png` | `1024×1024` RGB | Godot 4 Android Export → Launcher Icons → Adaptive Background *(골드 선버스트 + 반짝임)* |
