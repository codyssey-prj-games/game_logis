# 물류왕 프론트엔드
- 작업 범위는 공통 작업 기준의 [엔진·API 역할 분리](../doc_for_ai/WORKING_STANDARD.md#엔진api-역할-분리)를 따른다.
- 작업 시작 전 상위 AGENTS.md, doc_for_ai/WORKING_STANDARD.md, GAME_LOGIC.md, AUDIT.md를 실제로 읽는다. API 연동 작업을 받으면 먼저 [엔진 API 연동 가이드](../api/docs/ENGINE_INTEGRATION.md)를 반드시 읽고 그 안의 [API 계약](../api/docs/API_CONTRACT.md), [저장·복구](../api/docs/SAVE_AND_RECOVERY.md), [DB 구조](../api/docs/DATA_MODEL.md)를 대조한다. 이 기준 문서와 Plan PDF 및 해당 승인 디자인은 읽기 범위에 포함된다.
- 기준은 최신 승인 `Plan/물류왕_화면기획_통합기획안.pdf`, `Plan/index.html`, `Design/README.md`, 공통 기준 및 API 계약이다. `engine/docs/`는 엔진 현재 구현·시연 기록이다. 작업 시작 전 버전과 변경 이력을 대조한다.
- engine/ 안에서만 작업한다. 기획과 명시적으로 지정받은 디자인 원본은 읽기 전용이다. 이미지 보드 복사, 임의 애셋 폴더 생성, 상위·형제 폴더에서는 이 지침에 명시한 공통·기획·디자인·API 기준 자료와 엔진 연동 가이드에 연결된 시험 코드 및 서버 판정 코드(`api/tests/integration.mjs`, `api/src/game.ts`, `api/src/shift.ts`)를 읽기 전용으로 참조한다.
- Godot 4 일반판과 GDScript를 사용한다. Mock과 확정 데이터를 구분한다. 검증 방법은 docs/TEST_REPORT.md에 기록한다.
- 현재 구현은 기획 8개 화면의 로컬 Mock 단계이며 API 시험 서버는 배포 및 원격 검증 완료 상태다. 사용자에게 엔진 API 연동 작업을 받으면 위 가이드에 따라 요청 범위에서 실제 연결 및 검증을 진행한다. 실제 작업장 신규 구현, 의존성 추가, 실광고·결제·외부 공유·배포·push는 요청 범위에 따라 진행한다.

- 자동 현황은 engine/scenes의 지정 .tscn 파일과 디자인 원본에 대응하는 WebP를 집계한다. 새 화면의 씬 경로나 이름을 변경하면 공통 담당자에게 집계 기준 영향을 전달하고, 실제 실행·API 연동·회귀 테스트 증거는 docs/TEST_REPORT.md에 기록한다.
