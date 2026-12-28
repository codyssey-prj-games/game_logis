extends RefCounted
## 검토용 데이터. 수치 미정인 항목은 null을 유지한다.
const RANKS := ["물류 인턴 아조씨", "일당 털린 전설", "돋보기 낀 독사", "C구역 노련한 아조씨", "양띠 물류 고인물", "물류왕"]
const PROMOTIONS := [
	{"level": 1, "target": 0, "slots": 2, "unlock": "장착 2개"},
	{"level": 2, "target": 25, "slots": 2, "unlock": "프로필 3종 추가"},
	{"level": 3, "target": 100, "slots": 3, "unlock": "장착 3개 · 프로필 3종"},
	{"level": 4, "target": 300, "slots": 3, "unlock": "프로필 3종 추가"},
	{"level": 5, "target": 900, "slots": 4, "unlock": "장착 4개 · 프로필 3종"},
	{"level": 6, "target": 2500, "slots": 4, "unlock": "왕관 프로필 3종 · 최고 직급", "extra": "통합 한 판 110개 이상 · 오분류 5회 이하"},
]
const PHOTO_VARIANTS := ["A", "B", "C"]
const TYPES := {"H":"모자", "F":"얼굴", "G":"장갑", "S":"신발", "T":"도구"}
const EFFECTS := {"H":"시간 연장", "F":"시간 연장", "G":"체력 소모 감소", "S":"체력 소모 감소", "T":"적재량 증가"}
const GEAR := {
	"G00": "빨간 코팅 목장갑",
	"G06": "흰색 기본 면목장갑",
	"G01": "핑크 하트 몽실 털장갑",
	"G02": "반창고 반장갑(뚫림)",
	"G03": "번쩍 기사님 가죽장갑",
	"G04": "레이스 김장 고무장갑",
	"G05": "말랑 냥발 젤리 장갑",
	"G07": "초록 때밀이 이태리타월 장갑",
	"H00": "청록 작업 캡",
	"H06": "노랑 안전모",
	"H07": "흰색 반장 안전모",
	"H08": "물류왕 황금 왕관",
	"H01": "꽥꽥 오리 인형 모자",
	"H02": "한여름 택배 산타 모자",
	"H03": "무지개 프로펠러 캡",
	"H04": "찜질방 양머리 수건",
	"H05": "꼬끼오 닭벼슬 모자",
	"H09": "택배박스 기사 투구",
	"F00": "반무테 노안 안경",
	"F06": "투명 작업 보호 고글",
	"F07": "카리스마 보스 선글라스",
	"F08": "현장 지휘 헤드셋",
	"F01": "시계장인 루페 고글",
	"F02": "왕눈이 병뚜껑 돋보기",
	"F03": "꽥꽥 오리입 마스크",
	"F04": "전술 중무장 방독마스크",
	"F05": "가짜 왕코·콧수염 안경",
	"F09": "눈 그린 졸음 위장 안대",
	"S00": "기본 노랑끈 남색 작업화",
	"S06": "노랑 안전 장화",
	"S01": "꽃자수 아기 꼬까신",
	"S02": "강철코 안전 작업화",
	"S03": "LED 반짝이 고무신",
	"S04": "흰양말 국룰 슬리퍼",
	"S05": "핑크 곰돌이 털 실내화",
	"S07": "물류 폭주 힐리스 운동화",
	"T00": "기본 노랑 테이프 커터",
	"T06": "기본 바코드 스캐너",
	"T07": "현장 무전기",
	"T08": "배송 확인 클립보드",
	"T01": "황금 보석 테이프 커터",
	"T02": "택배 압축 뿅망치",
	"T03": "공룡 집게 팔(택배집게)",
	"T04": "고무닭 레이저 스캐너",
	"T05": "초강력 진공 뚫어뻥",
	"T09": "효자손 택배 갈고리",
	"T10": "초대형 빨간 김장 다라이",
	"T11": "엄마표 등짝 스매싱 파리채",
	"T12": "마트 미니카트",
	"T14": "4단 은색 철가방",
	"T15": "문어발 집게봉",
	"T16": "부적 핸드파렛트",
	"T17": "고물상 초대형 말굽자석",
	"T18": "파란 2륜 리어카",
}
## 전체 54종 [가격(KRW), 효과 수치] — trial-api-2026-12-27 (DECISIONS.md / 0007_decisions.sql)
const GEAR_TRIAL := {
	"G00": [0, 0], "G06": [4000, 2],
	"G01": [9000, 4], "G02": [23000, 6], "G03": [49000, 8], "G04": [79000, 9], "G05": [129000, 10], "G07": [179000, 11],
	"H00": [7000, 1], "H06": [30000, 3], "H07": [135000, 5], "H08": [490000, 8],
	"H01": [15000, 2], "H02": [35000, 3], "H03": [79000, 4], "H04": [159000, 5], "H05": [319000, 7], "H09": [230000, 6],
	"F00": [30000, 3], "F06": [13000, 2], "F07": [67000, 4], "F08": [135000, 5],
	"F01": [8000, 1], "F02": [15000, 2], "F03": [35000, 3], "F04": [79000, 4], "F05": [159000, 5], "F09": [239000, 6],
	"S00": [15000, 3], "S06": [55000, 7],
	"S01": [45000, 6], "S02": [79000, 8], "S03": [139000, 10], "S04": [229000, 12], "S05": [349000, 14], "S07": [285000, 13],
	"T00": [19000, 1], "T06": [20000, 1], "T07": [72000, 2], "T08": [70000, 2],
	"T01": [22000, 1], "T02": [85000, 2], "T03": [189000, 3], "T04": [389000, 4], "T05": [690000, 5],
	"T09": [88000, 2], "T10": [399000, 4], "T11": [25000, 1], "T12": [195000, 3], "T14": [175000, 3],
	"T15": [199000, 3], "T16": [650000, 5], "T17": [370000, 4], "T18": [890000, 6],
}
const GEAR_UNLOCK_LEVEL := {
	"H00": 2, "H06": 3, "H07": 5, "H08": 6,
	"F00": 4, "F06": 3, "F07": 4, "F08": 5,
	"S06": 3,
	"T00": 2, "T06": 2, "T07": 4, "T08": 4, "T14": 4, "T16": 5, "T17": 5,
}
const GEAR_TAGS := {
	"G00": "기본 착장", "G06": "Lv.1~2 프로필",
	"H00": "Lv.2 프로필", "H06": "Lv.3 프로필", "H07": "Lv.5 프로필", "H08": "Lv.6 물류왕",
	"F00": "Lv.4 프로필", "F06": "Lv.3 프로필", "F07": "Lv.4~6 프로필", "F08": "Lv.5 프로필",
	"S00": "로비 기본", "S06": "현장 장비", "S02": "현장 장비",
	"T00": "Lv.2 프로필", "T06": "Lv.2 프로필", "T07": "Lv.4 프로필", "T08": "Lv.4~5 프로필",
}
const GEAR_ORDER := {
	"G": ["G00", "G06", "G01", "G02", "G03", "G04", "G05", "G07"],
	"H": ["H00", "H06", "H07", "H08", "H01", "H02", "H03", "H04", "H05", "H09"],
	"F": ["F00", "F06", "F07", "F08", "F01", "F02", "F03", "F04", "F05", "F09"],
	"S": ["S00", "S06", "S01", "S02", "S03", "S04", "S05", "S07"],
	"T": ["T00", "T06", "T07", "T08", "T01", "T02", "T03", "T04", "T05", "T09", "T10", "T11", "T12", "T14", "T15", "T16", "T17", "T18"],
}
const WATER_STEPS_PCT := [10.0, 4.0, 1.6]
const PRODUCTS := {
	"snack-1": {"name":"물", "group":"기본", "price":0, "recovery":10, "water":true, "icon":"snack.s01"},
	"snack-2": {"name":"믹스커피", "group":"기본", "price":2500, "recovery":5, "icon":"snack.s02"},
	"snack-3": {"name":"바나나우유", "group":"기본", "price":7500, "recovery":17, "icon":"snack.s03"},
	"snack-4": {"name":"초코바", "group":"기본", "price":6000, "recovery":13, "icon":"snack.s04"},
	"snack-5": {"name":"크림빵", "group":"기본", "price":9000, "recovery":21, "icon":"snack.s05"},
	"snack-6": {"name":"컵라면", "group":"기본", "price":10000, "recovery":24, "icon":"snack.s06"},
	"snack-7": {"name":"닭가슴살", "group":"기본", "price":14000, "recovery":34, "icon":"snack.s07"},
	"snack-8": {"name":"왕소시지", "group":"기본", "price":7500, "recovery":17, "icon":"snack.s08"},
	"snack-9": {"name":"프로틴바", "group":"기본", "price":12000, "recovery":29, "icon":"snack.s09"},
	"snack-10": {"name":"에너지드링크", "group":"기본", "price":14000, "recovery":34, "icon":"snack.s10"},
	"snack-11": {"name":"소주", "group":"술", "price":12500, "recovery":45, "icon":"snack.s11"},
	"snack-12": {"name":"맥주", "group":"술", "price":12500, "recovery":45, "icon":"snack.s12"},
	"snack-13": {"name":"오징어", "group":"안주", "price":7500, "recovery":17, "icon":"snack.s13"},
	"snack-14": {"name":"육포", "group":"안주", "price":10000, "recovery":24, "icon":"snack.s14"},
	"snack-15": {"name":"매운 닭발", "group":"안주", "price":16000, "recovery":39, "icon":"snack.s15"},
	"snack-16": {"name":"뽁뽁이 젤리", "group":"병맛", "price":3500, "recovery":7, "icon":"snack.s16"},
	"snack-17": {"name":"택배박스 케이크", "group":"병맛", "price":19500, "recovery":48, "icon":"snack.s17"},
	"snack-18": {"name":"안전모 푸딩", "group":"병맛", "price":9000, "recovery":21, "icon":"snack.s18"},
	"snack-19": {"name":"왕주먹 주먹밥", "group":"병맛", "price":16000, "recovery":39, "icon":"snack.s19"},
	"snack-20": {"name":"김반장 분노맛 껌", "group":"병맛", "price":5000, "recovery":11, "icon":"snack.s20"},
}
const SHIFT := {
	"target": 80, "duration": 120,
	"first_target": 20, "first_duration": 30,
	"second_target": 15, "second_duration": 30,
}
const TOP_CHALLENGE := {"delivered": 110, "max_misses": 5}
const GROWTH_GOALS := {
	"stamina": {"targets": [7, 6, 5, 4], "unit": "%p", "better": "lower"},
	"income": {"targets": [100000, 120000, 140000, 160000], "unit": "krw", "better": "higher"},
	"speed": {"targets": [50, 40, 30, 20], "unit": "sec", "better": "lower"},
	"accuracy": {"targets": [5, 3, 1, 0], "unit": "miss", "better": "lower"},
}
const BOSSES := [
	{"level": 1, "name": "김반장", "job": "현장 반장", "portrait": "brief.boss_lv1"},
	{"level": 2, "name": "박주임", "job": "물류 주임", "portrait": "brief.boss_lv2"},
	{"level": 3, "name": "최대리", "job": "현장 대리", "portrait": "brief.boss_lv3"},
	{"level": 4, "name": "정과장", "job": "운영 과장", "portrait": "brief.boss_lv4"},
	{"level": 5, "name": "오센터장", "job": "물류 센터장", "portrait": "brief.boss_lv5"},
	{"level": 6, "name": "황회장", "job": "그룹 회장", "portrait": "brief.boss_lv6"},
]
const LINES := [
	"형님, 팔뚝에 ‘王’ 자 떼고 송장 숫자부터 봅시다!",
	"눈 찡그리셔도 숫자 안 커집니다. 60초 안에 눈 뜨십쇼!",
	"힘자랑은 금물! 오늘 젖은 박스도 섞여 있습니다.",
	"어제 일당 깎인 거 잊으셨죠? 오늘 실수하면 진짜 잔고 텅장 됩니다.",
	"형님, 벨트는 눈치 안 봅니다. 번호부터 맞추십쇼!",
	"카트 바퀴가 삐걱거려도 진정하시고, 한 번만 휙 돌려주십쇼!",
	"오~ 돋보기 쓰시니 눈빛이 독사네! 이제 안 틀리시죠?",
	"장비빨 제대로 세우셨네! 오늘 박스 뚝배기 다 깨봅시다.",
	"장비 믿다 타이머 놓칩니다. 손목 스냅도 살려주세요!",
	"젖은 박스 앞에서 숨 참는 폼, 거의 해녀십니다. 가시죠!",
	"이제 카트 소리만 듣고도 각 나오시죠? 오늘도 칼마감!",
	"아조씨 손놀림이 벨트보다 빠릅니다. 실수만 조심하십쇼!",
	"47세 양띠 고인물 출격! 오늘도 손에 익은 대로 쭉쭉 가시죠.",
	"고인물 형님이면 젖은 박스도 끝!",
	"C구역 기록 코앞입니다. 오늘 전설 한 번 써보십쇼!",
	"C구역 물류왕 납시오! 오늘 판도 시원하게 말아주십쇼!",
	"팔에 새긴 ‘王’ 자가 이제야 제 주인을 만났네요. 가시죠!",
	"이 구역에선 물류왕님 말씀이 곧 송장입니다. 출격!",
]


static func gear_price(id: String) -> Variant:
	return GEAR_TRIAL[id][0] if GEAR_TRIAL.has(id) else null


static func gear_amount(id: String) -> Variant:
	return GEAR_TRIAL[id][1] if GEAR_TRIAL.has(id) else null


static func gear_unlock_level(id: String) -> int:
	return int(GEAR_UNLOCK_LEVEL.get(id, 1))


static func gear_tag(id: String) -> String:
	return GEAR_TAGS.get(id, "병맛 장비")


static func gear_amounts_map() -> Dictionary:
	var out := {}
	for id: String in GEAR_TRIAL:
		out[id] = GEAR_TRIAL[id][1]
	return out


static func boss_for_level(level: int) -> Dictionary:
	return BOSSES[clampi(level, 1, BOSSES.size()) - 1]


static func shift_plan(player: Dictionary) -> Dictionary:
	var completed: int
	if bool(player.get("first_shift", false)):
		completed = 0
	elif player.has("completed_shifts"):
		completed = maxi(0, int(player.get("completed_shifts", 2)))
	else:
		completed = 2
	if completed == 0:
		return {
			"stage": 1, "mode": "분류왕", "label": "첫 근무 · 분류왕",
			"target": SHIFT.first_target, "duration": SHIFT.first_duration,
		}
	if completed == 1:
		return {
			"stage": 2, "mode": "물류왕", "label": "두 번째 · 물류왕",
			"target": SHIFT.second_target, "duration": SHIFT.second_duration,
		}
	return {
		"stage": 3, "mode": "통합 근무", "label": "통합 · 분류→출고",
		"target": SHIFT.target, "duration": SHIFT.duration,
	}


static func manager_line(level: int, equipped: Array) -> String:
	var options := LINES.slice((level - 1) * 3, level * 3)
	# 미구현 돌발 상황과 장비를 전제로 하는 문장은 후보에서 제외한다.
	for i in [2, 5, 9, 13]:
		options.erase(LINES[i])
	if not equipped.has("F01"):
		options.erase(LINES[6])
	return options.pick_random()
