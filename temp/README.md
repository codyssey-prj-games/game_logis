# UI/UX 점검 정리 및 인게임 개선 시안

- 작성일: 2026-12-31
- 대상 저장소: `codyssey-prj-games/game_logis` (`main` 기준)
- 목적: UI/UX 관련 스킬·MCP 기준으로 웹 산출물과 Godot 4 게임 클라이언트의 잘된 부분/개선 필요 부분을 정리하고, 게임성을 해치는 핵심 인게임 화면(`#4 물류왕`, `#5 분류왕`)의 개선 시안을 보관합니다.

> **참고**: 본 문서는 검토·공유용 임시 정리 자료(`temp/`)이며, 확정 기획/디자인 원본을 대체하지 않습니다.

---

## 1. 활용한 UI/UX 관련 스킬 및 MCP

| 구분 | 이름 | 활용 기준 / 적용 여부 |
|---|---|---|
| **스킬** | `a11y-debugging` | web.dev 기반 접근성 감사(시맨틱 HTML, ARIA, 포커스·키보드, 터치 타깃 48×48px, 색상 대비 WCAG AA 4.5:1) → **적용** |
| **스킬** | `modern-web-guidance` | 최신 HTML/CSS/JS 베스트 프랙티스(`accessibility`, `form-factor-adaptation`, `color`) → **적용** |
| **스킬** | `web-app-development` | 타이포그래피·시각 위계·반응형 레이아웃·마이크로 인터랙션·SEO/메타 기준 → **적용** |
| **스킬** | `chrome-devtools` | MCP 기반 Lighthouse·접근성 트리·DOM/CSS 검사 및 스크린샷 → **적용** |
| **MCP** | `chrome-devtools-plugin` | 실제 Chromium 렌더링으로 웹 페이지 3종 감사 → **적용** |
| *기타* | `flutter` MCP / `flutter-*-layout` | Flutter 전용으로 현재 스택(Godot 4 + 정적 HTML)과 무관 |
| *미설치* | Godot / Figma 전용 스킬·MCP | `engine/docs/TEST_REPORT.md`에 언급된 `/godot-animation`, `/game-ui-ux`나 Godot Editor MCP는 점검 환경에 없어 게임 클라이언트는 코드·문서·원본 PNG 기준으로 점검함 |

---

## 2. 웹 산출물 점검 결과 (`chrome-devtools-plugin` + Lighthouse)

### 잘된 부분
- **접근성 점수 최상위**: `dashboard.html` **98점**, `api/docs/overview.html` **100점**, `Plan/demo/index.html` **100점** (Agentic Browsing 모두 100점).
- **색상 대비 양호**: `dashboard.html`·`api/docs/overview.html` 샘플 요소에서 WCAG AA(4.5:1) 미달 **0건**.
- **모바일 오버플로 없음**: `dashboard.html`은 375×812 폭에서 가로 전체 스크롤 오버플로 없음(`scrollWidth: 375`).
- **내비게이션·테이블 기본기**:
  - `dashboard.html`: `<nav aria-label="대시보드 메뉴">`, `aria-current="page"`, 상단 탭 높이 **49px**(48px 기준 충족), 가짜 버튼(`div[onclick]` 등) **0건**.
  - `api/docs/overview.html`: `header`/`nav`/`main`/`footer` 랜드마크와 `h1 → h2 → h3` 헤딩 순서가 깔끔하며 6개 테이블 모두 `<th scope>` 지정됨.
  - `Plan/demo/index.html`: `viewport-fit=cover`, `@media (prefers-reduced-motion: reduce)`, `:focus-visible`, `aria-live` 5곳, `role="dialog"` 1곳 적용.
  - `Plan/index.html`: `lang="ko"`, `title`, `viewport`, `meta description` 정상 구비.

### 개선이 필요한 부분

| 대상 | 항목 | 실측 근거 | 개선 방향 |
|---|---|---|---|
| `dashboard.html` | **헤딩 계층 건너뜀** (`heading-order` 실패) | `<h1>`("물류왕 프로젝트 현황") 바로 다음이 `<h3>`("기획", "디자인", …) | 영역 카드 제목을 `<h2>`로 올리거나 상위에 `<h2>` 섹션 제목 추가 |
| `dashboard.html` | **테이블 접근성 속성 누락** | 11개 테이블 **전부** `<th scope>`·`<caption>`/`aria-label` 없음 | 헤더에 `scope="col"`/`"row"`와 `<caption>` 또는 `aria-label` 추가 |
| `dashboard.html` | **작은 터치 타깃 (13건)** | 역할 필터 버튼(`전체/기획/디자인/엔진/API/개발`) 높이 **31px**, 일부 링크 **15~18px** | 버튼 `min-height: 44px`(권장 48px) 및 인라인 링크 터치 여백 확대 |
| `dashboard.html` | **모바일 탭바 스크롤 단서 부재** (375px 시각 확인) | `.tabs .wrap { overflow-x: auto }`로 6·7번째 탭(`화면별 상세`, `게임성`)이 잘려 보임 | 우측 페이드 그라디언트·화살표 등 스크롤 가능 힌트 추가 |
| `dashboard.html` | **모바일 시각 위계·줄바꿈** (375px 시각 확인) | 상단 리드 문단이 굵은 글씨로 6줄 차지, `엔진` 카드의 `게임 화면 (시험판)`·`결정 완료` 콜아웃 `규칙·로직 결정표 보기`가 어색하게 줄바꿈됨 | 리드 문단 굵기/크기 완화, `word-break: keep-all`·여백 조정 |
| `api/docs/overview.html` | **테이블 `<caption>`, `<nav>` 라벨, 터치 타깃** | 테이블 6/6 `caption` 없음, `<nav>` `aria-label` 없음, 상단 내비 링크 높이 **23~25px** (총 14건 미달) | 각 `<table>`에 제목 연결, `<nav aria-label>` 지정, 링크 패딩 확대 |
| `Plan/demo/index.html` | **`<h1>` 부재·버튼 높이** | `<h1>` 없이 `<h2>`("첫 출근 브리핑") 1개만 존재, `소리 켜짐` 버튼 높이 **38px** | 메인 제목 `<h1>` 지정(또는 시각 숨김 `<h1>`), 버튼 높이 44~48px로 상향 |
| **웹 3종 공통** | **메타 설명·404·모션/포커스** | 3종 모두 `meta description` 없음(SEO 90), 콘솔 **404 리소스 오류** 1건, `dashboard`·`overview`에 `prefers-reduced-motion`·`:focus-visible`·스킵 링크 없음 | `<meta name="description">`, favicon 등 404 해소, `:focus-visible` 링 및 모션 감소 미디어 쿼리 추가 |

*(참고: `Plan/demo/index.html` 스크린샷 캡처는 타임아웃으로 미완료되어 Lighthouse·DOM·CSS 결과만 근거로 삼았습니다.)*

---

## 3. Godot 4 게임 클라이언트(`engine/`) 일반 UI/UX·접근성 점검

### 잘된 부분
- **해상도·안전영역 대응**: `engine/ui/page.gd`의 `stage_canvas()` / `safe_canvas()`가 10곳에서 일관되게 사용되며, 3개 비율(`630×1400`, `720×1280`, `960×1280`) 검증을 통과(`engine/docs/TEST_REPORT.md`).
- **오디오 피드백 통일**: BGM 3종·SFX 20종 총 `play_sfx()` **130개 호출 지점** 연결, 실패(`S18`)·닫기(`S03`)·확인(`S04`)·클릭(`S05`) 규칙 통일.
- **한글 입력(IME)·기본 가독성**: `engine/ui/modal.gd`의 한글 IME 조합 보호 로직, `engine/ui/theme.tres` 기본 `28px`·한글 폰트 폴백, `AUTOWRAP_WORD_SMART` 11곳 적용.
- **모달 입력 격리·오류 처리**: `engine/ui/page.gd`의 `freeze_input()`으로 배경 입력 차단, `modal.gd` 초기 포커스(`grab_focus`) 및 실패 시 재시도 복귀 처리.

### 개선이 필요한 부분
1. **P0 · 설정의 "진동" 토글이 실제 햅틱과 미연결**
   - `engine/autoload/app_state.gd`와 `engine/ui/modal.gd`에 진동 ON/OFF 토글·저장이 구현되어 있으나, `engine/` 전체(`tests/` 제외)에서 `Input.vibrate_handheld` 등 실제 진동 호출이 **0건**입니다. 오분류·교대·만차·스위치 등 핵심 이벤트에 `AppState.vibrate()` 헬퍼를 연결하거나 출시 전 옵션을 정리해야 합니다.
2. **P1 · `#7 랭킹` 상단 1·2행 탭 버튼 크기·모양 불일치 (미해결)**
   - `engine/docs/DESIGN_FEEDBACK.md` 기록과 동일하게 기간 탭(`active` 92px vs `default` 85px)과 카테고리 탭(`active` 80px vs `default` 73px)의 높이·상단 여백·트랙 높이가 달라 비활성 탭이 꺼져 보입니다.
3. **P1 · 키보드·게임패드 포커스 표시 제거 (`StyleBoxEmpty` 37건)**
   - `engine/ui/skin.gd:26`와 `badge.gd`, `locker.gd`, `growth.gd`, `brief.gd` 등 **37곳**에서 `focus` 스타일을 `StyleBoxEmpty.new()`로 덮어써 비터치 입력 시 현재 포커스를 알 수 없습니다.
4. **P2 · 색상 토큰 분산 (하드코딩 Hex 181종) 및 `17px` 예외**
   - `engine/` GDScript 전반에 고유 `Color("...")`가 **181개** 흩어져 있습니다. `skin.gd`에 시맨틱 컬러 토큰으로 통합하면 대비 일관성 관리가 수월합니다.
   - `18px` 하한 원칙 대비 `engine/ui/modal.gd:452`(비-tall `version_label` `17px`), `engine/scripts/lobby.gd:144`(`lv == 4` 비-big 배지 `17px`) 예외가 남아 있습니다. *(참고: `engine/ui/icons.gd:139`는 폴백 아바타 텍스트 `maxi(14, ...)`)*
5. **P2 · 모션 감소(Reduced Motion) 옵션 부재**
   - `engine/`에 `reduced_motion` 설정/분기가 **0건**입니다.

---

## 4. 게임성을 해치는 인게임 UI/UX 문제점 & 개선 시안

### 🔴 #4 물류왕 (Outbound) — 가장 시급

#### 확인된 문제점
1. **다음 상자 예고(Queue) 부재** (`engine/scripts/outbound.gd:1107-1139`): 상단 게이트에서 나올 때까지 다음 순서를 미리 볼 수 없어, `×2 가속`·폭주 중 선판단이 불가능하고 단순 반응 반복에 머무릅니다.
2. **도크 도형 표지(`● ▲` / `■ ★`) 위치가 너무 낮음** (`engine/scripts/outbound.gd:586-595`): 트럭 운전석 지붕(하단)에 작게(`52px`) 붙어 있어, 시선이 고정되는 중앙 분기점에서 매번 아래까지 내려다봐야 합니다.
3. **`×2 가속` 버튼 위치·히트박스 충돌** (`engine/scripts/outbound.gd:686`, `807-810`): 우측 분기 레일 위에 떠 있으며 `_boost_hit_rect()`가 사방 `+26px` 확장되어 **196×196px** 거대 영역을 잡습니다. 오른쪽을 급히 탭할 때 레일 전환 대신 가속이 눌리거나 엄지가 화면을 가리기 쉽습니다.
4. **좌측 김반장 카드의 상시 공간 점유** (`engine/scripts/outbound.gd:654-674`): 말풍선이 꺼져 있을 때도 좌측 `176×198px`를 차지해, 다음 상자 예고나 표지판 자리를 막습니다.
5. **피드백 정보 누락** (`engine/scripts/outbound.gd:1271`, `1287-1291`): 오분류 시 가속이 자동 해제되지만 문구는 `"오분류!\n연속 종료"`뿐이라 **`가속 해제!`** 이유가 보이지 않습니다. 또한 5연속 보너스(`+₩1,000`)까지 몇 개 남았는지 상시 게이지가 없습니다.

#### 개선 시안 (`outbound_ux_redesign.jpg`)
![#4 물류왕 UI/UX 개선 시안](outbound_ux_redesign.jpg)

- **상단 HUD 통합**: `목표`·`남은 시간`·`체력` + **`연속 3/5 · +₩1,000`** 5칸 콤보 게이지 상시 표시
- **좌측 `다음 상자` 예고 큐(3개)**: 김반장 상시 카드 대신 실제 판단에 쓰이는 예고 패널 배치(김반장은 코칭·폭주 시에만 미니 팝업)
- **분기점 눈높이 도형 표지판**: `1번 (● ▲)` / `2번 (■ ★)`을 레일 바로 옆으로 올려 시선 이동 제거
- **하단 분리 조작 도크**: 트럭·레일과 완전히 분리된 넓은 **`⇄ 레일 전환` (`벨트 탭 가능`)** + 우측 독립 **`×2 가속` (`길게 누르기`)** 버튼으로 오터치·엄지 가림 해소

---

### 🟡 #5 분류왕 (Sorting) — 판정 버그 수준 이슈 포함

#### 확인된 문제점
1. **인접 트럭 드롭 히트박스 74px 겹침 (억울한 오분류 유발)** (`engine/scripts/sorting.gd:751-756`):
   - 실제 트럭 PNG의 불투명 폭은 720p 환산 **`164px`**(`279/384 × 226`)로 시각적으로는 겹치지 않습니다.
   - 그러나 드롭 판정은 투명 여백이 포함된 전체 `226px`에 `.grow(10.0)`을 적용해 히트박스 폭이 **`246px`**가 됩니다.
   - 720p 기준 트럭 중심 간격이 `172px`(`0.239 × 720`)이므로 **인접 트럭끼리 약 74px 겹치며**, `for i in 4`가 왼쪽 트럭을 먼저 반환해 오른쪽 트럭의 왼쪽 가장자리에 놓아도 왼쪽 트럭 오분류로 처리됩니다.
2. **드롭 속도 하한 위반 시 무음 취소** (`engine/scripts/sorting.gd:848-850`): 너무 빨리 놓은 드롭이 안내·효과음 없이 조용히 취소돼 터치 씹힘처럼 느껴집니다.
3. **보너스·전략 정보의 시선 분리** (`engine/scripts/sorting.gd:826-828`): `4개+ 묶음 보너스 (+₩1,000)` 안내가 손가락과 먼 맨 아래 `GuideBar`에만 표시되고, `PERFECT`(4드롭 이하)·`묶음 최대 한도` 상시 칩, 드래그 중 목적지 트럭 하이라이트, 보드 밖 취소 경계가 약합니다.

#### 개선 시안 (`sorting_ux_redesign.jpg`)
![#5 분류왕 UI/UX 개선 시안](sorting_ux_redesign.jpg)

- **상단 전략 칩 추가**: **`PERFECT 2/4 드롭`**·**`묶음 최대 6개`**를 체력바 옆에 상시 배치
- **시선 위치 플로팅 배지 + 보드 밖 취소**: 손가락/경로 끝에 **`5/6 · +₩1,000!`** 보너스 상태를 바로 띄우고, 테이블 외곽 점선과 **`보드 밖 취소`** 힌트 제공
- **목적지 트럭 단독 강조 & 구획 분리**: 드래그 중인 **`과일`** 트럭만 발광 테두리+낙하 화살표로 강조하고 나머지 3대는 살짝 어둡게 처리, 주차 구획선을 선명히 나눠 드롭 경계를 직관화

*(참고: 시안 이미지의 트럭은 적재함이 아래쪽을 향하도록 그려져 있습니다. 실제 엔진 반영 시에는 기존 트럭 스프라이트 방향을 유지하면서 **히트박스 폭을 실제 불투명 영역 기준으로 자르거나 중심점 최단 거리(`nearest bay`) 판정**으로 고치는 것이 안전합니다.)*

---

## 5. 권장 우선순위

1. **즉시(P0)**:
   - `#5 분류왕` 트럭 히트박스 74px 겹침 수정(불투명 폭 기준 또는 중심점 최단 거리) 및 드롭 속도 하한 위반 시 피드백 추가
   - `#4 물류왕` 오분류 시 **`가속 해제!`** 피드백 문구 표시
   - 엔진 설정 `진동` 토글과 실제 햅틱(`AppState.vibrate`) 연동 여부 결정 및 구현
2. **단기(P1)**:
   - `#4 물류왕` 다음 상자 예고 큐·분기점 눈높이 도형 표지판·하단 분리 조작 도크 시안 검토 및 반영
   - `#5 분류왕` 목적지 트럭 하이라이트·플로팅 보너스 배지·상단 `PERFECT`/묶음 한도 칩 검토
   - `engine/docs/DESIGN_FEEDBACK.md`의 `#7 랭킹` 상단 탭 애셋 통일
   - `dashboard.html` 헤딩 순서(`h1→h2`)·테이블 `scope`/`caption`·모바일 탭 스크롤 힌트·필터 버튼 `44px+` 개선
3. **중기(P2)**:
   - 웹 3종 `meta description`·404 리소스·`:focus-visible`·`prefers-reduced-motion` 보강
   - Godot `skin.gd` 색상 토큰화·포커스 표시 복원·모션 감소 옵션 검토
