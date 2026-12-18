extends RefCounted
## Windows 11 + Godot 4.7.2 IME 조합 확정 유실 보정용 한글 두벌식 전이 판별기.
## OS/엔진이 정상 확정한 경우에는 개입하지 않고, 조합 문자가 유실된 경우에만 직전 확정 음절을 복원한다.

const CHO_JAMO := [
	"ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ",
	"ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"
]

const JONG_SPLIT := {
	1: [0, 0],   # ㄱ
	2: [0, 1],   # ㄲ
	3: [1, 9],   # ㄳ -> ㄱ + ㅅ
	4: [0, 2],   # ㄴ
	5: [4, 12],  # ㄵ -> ㄴ + ㅈ
	6: [4, 18],  # ㄶ -> ㄴ + ㅎ
	7: [0, 3],   # ㄷ
	8: [0, 5],   # ㄹ
	9: [8, 0],   # ㄺ -> ㄹ + ㄱ
	10: [8, 6],  # ㄻ -> ㄹ + ㅁ
	11: [8, 7],  # ㄼ -> ㄹ + ㅂ
	12: [8, 9],  # ㄽ -> ㄹ + ㅅ
	13: [8, 16], # ㄾ -> ㄹ + ㅌ
	14: [8, 17], # ㄿ -> ㄹ + ㅍ
	15: [8, 18], # ㅀ -> ㄹ + ㅎ
	16: [0, 6],  # ㅁ
	17: [0, 7],  # ㅂ
	18: [17, 9], # ㅄ -> ㅂ + ㅅ
	19: [0, 9],  # ㅅ
	20: [0, 10], # ㅆ
	21: [0, 11], # ㅇ
	22: [0, 12], # ㅈ
	23: [0, 14], # ㅊ
	24: [0, 15], # ㅋ
	25: [0, 16], # ㅌ
	26: [0, 17], # ㅍ
	27: [0, 18], # ㅎ
}

const COMPOUND_VOWEL_JUNG := {
	8: [9, 10, 11],   # ㅗ <-> ㅘ ㅙ ㅚ
	9: [10],          # ㅘ <-> ㅙ
	13: [14, 15, 16], # ㅜ <-> ㅝ ㅞ ㅟ
	14: [15],         # ㅝ <-> ㅞ
	18: [19],         # ㅡ <-> ㅢ
}

const COMPOUND_VOWEL_JAMO := {
	"ㅗ": ["ㅘ", "ㅙ", "ㅚ"],
	"ㅘ": ["ㅙ"],
	"ㅜ": ["ㅝ", "ㅞ", "ㅟ"],
	"ㅝ": ["ㅞ"],
	"ㅡ": ["ㅢ"],
}


static func is_syllable(ch: String) -> bool:
	if ch.length() != 1:
		return false
	var code := ch.unicode_at(0)
	return code >= 0xAC00 and code <= 0xD7A3


static func is_jamo(ch: String) -> bool:
	if ch.length() != 1:
		return false
	var code := ch.unicode_at(0)
	return code >= 0x3131 and code <= 0x3163


static func is_hangul_char(ch: String) -> bool:
	return is_syllable(ch) or is_jamo(ch)


static func decompose(ch: String) -> Vector3i:
	var idx := ch.unicode_at(0) - 0xAC00
	@warning_ignore("integer_division")
	var cho := idx / 588
	@warning_ignore("integer_division")
	var jung := (idx % 588) / 28
	var jong := idx % 28
	return Vector3i(cho, jung, jong)


static func compose(cho: int, jung: int, jong: int) -> String:
	return char(0xAC00 + (cho * 21 + jung) * 28 + jong)


static func _compound_jung_pair(a: int, b: int) -> bool:
	return (COMPOUND_VOWEL_JUNG.has(a) and b in COMPOUND_VOWEL_JUNG[a]) \
			or (COMPOUND_VOWEL_JUNG.has(b) and a in COMPOUND_VOWEL_JUNG[b])


static func _compound_jamo_pair(a: String, b: String) -> bool:
	return (COMPOUND_VOWEL_JAMO.has(a) and b in COMPOUND_VOWEL_JAMO[a]) \
			or (COMPOUND_VOWEL_JAMO.has(b) and a in COMPOUND_VOWEL_JAMO[b])


static func infer_commit(prev: String, curr: String, cancelled := false) -> String:
	if prev.is_empty() or prev.length() != 1 or not is_hangul_char(prev):
		return ""
	if curr.is_empty():
		return "" if cancelled else prev
	if curr.length() != 1:
		return ""
	if prev == curr:
		return ""

	var prev_syl := is_syllable(prev)
	var curr_syl := is_syllable(curr)

	if not prev_syl and curr_syl:
		var c := decompose(curr)
		if c.z == 0 and CHO_JAMO[c.x] == prev:
			return ""
		return prev

	if not prev_syl and not curr_syl:
		if _compound_jamo_pair(prev, curr):
			return ""
		return "" if cancelled else prev

	if prev_syl and not curr_syl:
		var p := decompose(prev)
		if cancelled and p.z == 0 and CHO_JAMO[p.x] == curr:
			return ""
		return prev

	# Both prev and curr are Hangul syllables.
	var p := decompose(prev)
	var c := decompose(curr)
	if p.z > 0 and c.z == 0 and not cancelled and JONG_SPLIT.has(p.z):
		var split: Array = JONG_SPLIT[p.z]
		if c.x == split[1]:
			return compose(p.x, p.y, split[0])
	if p.x == c.x and p.y == c.y:
		return ""
	if p.x == c.x and p.z == 0 and c.z == 0 and _compound_jung_pair(p.y, c.y):
		return ""
	return prev
