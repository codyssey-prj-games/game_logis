# API 역할

작업 범위는 공통 작업 기준의 [엔진·API 역할 분리](../doc_for_ai/WORKING_STANDARD.md#엔진api-역할-분리)를 따른다.

시작 전에 [상위 공통 지침](../AGENTS.md), [공통 작업 기준](../doc_for_ai/WORKING_STANDARD.md), [논리 검토 및 결정 목록](../doc_for_ai/GAME_LOGIC.md), [정합성 현황](../doc_for_ai/AUDIT.md), [엔진 API 연동 가이드](docs/ENGINE_INTEGRATION.md), [API 계약](docs/API_CONTRACT.md), [저장 규칙](docs/SAVE_AND_RECOVERY.md), [DB·인프라](docs/DATA_MODEL.md)를 읽는다.

기획의 확정 상태를 확인하고 서버 권한, 중복 처리, 트랜잭션, 정산·재조회·동시 기기 처리를 구현한다. 응답 필드·오류·규칙 버전 변경은 엔진과 계약을 맞추고 테스트하며 엔진 API 연동 가이드도 동기화한다. 실제 Cloudflare 리소스 생성·공개 배포는 별도 실행 작업으로 진행한다.

- 자동 현황은 api/docs/README.md의 GET/POST 경로 목록을 src/index.ts의 라우팅 선언과 비교하고 migration의 테이블 선언을 집계한다. 디스패처 구조가 바뀌면 공통 담당자에게 집계 기준 영향을 전달하며 서버 배포·실제 테스트 결과는 별도로 기록한다.
