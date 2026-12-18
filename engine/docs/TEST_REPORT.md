# 물류왕 검증 보고서 · 0.2.0-dev (12/18 인트로·로비·사원증 마감 + B01 BGM)

- 기준 환경: Windows · Godot `4.7.2.stable.official.ed1daf0bf` · Compatibility (OpenGL 3.3 · RTX 3090)
- 기준 원본: `main` 커밋 `62ad6f8` · 통합 기획안 `v2.2` (42쪽, `DEV-01~04`) · `Design/README.md`
- 테스트 격리: 자동 검사는 별도 QA `user://` 파일을 사용하며, 캡처는 Git 제외 경로(`.godot/qa/`)에만 저장합니다.

## 1. 최신 검증 결과 요약 (745/745 통과 · 실패 0건)

| 검사 항목 | 결과 | 검증 내용 |
|---|---:|---|
| 스크립트·씬·테마 파싱 (`parse.tscn`) | Pass 46/46 | 프로젝트 전체 스크립트·씬·테마 로드 (`hangul_ime.gd`, BGM·SFX Autoload 포함) |
| 도메인 규칙 (`rules.gd`) | Pass 140/140 | 로딩 4초 채움(`0%→100%`)·4초 탭/5초 자동 전환, 닉네임, 한글 IME 복원(10건), 오디오 11종 로드·루프 검증(`B01.ogg` + SFX 10종), 증명사진 16종(`Lv.1` 1종 + `Lv.2~6` 각 3종), 로비 포즈(`P01>P02>P03`), 장비·상품·휴식·랭킹 |
| 기본 흐름 (`flow.tscn`) | Pass 69/69 | 최초 등록·복귀, 음소거 유지, 저체력 `P01` 포즈·`P02` 쾌재·`P03` 콧노래 쿨타임, 출격 분기, 오프라인·지연·업데이트 |
| 8화면 조작·렌더링 (`screens.tscn`) | Pass 43/43 | 8개 화면 전환·로비 `$Mock` 텍스트 제거·사원증 `Lv.1` `1A` 1종 표시·이름 변경·장비·탕비실·브리핑·랭킹 |
| 그래픽 720×1280 (`graphics.tscn --all`) | Pass 223/223 | 81개 애셋(텍스트 버튼 16 PNG 재변환 포함) 로드·PSNR, 중복 텍스트 0건, 로비 `?`·하단 Mock 텍스트 제거, 증명사진 팝업·대표 캡처 26장 육안 검수 |
| 그래픽 630×1400 (`graphics.tscn --compact`) | Pass 112/112 | 9:20 세로 긴 화면 대응(안전영역·중앙 cover·배치) 및 캡처 16장 |
| 그래픽 960×1280 (`graphics.tscn --compact`) | Pass 112/112 | 3:4 태블릿 비율 대응 및 캡처 16장 |
| 오디오 11종 연동 및 볼륨 밸런스 | Pass | `BGM` 버스 `-9.0 dB` (`B01.ogg` 43.0s 루프) / `SFX` 버스 `-1.0 dB` (4-보이스 풀, `S03/S13/S14/S16/S17/S18/S21/S28/S29/S32` 개별 dB 보정·판정음 우선) |
| Android 실기기 · 패키지 · 실연동 | Not Run | 실기기 터치/48dp/노치/키보드/성능, APK/AAB 내보내기, 실제 서버·광고·C구역 작업장 |

### 화면별 그래픽 교체 확인 사항 (Phase 4-G)
- **`TITLE-01` v1.6**: 6컷 중앙 크롭·로고 도장(3번 컷 머리 겹침 회피 조정), 70% 지연 대사, 오류·재시도, 100% 전환, 음소거 확인. 첫 이름 등록 시 기본 로비 배경 + 딤 조합 적용.
- **`LOBBY-02` v1.6**: 미니 사원증 내 8자 이름·직급·체력·잔고, 우측 3아이콘, 좌우 태그(`라커룸 >`/`탕비실 >`), 2초 진입 대사(캐릭터 머리 겹침 회피), 체력 0/10/29/30/75/100% 분기·3색 게이지·점멸 및 해제 확인.
- **`BADGE-02-1` v1.6**: 일체형 스트랩 1개, 프로필·링, 이름 변경(중복 거절/취소/저장), 3줄 승급 안내, 샘플 QR 확대, 단일 `[✕]` 및 바깥 탭 닫기 확인. 사번 미정·잔고 미표시 유지.

## 2. 애셋 용량 및 메모리 측정

| 구분 | 원본 PNG | 채택 WebP | 비고 |
|---|---:|---:|---|
| Intro (22개) | 35,425,222 B | 4,108,642 B | 배경 6(q90) + UI 16(lossless) |
| Lobby (31개) | 20,818,133 B | 2,208,196 B | 배경 4(q90) + UI 27(lossless) |
| IdCard (28개) | 457,618 B | 265,928 B | UI 28(lossless) |
| **합계 (81개)** | **56,700,973 B** | **6,582,766 B** | **88.4% 절감** |

- **품질 검증**: 배경 10장 원본 대비 평균 PSNR `42.51 dB` (q90), UI 71개 RGBA 무손실 일치. Godot Import는 배경 lossy `0.94` / UI lossless 적용으로 전체 `.ctex` 합계 `41.58 MB → 8.00 MB` 절감.
- **데스크톱 측정치 (`720×1280`)**: 앱 생성~초기 5프레임 `142~161 ms`, 텍스처 메모리 카운터 첫 컷 `33.06 MB` / 로비 `46.78 MB` / 사원증 `56.54 MB` (로비 전환 시 인트로 배경 해제).

## 3. 재현 명령 (`engine/` 디렉터리에서 실행)

```powershell
# 기본 자동화 검증 (Headless)
godot --headless --import
godot --headless res://tests/parse.tscn
godot --headless --script res://tests/rules.gd
godot --headless --max-fps 60 res://tests/flow.tscn

# 렌더링 및 그래픽 회귀 검증 (캡처는 .godot/qa/에 저장)
godot --resolution 540x960 --max-fps 60 res://tests/screens.tscn -- --capture
godot --resolution 720x1280 --max-fps 60 res://tests/graphics.tscn -- --all
godot --resolution 630x1400 --max-fps 60 res://tests/graphics.tscn -- --compact
godot --resolution 960x1280 --max-fps 60 res://tests/graphics.tscn -- --compact
```

- **디버그 실행 옵션 예시**: `godot --path . -- --level=5 --health=29 --mock=purchase_delay`
  - 지원 `--mock=` 시나리오: `slow`, `timeout`, `offline`, `expired`, `update`, `save_failure`, `gear_failure`, `empty_gear`, `purchase_failure`, `purchase_delay`, `prepare_failure`, `rank_empty`, `unranked`, `rank_failure`

## 4. 변경 이력 및 코드 읽는 순서

- **이력 요약**: Phase 0~1(타이틀·로비 기반, 130건) → `0.2.0-dev`(8개 화면 Mock 연결, 255건) → Phase 4-G(Intro·Lobby·IdCard 81개 애셋 WebP 최적화·교체, 695건).
- **코드 진입점**: `scenes/main.tscn` 계층 → `scripts/main.gd` (`_boot`, `_tick`, `_confirm`, `_route`) → `scripts/loading_gate.gd` → `autoload/app_state.gd` → 각 화면 스크립트(`title.gd`, `lobby.gd`, `badge.gd`, `locker.gd`, `brief.gd`, `pantry.gd`, `result.gd`, `ranking.gd`).
- **관련 문서**: [화면 흐름](SCREEN_FLOW.md) · [애셋 매핑표](ASSET_MANIFEST.md) · [로컬 Mock 계약](API_CONTRACT.md) · [기획자 합의 요청](OPEN_QUESTIONS.md)
