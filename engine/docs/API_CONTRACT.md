# 0.2.0-dev 데이터 계약 · 로컬 Mock

**이 문서는 기존 로컬 Mock 동작 기록이다.** Cloudflare Free 시험 API/D1 배포가 완료됐다. 실제 연동은 [엔진 API 연동 가이드](../../api/docs/ENGINE_INTEGRATION.md)와 [서버 API 계약](../../api/docs/API_CONTRACT.md)을 기준으로 한다. 기존 릴리스 빌드 차단 및 아래 호출명은 Mock 구현의 상태다.

| 호출 | 성공 | 실패 |
|---|---|---|
| MockApi.bootstrap() | player 스냅샷 | offline, expired, update |
| MockApi.register(nickname) | 파일 저장 후 player 스냅샷 | invalid, duplicate, blocked, save |
| MockApi.select_photo(photo_id) | 레벨 해금 검증 및 파일 저장 후 player 스냅샷 | invalid, save |
| MockApi.equip(id, replace) | 장갑 및 한도 검증 후 장착 목록 포함 player | invalid, limit, save |
| MockApi.purchase(id, key) / transaction(key) | 상품, 거래 전 체력, 지출, player. 모의 지연은 같은 키로 조회 | unavailable, save, unknown |
| MockApi.rest(amount, outcome, key) | 체력, 사용 횟수 포함 player | no_reward, save |
| MockApi.ranking(weekly) | 로컬 예시 기록에서 KST 월요일 기준 개인별 최고 운반량 집계 | 빈 목록·미참여·조회 실패를 시연 가능 |

거래 키와 영수증은 실행 중에만 보관한다. 재실행 시 확정된 체력·잔고·휴식 횟수와 이름·장착 목록을 복구한다. 미확정 거래의 서버 재조회와 영속화, 실제 광고 검증은 후속 작업이다. 26종 보유, 25개·60초 브리핑, 순위는 예시 데이터다.

- player는 registered, name, level, rank, health_pct, balance_krw, equipped_ids, photo_id, avatar_asset_id로 구성한다. 레벨 1, 체력 75, 잔고 1200, G00, 1A는 미리보기 데이터다.
- scripts/rules.gd에서 완성형 한글 음절·ASCII 영문·숫자 2~8자만 허용한다. 김반장·물류왕·몽듀 중복과 ‘금칙어’ 거절은 Mock 전용이다. 저장 실패 시 입력값을 유지한다.
- scripts/main.gd가 로딩 시도별 객체를 비교해 만료된 결과를 무시한다. 등록 중에는 확인 버튼과 편집을 잠근다. 성공 응답만 AppState.apply_player()에 전달하고 player_changed로 로비를 갱신한다.
- scripts/local_store.gd는 user://mock_player.json에 모의 사용자 상태, user://settings.json에 음소거를 저장한다. v1, 임시 파일 기록 후 교체, 테스트용 v0 변환과 손상 시 기본값 복구를 적용한다. 로컬 파일은 인증 근거로 사용할 수 없다.
- 백엔드 연결 시 계정·유일성·금칙어·revision·필수 업데이트·재시도 키 및 결과 조회 계약을 먼저 정한다. 거래·근무·실결제·광고는 이번 구현 범위 밖이다.
