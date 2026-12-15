extends RefCounted

const DAY := 86400
const WEEK := DAY * 7


static func week_start(utc: int) -> int:
	# Unix 기준일은 목요일. KST 월요일 00시로 절삭한다.
	var offset := 9 * 3600 + 3 * DAY
	return utc - posmod(utc + offset, WEEK)


static func better(a: Dictionary, b: Dictionary) -> bool:
	if a.delivered != b.delivered:
		return a.delivered > b.delivered
	if a.misses != b.misses:
		return a.misses < b.misses
	return a.ended < b.ended


static func snapshot(runs: Array, weekly: bool, now: int) -> Array:
	var best := {}
	for run in runs:
		if not run.settled or run.reason == "quit" or run.ended > now:
			continue
		if weekly and week_start(run.ended) != week_start(now):
			continue
		if not best.has(run.id) or better(run, best[run.id]):
			best[run.id] = run
	var rows := best.values()
	rows.sort_custom(better)
	return rows
