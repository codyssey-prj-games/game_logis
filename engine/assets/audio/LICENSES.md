# 물류왕 엔진 탑재 음원 출처 및 라이선스

`engine/assets/audio/`에 실제로 탑재되어 게임에서 재생하는 음원만 기록합니다. 원본·후보·편집 마스터 파일은 개인 로컬 `sound/`(Git 제외)에서 관리합니다.

## 1. 탑재 완료 음원 목록 (전원 확정: BGM 3종 + SFX 20종)

| ID | 분류 · 용도 | 탑재 경로 | 포맷 · 길이 · 용량 | 출처 · 생성일 | 이용 조건 | 상태 |
|---|---|---|---|---|---|---|
| `B01` | BGM · 메인 테마 (타이틀·로비·사원증·락커룸·브리핑·탕비실·정산) | `bgm/B01.ogg` | OGG Vorbis 44.1kHz Stereo · 43.00초 루프 · 813 KB | Adobe Firefly 오디오 · 2026-12-16 (무료 플랜, C2PA 내장) | 상업적 게임 내 삽입·편집·Google Play 앱 배포 가능 (단독 음원 재배포 금지, 무료 플랜 면책 제외, 표기 의무 없음) | **확정 · 적용 완료** |
| `B02` | BGM · 분류왕 작업장 테마 (C구역 물건 분류, 123 BPM C Major 소편성 재즈) | `bgm/B02.ogg` | OGG Vorbis 44.1kHz Stereo · 47.07초 루프 · 979 KB | 로컬 ACE Music V1 Flash (`seed 202`, id `3611ad47`, 수동 루프 컷) · 2026-12-29 | ACE Music v1 Flash Community License — 연 매출 USD \$500,000 미만 상업 게임·Google Play 배포 가능 (크레딧·정보 화면에 `ACE Music (https://acemusic.ai)` 표기) | **확정 · 배치 완료** *(엔진 훅 연결 예정)* |
| `B03` | BGM · 물류왕 작업장 테마 (C구역 컨베이어 출고·가속·잔업, 123 BPM C Major 빅밴드 스윙) | `bgm/B03.ogg` | OGG Vorbis 44.1kHz Stereo · 55.11초 루프 · 967 KB | 로컬 ACE Music V1 Flash (`seed 101`, id `9d2bff89`) · 2026-12-29 | ACE Music v1 Flash Community License — 연 매출 USD \$500,000 미만 상업 게임·Google Play 배포 가능 (크레딧·정보 화면에 `ACE Music (https://acemusic.ai)` 표기) | **확정 · 배치 완료** *(엔진 훅 연결 예정)* |
| `S03` | SFX · 일반 클릭 · 탭 전환 (짧고 담백한 `똑`) | `sfx/S03.wav` | WAV 44.1kHz Stereo · 0.09초 · 15 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_game_UI_sound_showcase_9d7455f5` 오디오 추출) · 2026-12-29 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 배치 완료** |
| `S04` | SFX · 확정 · 출격 CTA (`형님 출격`, `작업 시작!`, 도장 `탁-쾅!`) | `sfx/S04.wav` | WAV 44.1kHz Stereo · 0.28초 · 48 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_game_UI_showcase_audio_4d7cb4b1` 오디오 추출 · 벨 제거) · 2026-12-28 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |
| `S05` | SFX · 팝업 닫기 · 취소 · 뒤로가기 (`탁-툭!`) | `sfx/S05.wav` | WAV 44.1kHz Stereo · 0.25초 · 43 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_game_UI_sound_showcase_9d7455f5` 오디오 추출) · 2026-12-28 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |
| `S06` | SFX · 락커 장비 착탈 · 설정 토글 (`철컥-툭!`) | `sfx/S06.wav` | WAV 44.1kHz Stereo · 0.30초 · 52 KB | Google AI Pro (Gemini `gemini_generated_video_83def529` 오디오 추출) · 2026-12-23 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |
| `S07` | SFX · 팝업 열기 (사원증·브리핑·설정, 서류 `스윽-사각!`) | `sfx/S07.wav` | WAV 44.1kHz Stereo · 0.24초 · 41 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_game_UI_showcase_audio_7a1c06fb` 오디오 추출) · 2026-12-28 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정** *(엔진 훅 연결 예정)* |
| `S13` | SFX · 근무 시작 카운트다운 `3·2·1` (`520Hz` 비프) | `sfx/S13.wav` | WAV 44.1kHz Stereo · 0.34초 · 59 KB | Google AI Pro (Flow / Veo 3.1 `Casual_mobile_game_sorting_gameplay` 오디오 추출) · 2026-12-23 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |
| `S14` | SFX · 근무 시작 창고 셔터 열림 (`드르륵!`) | `sfx/S14.wav` | WAV 44.1kHz Stereo · 0.70초 · 121 KB | Google AI Pro (Gemini `gemini_generated_video_83def529` 오디오 추출) · 2026-12-23 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |
| `S15` | SFX · 물류왕 컨베이어 벨트 환경음 (심리스 루프) | `sfx/S15.wav` | WAV 44.1kHz Stereo · 4.55초 루프 · 783 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_2D_warehouse_game_play_b25efe72` 오디오 추출 · 위상 일치 8주기 심리스 루프) · 2026-12-29 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 배치 완료** *(엔진 훅 연결 예정)* |
| `S16` | SFX · 분류왕 이어 쓸기 팝 (`뽀독!`, 피치 간격 `+0.06`) | `sfx/S16.wav` | WAV 44.1kHz Stereo · 0.08초 · 14 KB | Google AI Pro (Flow / Veo 3.1 `Casual_mobile_game_sorting_gameplay` 오디오 추출) · 2026-12-23 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정** *(엔진 훅 연결 예정)* |
| `S17` | SFX · 물류왕 분기 스위치 레버 전환 (`탁!`) | `sfx/S17.wav` | WAV 44.1kHz Stereo · 0.16초 · 28 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_2D_warehouse_game_play_b25efe72` 오디오 추출) · 2026-12-29 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 배치 완료** *(엔진 훅 연결 예정)* |
| `S18` | SFX · 오분류 · 실수 · 거절 (`뿌-웅!`) | `sfx/S18.wav` | WAV 44.1kHz Stereo · 0.71초 · 122 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_game_sorting_sound_effects_5e1bf7f2` 오디오 추출) · 2026-12-28 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |
| `S20` | SFX · 물류왕 컨베이어 상자 트럭 적재 (`탁!`) | `sfx/S20.wav` | WAV 44.1kHz Stereo · 0.18초 · 31 KB | Google AI Pro (Flow / Veo 3.1 `Truck_sound_effects_showcase_32185738` 오디오 추출) · 2026-12-29 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 배치 완료** *(엔진 훅 교체 예정)* |
| `S21` | SFX · 분류왕 트럭 적재 완료 (`툭+띠링!`) | `sfx/S21.wav` | WAV 44.1kHz Stereo · 0.55초 · 95 KB | Google AI Pro (Flow / Veo 3.1 `Casual_mobile_game_sorting_gameplay` 오디오 추출) · 2026-12-23 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |
| `S22` | SFX · 트럭 10/10 만차 출발 · 새 트럭 교대 (`부웅—!`, 분류왕·물류왕 공통, `-5dB` 축소 마스터) | `sfx/S22.wav` | WAV 44.1kHz Stereo · 0.73초 · 126 KB | Google AI Pro (Flow / Veo 3.1 `Cartoons_boxes_sorting_in_warehouse_91585de8` 오디오 추출 · `-5dB` 조절) · 2026-12-29 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 배치 완료** *(분류왕·물류왕 공통)* |
| `S23` | SFX · `#5-5` 분류왕 → 물류왕 출고 트럭 주행 전환 (`부우웅—!`) | `sfx/S23.wav` | WAV 44.1kHz Stereo · 1.66초 · 286 KB | Google AI Pro (Flow / Veo 3.1 `Delivery_truck_game_sound_effects_75d5a662` 오디오 추출) · 2026-12-29 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 배치 완료** |
| `S24` | SFX · 보너스(5연속·묶음·황금) · 목표 달성 · 분류왕 1단계(20개) 클리어 (`띠리리링~`) | `sfx/S24.wav` | WAV 44.1kHz Stereo · 1.31초 · 226 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_game_sorting_sound_effects_0aabef33` 오디오 추출) · 2026-12-28 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 공용** |
| `S26` | SFX · 근무 종료 벨 (타임업 · 체력 0 · 음주 게임오버 · 직접 포기 통일, `철컥-땡!`) | `sfx/S26.wav` | WAV 44.1kHz Stereo · 0.79초 · 136 KB | Google AI Pro (Flow / Veo 3.1 `Cartoons_boxes_sorting_in_warehouse_91585de8` 오디오 추출) · 2026-12-29 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 배치 완료** *(엔진 훅 연결 예정)* |
| `S28` | SFX · 탕비실 자판기 상품 배출 (`덜컹-통`, 1차 안착 컷) | `sfx/S28.wav` | WAV 44.1kHz Stereo · 0.39초 · 67 KB | Google AI Pro (Flow / Veo 3.1 `S28_veo_1.mp4` 1차 안착 컷 추출) · 2026-12-28 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |
| `S29` | SFX · 승급 · 신기록 · 근무 완료 팡파르 | `sfx/S29.wav` | WAV 44.1kHz Stereo · 2.22초 · 382 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_2D_warehouse_game_play_b25efe72` 오디오 추출) · 2026-12-29 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 배치 완료** *(승급·신기록·완료용)* |
| `S32` | SFX · 일당 정산 · 장비 구매 (`짤랑~`) | `sfx/S32.wav` | WAV 44.1kHz Stereo · 0.83초 · 143 KB | Google AI Pro (Flow / Veo 3.1 `Mobile_game_sorting_sound_effects_524bcae8` 오디오 추출) · 2026-12-28 | Google 생성형 AI 약관 상업 이용 가능 (SynthID 포함, 표기 의무 없음) | **확정 · 적용** |

## 2. 엔진 측 일괄 사운드 ID 연결 요청 사항 (전원 확정 완료)

- **전체 확정 현황**: BGM 3종(`B01`, `B02`, `B03`) + SFX 19종(`S03`, `S04`, `S05`, `S06`, `S07`, `S13`, `S14`, `S15`, `S16`, `S17`, `S18`, `S21`, `S22`, `S23`, `S24`, `S26`, `S28`, `S29`, `S32`) **전부 `engine/assets/audio/` 배치 완료**
- **엔진 측 일괄 연결 항목**:
  - **BGM 전환**: `sorting.gd` 분류왕 진입 시 `AppState.play_bgm("B02")`, `outbound.gd` 물류왕(출고·잔업) 진입 시 `AppState.play_bgm("B03")`, 로비·정산 복귀 시 `AppState.play_bgm("B01")` (`BGM_VOLUMES`에 `B02: 0.0`, `B03: 0.0` 추가)
  - **`outbound.gd` 컨베이어 환경음**: `"S15"` 심리스 루프 재생 (×2 가속 시 `pitch_scale = 1.35` 권장)
  - **`sorting.gd` 이어 쓸기(709·724줄)**: `"S03"` → `"S16"`, `pitch = 1.0 + (n - 1) * 0.06`
  - **`sorting.gd` 트럭 만차·전환**: 10개 트럭 만차 교대 시 `"S22"`, `#5-5` 분류왕→물류왕 트럭 전환 시 `"S23"` 연결
  - **`outbound.gd` 분기 스위치 탭(748줄)**: `"S03"` → `"S17"` 연결
  - **근무 종료 통일 (`sorting.gd` / `outbound.gd`)**: 시간 종료(`time_up`), 체력 소진(`stamina_zero`), 음주 게임오버(`alcohol_gameover`), 직접 포기(`give_up`) 모두 `"S26"` 재생
  - **팝업 오픈 (`modal.gd` / `badge.gd` / `brief.gd`)**: `"S07"` 연결
  - **보너스·목표 달성 (`sorting.gd` / `outbound.gd`)**: `"S24"` 연결
  - **승급·신기록·근무 완료 (`result.gd` / `growth.gd`)**: `"S29"` 연결 (탕비실 회복에서는 분리)
  - **라이선스 표기**: 크레딧·정보 화면에 `ACE Music (https://acemusic.ai)` 표기 추가 (`B02`, `B03` 라이선스 준수)
    - **반영 완료 (2026-12-31)**: 설정 모달 왼쪽 아래 `정보 · 라이선스` 버튼 → 크레딧 팝업(`engine/ui/modal.gd`, `engine/scripts/main.gd`)에 `ACE Music (https://acemusic.ai)` 및 글꼴(Jua · Pretendard Bold SIL OFL 1.1)·제작 표기 추가.
