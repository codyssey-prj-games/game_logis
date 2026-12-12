# 물류왕 화면설계 HTML 운영

## 최신 게시 범위 · 2026.12.13 사용자 지정

GitHub `Plan`에는 공유용 통합 HTML과 통합 기획안 PDF, HTML 열람에 필요한 시안 미리보기 이미지를 게시합니다. 개별 화면 MD/PDF는 로컬 편집·검수용으로 유지합니다. 디자이너의 원본 디자인 자료는 별도로 관리합니다.

배포용 HTML은 [index.html](index.html)입니다. 미리보기 PNG 5개는 아래 화면별 폴더에서 참조합니다. HTML과 `assets` 폴더의 상대 위치를 유지하면 인터넷 연결 없이 열 수 있습니다. 이미지 이동 시 HTML 경로도 함께 갱신하고 배포 화면을 확인한 뒤 이전 위치의 중복 파일을 정리합니다.

```text
Plan/
  index.html
  물류왕_화면기획_통합기획안.pdf
  assets/images/
    01-intro/
      intro-approved-board.png
    02-lobby/
      lobby-4c-board.png
      lobby-poses-board.png
    02-1-employee/
      employee-profiles-board.png
      employee-default-profile.png
```

공유 주소: https://codyssey-prj-games.github.io/game_logis/Plan/

기존 저장소의 운영 안내·빌더·소스 ZIP은 이번 이미지 정리에서 삭제하지 않습니다. 이후 게시 대상은 `04-workfiles/screen-spec-site/publish-files.json`을 따릅니다. 아래 빌드 설명은 로컬 제작 환경 기준입니다. 로컬 `web-src`가 이미 있으면 과거 게시 ZIP으로 덮어쓰지 않습니다.

## 현재 단계

1. 배포 틀 구성 완료: 목차, 화면 상태 전환, 화면 링크 복사, 인쇄.
2. #1 타이틀 v1.5(CUT 01·확정 시안·상태 테스트), #2 로비 v1.4(내 장비 말풍선 제거·포즈 3개 확대), #2-1 사원증 v1.6(지정 프로토타입 가로 카드·이름 중복 오류·직급표 2열)를 반영. 탕비실 연결 선반영 범위는 화면 근거 문구로 구분.
3. 다른 화면은 최신 반영·샘플·교체 대기 상태를 목차에서 확인.
4. 화면별 기획 수정 완료 시 해당 화면만 교체하고 다시 배포.

샘플은 구현 기준이 아닙니다. 기획 담당 작업에서 확정된 내용을 받아 HTML에 반영하며, 사용자가 이 채팅에서 기획 수정을 요청하고 답변으로 확정한 경우에는 해당 MD·개별 PDF·통합 PDF도 함께 갱신합니다. 브라우저 인쇄물은 공식 화면기획 PDF를 대체하지 않습니다.

공식 PDF는 [통합 기획안](물류왕_화면기획_통합기획안.pdf)만 GitHub에 게시합니다. 씬별 MD·개별 PDF는 로컬 편집/검수용으로 유지하며 업로드하지 않습니다. 각 화면의 PDF 링크도 통합본으로 연결합니다. HTML에 필요한 미리보기 이미지는 위 화면별 폴더로 관리합니다.

이름 중복 오류는 프로토타입의 예시 이름(김반장·물류왕·몽듀)으로 테스트합니다. 실제 계정 중복 조회·저장 유일성은 서버 연동 사항입니다. 인트로의 1.2초·6.2초 타이머와 상태 버튼도 검토용이며 실제 엔진 준비 완료 판정을 대체하지 않습니다. 확정된 로딩 지연 대사 5종과 기존 직급명은 유지합니다.

## 파일 구조

```text
Plan/
  index.html                  # 생성된 단일 HTML. 직접 수정하지 않음
  build_site.py               # Python 표준 라이브러리만 사용
  web-src.zip                 # 원본 폴더 묶음. 빌드 시 함께 갱신
  HTML_GUIDE.md
  web-src/
    manifest.json             # 화면 순서·상태·근거·버전
    template.html             # 공통 문서 틀
    assets/
      reference.css           # 피드백 HTML에서 가져온 서식
      site.css                # 공통 표시·모바일·인쇄 보완
      site.js                 # 목차·인쇄·링크·상태 버튼 처리
    screens/
      01-title/sample.html    # 화면별 내용
      01-title/sample.js      # 해당 샘플의 상태 전환
      ...
      02-5-ranking/waiting.html
```

## 한 화면을 최신 기획으로 교체

예를 들어 1번 타이틀이 확정되면:

1. `web-src/screens/01-title/screen.html`에 새 와이어프레임과 기능 설명을 작성합니다. 샘플의 요소 번호·문구·수치·상태를 확정 기획에 맞게 교체합니다.
2. 상태 전환이 필요하면 같은 폴더의 `screen.js`에 작성합니다. CSS가 추가되면 `screen.css`에 작성하고 해당 화면 안으로 범위를 제한합니다.
3. `manifest.json`에서 1번 항목의 `content`를 새 파일로 바꾸고, `script`와 `style`도 새 파일로 바꾸거나 필요 없으면 항목을 제거합니다.
4. 같은 항목의 `status`를 `updated`로 바꾸고 `version`, `updated`, `source`를 채웁니다. 근거는 확정된 문서명과 버전으로 적습니다. 미확정 정책을 확정으로 표기하지 않습니다.
5. 더 이상 참조하지 않는 해당 화면의 `sample.html`·`sample.js` 또는 `waiting.html`을 제거합니다. 다른 화면의 샘플은 유지합니다.
6. 문서의 `version`, `date`를 갱신하고 다음 명령을 실행합니다.

```powershell
python Plan/build_site.py
python Plan/build_site.py --check
```

프로젝트 루트에서 실행합니다. `Plan` 폴더 안에서는 `python build_site.py`로 실행해도 됩니다.

```json
{
  "number": "1",
  "title": "타이틀 & 인트로",
  "screen_id": "TITLE-01",
  "summary": "확정 기획에 맞는 화면 요약",
  "status": "updated",
  "version": "확정 문서 버전",
  "updated": "반영일",
  "source": "확정 문서명 · 버전",
  "content": "screens/01-title/screen.html",
  "script": "screens/01-title/screen.js"
}
```

`screen.html`에는 `<section>` 바깥의 공통 머리말·상태 배지·각주·`<script>`·`<style>`을 넣지 않습니다. 공통 틀에서 생성합니다. `id`는 화면 번호에 맞는 접두어를 사용해 중복을 피합니다.

상태 버튼 예시:

```html
<div class="state-tabs">
  <button type="button" class="state-tab active" data-preview-state="normal" aria-pressed="true">기본</button>
  <button type="button" class="state-tab" data-preview-state="name" aria-pressed="false">첫 이름 입력</button>
</div>
```

```javascript
registerPreview("1", (mode, root) => {
  root.querySelector("#title-name-popup").hidden = mode !== "name";
});
```

빌드 시 목차·현황·상태 배지·화면 링크를 함께 갱신합니다. 화면 순서, 중복 ID, 끊어진 내부 링크를 검사하며, 샘플 파일을 가리키는 화면을 `updated`로 바꾸면 오류로 중단합니다. 새 파일로 바꿔도 실제 내용이 맞는지는 기획 대조와 브라우저 검수로 확인해야 합니다.

## 배포 전 확인

- 교체 대상 화면과 기획의 번호·문구·수치·상태 분기가 일치하는지 확인합니다.
- 교체한 화면에 더미 내용·동작이 남아 있지 않은지 확인합니다.
- 다른 화면의 상태 전환, 목차, 화면 링크, 모바일 표시, 인쇄를 확인합니다.
- 게시 목록에 있는 `index.html`·통합 PDF·필요한 미리보기 이미지를 변경 범위에 맞춰 업로드합니다. 빌더와 소스 ZIP은 로컬에서 갱신합니다. `--check`로 로컬 HTML과 원본 압축파일을 검사합니다.

원본 피드백 `01-planning/_피드백/screen-spec-v2.html`은 보존합니다. 배포용 단일 HTML에는 선택된 화면 파일만 포함되며 외부 스크립트·폰트 다운로드가 없습니다.
