# 물류왕 화면설계 HTML 운영

배포용 HTML은 [index.html](index.html)입니다. 같은 폴더에 `intro-approved-board.png`, `lobby-4c-board.png`, `lobby-poses-board.png`, `employee-profiles-board.png`, `employee-default-profile.png`를 함께 두면 인터넷 연결 없이 열립니다. 원본 이미지는 별도 PNG로 게시하고 빌더가 원본 ZIP에서 함께 복사합니다. GitHub 파일 화면에서는 HTML 소스가 보이므로 팀 열람에는 배포 사이트 주소를 사용합니다.

공유 주소: https://codyssey-prj-games.github.io/game_logis/Plan/

GitHub에는 `index.html`, `build_site.py`, 이 안내와 수정 원본 [web-src.zip](web-src.zip)을 함께 보관합니다. 저장소를 내려받아 처음 수정할 때는 `web-src.zip`을 `Plan` 폴더에 풀어 아래 구조를 복원합니다. 로컬 작업 폴더에 `web-src`가 이미 있으면 압축을 다시 풀지 않습니다.

```powershell
Expand-Archive -LiteralPath Plan/web-src.zip -DestinationPath Plan
```

## 현재 단계

1. 배포 틀 구성 완료: 목차, 화면 상태 전환, 화면 링크 복사, 인쇄.
2. #1 타이틀 v1.5(CUT 01·확정 시안·상태 테스트), #2 로비 v1.4(내 장비 말풍선 제거·포즈 3개 확대), #2-1 사원증 v1.6(지정 프로토타입 가로 카드·이름 중복 오류·직급표 2열)를 반영. 탕비실 연결 선반영 범위는 화면 근거 문구로 구분.
3. 다른 화면은 최신 반영·샘플·교체 대기 상태를 목차에서 확인.
4. 화면별 기획 수정 완료 시 해당 화면만 교체하고 다시 배포.

샘플은 구현 기준이 아닙니다. 기획 담당 작업에서 확정된 내용을 받아 HTML에 반영하며, 사용자가 이 채팅에서 기획 수정을 요청하고 답변으로 확정한 경우에는 해당 MD·개별 PDF·통합 PDF도 함께 갱신합니다. 브라우저 인쇄물은 공식 화면기획 PDF를 대체하지 않습니다.

공식 PDF: [인트로](물류왕_01_타이틀인트로_와이어프레임_기획안.pdf), [로비](물류왕_02_메인로비락커룸_와이어프레임_기획안.pdf), [사원증 상세](물류왕_02-1_사원증상세_와이어프레임_기획안.pdf), [통합 기획안](물류왕_화면기획_통합기획안.pdf). 각 화면 본문에도 다운로드 링크가 있습니다. HTML과 함께 최신 PDF·PNG를 게시합니다. `build_site.py`는 ZIP 원본의 이미지를 배포 폴더로 자동 복사하고 `--check`에서 바이트 일치를 검사합니다.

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
- 생성된 `index.html`, `web-src.zip`, 수정한 빌더·운영안내를 같은 커밋으로 업로드합니다. 빌드는 HTML과 원본 압축파일을 함께 갱신하며 `--check`는 둘 다 검사합니다.

원본 피드백 `01-planning/_피드백/screen-spec-v2.html`은 보존합니다. 배포용 단일 HTML에는 선택된 화면 파일만 포함되며 외부 스크립트·폰트 다운로드가 없습니다.
