extends RefCounted
## 검토용 데이터. 수치 미정인 항목은 null을 유지한다.
const RANKS := ["물류 인턴 아조씨", "일당 털린 전설", "돋보기 낀 독사", "C구역 노련한 아조씨", "양띠 물류 고인물", "물류왕"]
const PROMOTIONS := [
	{"level": 1, "target": 0, "slots": 2, "unlock": "장착 2개"},
	{"level": 2, "target": 25, "slots": 2, "unlock": "프로필 3종 추가"},
	{"level": 3, "target": 100, "slots": 3, "unlock": "장착 3개 · 프로필 3종"},
	{"level": 4, "target": 250, "slots": 3, "unlock": "프로필 3종 추가"},
	{"level": 5, "target": 500, "slots": 4, "unlock": "장착 4개 · 프로필 3종"},
	{"level": 6, "target": 1000, "slots": 4, "unlock": "왕관 프로필 3종 · 최고 직급", "extra": "고정 C구역 기록 60개 초과"},
]
const PHOTO_VARIANTS := ["A", "B", "C"]
const TYPES := {"H":"모자", "F":"얼굴", "G":"장갑", "S":"신발", "T":"도구"}
const EFFECTS := {"H":"시간 연장", "F":"시간 연장", "G":"체력 소모 감소", "S":"체력 소모 감소", "T":"적재량 증가"}
const GEAR := {
	"H01": "꽥꽥 오리 인형 모자",
	"H02": "한여름 택배 산타 모자",
	"H03": "무지개 프로펠러 캡",
	"H04": "찜질방 양머리 수건",
	"H05": "꼬끼오 닭벼슬 모자",
	"F01": "시계장인 루페 고글",
	"F02": "왕눈이 병뚜껑 돋보기",
	"F03": "꽥꽥 오리입 마스크",
	"F04": "전술 중무장 방독마스크",
	"F05": "가짜 왕코·콧수염 안경",
	"G00": "빨간 코팅 목장갑",
	"G01": "핑크 하트 몽실 털장갑",
	"G02": "반창고 반장갑(뚫림)",
	"G03": "번쩍 기사님 가죽장갑",
	"G04": "레이스 김장 고무장갑",
	"G05": "말랑 냥발 젤리 장갑",
	"S01": "꽃자수 아기 꼬까신",
	"S02": "강철코 안전 작업화",
	"S03": "LED 반짝이 고무신",
	"S04": "흰양말 국룰 슬리퍼",
	"S05": "핑크 곰돌이 털 실내화",
	"T01": "황금 보석 테이프 커터",
	"T02": "택배 압축 뿅망치",
	"T03": "공룡 집게 팔(택배집게)",
	"T04": "고무닭 레이저 스캐너",
	"T05": "초강력 진공 뚫어뻥",
}
const PRODUCTS := {
	"snack-1": {"name":"물", "group":"기본", "price":0, "recovery":5},
	"snack-2": {"name":"믹스커피", "group":"기본", "price":20, "recovery":10},
	"snack-3": {"name":"바나나우유", "group":"기본", "price":null, "recovery":null},
	"snack-4": {"name":"초코바", "group":"기본", "price":30, "recovery":20},
	"snack-5": {"name":"크림빵", "group":"기본", "price":40, "recovery":30},
	"snack-6": {"name":"컵라면", "group":"기본", "price":null, "recovery":null},
	"snack-7": {"name":"닭가슴살", "group":"기본", "price":null, "recovery":null},
	"snack-8": {"name":"왕소시지", "group":"기본", "price":null, "recovery":null},
	"snack-9": {"name":"프로틴바", "group":"기본", "price":null, "recovery":null},
	"snack-10": {"name":"에너지드링크", "group":"기본", "price":null, "recovery":null},
	"snack-11": {"name":"소주", "group":"술", "price":null, "recovery":null},
	"snack-12": {"name":"맥주", "group":"술", "price":null, "recovery":null},
	"snack-13": {"name":"오징어", "group":"안주", "price":null, "recovery":null},
	"snack-14": {"name":"육포", "group":"안주", "price":null, "recovery":null},
	"snack-15": {"name":"매운 닭발", "group":"안주", "price":null, "recovery":null},
	"snack-16": {"name":"뽁뽁이 젤리", "group":"병맛", "price":null, "recovery":null},
	"snack-17": {"name":"택배박스 케이크", "group":"병맛", "price":null, "recovery":null},
	"snack-18": {"name":"안전모 푸딩", "group":"병맛", "price":null, "recovery":null},
	"snack-19": {"name":"왕주먹 주먹밥", "group":"병맛", "price":null, "recovery":null},
	"snack-20": {"name":"김반장 분노맛 껌", "group":"병맛", "price":null, "recovery":null},
}
const SHIFT := {"target":25, "duration":60}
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

static func manager_line(level: int, equipped: Array) -> String:
	var options := LINES.slice((level - 1) * 3, level * 3)
	# 미구현 돌발 상황과 장비를 전제로 하는 문장은 후보에서 제외한다.
	for i in [2, 5, 9, 13]:
		options.erase(LINES[i])
	if not equipped.has("F01"):
		options.erase(LINES[6])
	return options.pick_random()
