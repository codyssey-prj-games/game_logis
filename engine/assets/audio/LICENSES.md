# 물류왕 엔진 탑재 음원 출처 및 라이선스

`engine/assets/audio/`에 실제로 탑재되어 게임에서 재생하는 음원만 기록합니다. 원본·후보·편집 마스터 파일은 개인 로컬 `sound/`(Git 제외)에서 관리합니다.

## 1. 탑재 완료 음원 목록 (11 / 16종)

| ID | 분류 · 용도 | 탑재 경로 | 포맷 · 길이 · 용량 | 출처 · 생성일 | 이용 조건 | 상태 |
|---|---|---|---|---|---|---|
| `B01` | BGM · 메인 테마 (타이틀·로비·사원증·락커룸·브리핑·탕비실·정산) | `bgm/B01.ogg` | OGG Vorbis 44.1kHz Stereo · 43.00초 루프 · 813 KB | Adobe Firefly 오디오 · 2026-12-16 (무료 플랜, C2PA 내장) | 상업적 게임 내 삽입·편집·Google Play 앱 배포 가능 (단독 음원 재배포 금지, 무료 플랜 면책 제외, 표기 의무 없음) | 적용 완료 (`B01.wav` → `B01.ogg` 경량 교체) |
| `S03` | SFX · 버튼·탭·장비 착탈 딸깍 | `sfx/S03.wav` | WAV 44.1kHz 16-bit Mono · 0.100초 · 8.7 KB | Stable Audio 3 Medium (`q8_0`, seed 111) · 2026-12-18 | Stability AI Community License (연 매출 100만 달러 미만 상업·편집·Google Play 배포 가능, 표기 의무 없음) | 적용 완료 |
| `S13` | SFX · 근무브리핑 카운트다운 똑 (3·2·1) | `sfx/S13.wav` | WAV 44.1kHz 16-bit Mono · 0.150초 · 13.0 KB | Stable Audio 3 Medium (`q8_0`, seed 111) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |
| `S14` | SFX · 근무 시작 철문 열림 드르륵 | `sfx/S14.wav` | WAV 44.1kHz 16-bit Mono · 0.300초 · 25.9 KB | Stable Audio 3 Medium (`q8_0`, seed 603) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |
| `S16` | SFX · 박스 집기·회전 사각 | `sfx/S16.wav` | WAV 44.1kHz 16-bit Mono · 0.185초 · 16.0 KB | Stable Audio 3 Medium (`q8_0`, seed 202) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |
| `S17` | SFX · 정상 분류 착 | `sfx/S17.wav` | WAV 44.1kHz 16-bit Mono · 0.200초 · 17.3 KB | Stable Audio 3 Medium (`q8_0`, seed 303) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |
| `S18` | SFX · 오분류·실수 뿅 | `sfx/S18.wav` | WAV 44.1kHz 16-bit Mono · 0.240초 · 20.7 KB | Stable Audio 3 Medium (`q8_0`, seed 202) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |
| `S21` | SFX · 적재 성공·운반 착지 툭 | `sfx/S21.wav` | WAV 44.1kHz 16-bit Mono · 0.230초 · 19.9 KB | Stable Audio 3 Medium (`q8_0`, seed 202) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |
| `S28` | SFX · 탕비실 자판기 상품 배출 덜컹 | `sfx/S28.wav` | WAV 44.1kHz 16-bit Mono · 0.370초 · 31.9 KB | Stable Audio 3 Medium (`q8_0`, seed 333) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |
| `S29` | SFX · 체력 회복·승급·최고 기록 띠링 | `sfx/S29.wav` | WAV 44.1kHz 16-bit Stereo · 1.833초 · 315.8 KB | Stable Audio 3 Medium (`q8_0`, seed 222) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |
| `S32` | SFX · 일당 정산·화폐 보상 짤랑 | `sfx/S32.wav` | WAV 44.1kHz 16-bit Mono · 0.600초 · 51.7 KB | Stable Audio 3 Medium (`q8_0`, seed 111) · 2026-12-18 | Stability AI Community License (상동) | 적용 완료 |

## 2. 사운드 ID 계약 및 Godot 적용 안내

- **BGM (`res://assets/audio/bgm/<ID>.ogg`)**:
  - `AppState.play_bgm("B01")`은 `bgm/B01.ogg`를 우선 로드합니다. 기존 `bgm/B01.wav`(7.4 MB)는 제거하고 `bgm/B01.ogg`(813 KB)로 경량 교체했습니다.
  - Godot에서 `B01.ogg` 최초 임포트 시 **Import 탭 → `Loop` 활성화** 또는 스크립트에서 `stream.loop = true` 설정이 필요합니다.
- **SFX (`res://assets/audio/sfx/<ID>.wav`)**:
  - 모든 단발 효과음은 즉시 재생 지연이 없도록 44.1 kHz 16-bit WAV로 배치했습니다 (`loop = false`).
  - **화면별 우선 연결 ID**:
    - 타이틀 · 로비 · 사원증 · 락커룸: `B01`, `S03`
    - 근무브리핑: `B01`, `S03`, `S13`(카운트다운 3·2·1), `S14`(철문 열림)
    - 탕비실 · 정산: `B01`, `S03`, `S28`(자판기 배출), `S29`(회복·승급·최고기록), `S32`(화폐 보상)
    - 작업장(인게임 P0): `S16`(집기·회전), `S17`(정상 분류), `S18`(오분류), `S21`(적재·착지)
  - **재생 규칙**: 일반 조작음(`S03`)과 전용 판정음(`S17`, `S18`, `S21`, `S28`, `S29`, `S32`)이 겹칠 때는 판정음을 우선합니다. 구매·보상음(`S29`, `S32`)은 결과 확정 후 1회만 재생합니다.
- **추후 추가 예정 (작업장 잔여 5종)**: `B02`(작업장 테마), `S15`(컨베이어 환경음 루프), `S22`(적재 충돌 꾸깃), `S25`(시간 임박 틱틱), `S26`(근무 종료 땡)
