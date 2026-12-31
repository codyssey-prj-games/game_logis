extends Node

signal player_changed
signal sound_changed
signal settings_changed

const Store := preload("res://scripts/local_store.gd")
const BGM_DIR := "res://assets/audio/bgm/"
const SFX_DIR := "res://assets/audio/sfx/"
const BGM_BUS_DB := -9.0
const SFX_BUS_DB := -1.0
const SFX_POOL_SIZE := 8
const UI_CLICK_IDS := ["S03", "S04", "S05", "S06"]
const BGM_VOLUMES := {
	"B01": 0.0,  # 로비 · 메뉴 · 정산
	"B02": -6.5, # 분류왕 작업장 (효과음 우선)
	"B03": -5.5, # 물류왕 작업장 (효과음 우선)
}
const SFX_VOLUMES := {
	"S03": -10.0, # 일반 클릭 · 탭 전환 (안 튀게)
	"S04": -3.5,  # 확정 · 출격 CTA
	"S05": -8.0,  # 팝업 닫기 · 취소 (안 튀게)
	"S06": -3.5,  # 락커 장비 착탈 · 토글
	"S07": -5.0,  # 팝업 열기
	"S13": -7.5,  # 카운트다운 3·2·1
	"S14": -1.5,  # 창고 셔터 열림
	"S15": -11.0, # 물류왕 컨베이어 환경음 루프
	"S16": -7.5,  # 분류왕 이어 쓸기 (피치 +0.06)
	"S17": 1.5,   # 물류왕 분기 스위치 레버
	"S18": -10.5, # 오분류 · 실수 · 거절 (기존 대비 대폭 축소)
	"S20": -2.0,  # 물류왕 컨베이어 상자 트럭 적재
	"S21": -2.5,  # 분류왕 트럭 적재 완료
	"S22": -2.5,  # 분류왕·물류왕 10개 트럭 만차 교대
	"S23": -3.5,  # #5-5 출고 트럭 주행 전환
	"S24": 1.5,   # 보너스 · 목표 달성
	"S26": -2.5,  # 근무 종료 벨 (타임업·체력0·음주·포기 통일)
	"S28": -0.5,  # 탕비실 자판기 배출
	"S29": -1.5,  # 승급 · 신기록 · 근무 완료 팡파르
	"S32": -1.5,  # 일당 정산 · 장비 구매
}

var settings := Store.new("user://settings.json")
var player: Dictionary = {}
var features: Dictionary = {"ads": true, "google_login": true, "integrated_work": true}
var muted := false
var vibration := true
var bgm_player: AudioStreamPlayer
var loop_sfx_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_cache: Dictionary = {}
var sfx_cursor := 0
var last_ui_sfx_ms := -1000
var last_priority_sfx_ms := -1000
var current_bgm := ""
var current_loop_sfx := ""
var audio_paused := false


func _ready() -> void:
	_ensure_buses()
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "BgmPlayer"
	bgm_player.bus = "BGM"
	bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_player.finished.connect(_on_bgm_finished)
	add_child(bgm_player)
	loop_sfx_player = AudioStreamPlayer.new()
	loop_sfx_player.name = "LoopSfxPlayer"
	loop_sfx_player.bus = "SFX"
	loop_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(loop_sfx_player)
	for i in range(SFX_POOL_SIZE):
		var sfx := AudioStreamPlayer.new()
		sfx.name = "SfxPlayer%d" % i
		sfx.bus = "SFX"
		sfx.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(sfx)
		sfx_players.append(sfx)


func _ensure_buses() -> void:
	var has_limiter := false
	for i in range(AudioServer.get_bus_effect_count(0)):
		if AudioServer.get_bus_effect(0, i) is AudioEffectLimiter:
			has_limiter = true
			break
	if not has_limiter:
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	for bus: String in ["BGM", "SFX"]:
		var idx := AudioServer.get_bus_index(bus)
		if idx == -1:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
		AudioServer.set_bus_volume_db(idx, BGM_BUS_DB if bus == "BGM" else SFX_BUS_DB)


func load_settings() -> void:
	var data := settings.read_data()
	var mute_val: Variant = data.get("muted", false)
	var vib_val: Variant = data.get("vibration", true)
	vibration = vib_val if vib_val is bool else true
	_set_sound(mute_val if mute_val is bool else false)
	settings_changed.emit()


func toggle_sound() -> bool:
	if not settings.write_data({"muted": not muted, "vibration": vibration}):
		return false
	_set_sound(not muted)
	settings_changed.emit()
	return true


func toggle_vibration() -> bool:
	var next := not vibration
	if not settings.write_data({"muted": muted, "vibration": next}):
		return false
	vibration = next
	if vibration:
		vibrate(25)
	settings_changed.emit()
	return true


func vibrate(duration_ms := 25) -> void:
	if not vibration or duration_ms <= 0:
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)


func _set_sound(off: bool) -> void:
	muted = off
	_ensure_buses()
	for bus: String in ["BGM", "SFX"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), off)
	AudioServer.set_bus_mute(0, off)
	sound_changed.emit()


func play_bgm(id: String) -> bool:
	if not bgm_player:
		return false
	if current_bgm == id and bgm_player.playing:
		return true
	var stream := _load_bgm(id)
	if not stream:
		return false
	current_bgm = id
	bgm_player.stream = stream
	bgm_player.volume_db = float(BGM_VOLUMES.get(id, 0.0))
	bgm_player.stream_paused = audio_paused
	if not audio_paused:
		bgm_player.play()
	return true


func play_sfx(id: String, pitch := 1.0, force := false) -> bool:
	if id.is_empty() or sfx_players.is_empty():
		return false
	var stream := _load_sfx(id)
	if not stream:
		return false
	var now := Time.get_ticks_msec()
	if not force and id in UI_CLICK_IDS:
		if now - last_priority_sfx_ms < 80 or now - last_ui_sfx_ms < 35:
			return true
		last_ui_sfx_ms = now
	elif not (id in UI_CLICK_IDS):
		last_priority_sfx_ms = now
	if muted or audio_paused or OS.has_feature("headless"):
		return true
	var player_node: AudioStreamPlayer = sfx_players[sfx_cursor]
	sfx_cursor = (sfx_cursor + 1) % sfx_players.size()
	player_node.stop()
	player_node.stream = stream
	player_node.volume_db = float(SFX_VOLUMES.get(id, 0.0))
	player_node.pitch_scale = clampf(pitch, 0.5, 2.0)
	player_node.play()
	return true


func start_loop_sfx(id: String, pitch := 1.0) -> bool:
	if id.is_empty() or not loop_sfx_player:
		return false
	var stream := _load_loop_sfx(id)
	if not stream:
		return false
	current_loop_sfx = id
	loop_sfx_player.stream = stream
	loop_sfx_player.volume_db = float(SFX_VOLUMES.get(id, 0.0))
	loop_sfx_player.pitch_scale = clampf(pitch, 0.5, 2.0)
	loop_sfx_player.stream_paused = audio_paused
	if not audio_paused and not OS.has_feature("headless"):
		loop_sfx_player.play()
	return true


func set_loop_sfx_pitch(pitch: float) -> void:
	if loop_sfx_player:
		loop_sfx_player.pitch_scale = clampf(pitch, 0.5, 2.0)


func stop_loop_sfx() -> void:
	current_loop_sfx = ""
	if loop_sfx_player:
		loop_sfx_player.stop()
		loop_sfx_player.stream = null


func _load_loop_sfx(id: String) -> AudioStream:
	for ext: String in ["wav", "ogg"]:
		var path: String = SFX_DIR + id + "." + ext
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = ResourceLoader.load(path)
		if res is AudioStreamWAV:
			var wav: AudioStreamWAV = res.duplicate()
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var frames: int = roundi(wav.get_length() * wav.mix_rate)
			if frames > 0:
				wav.loop_end = frames
			return wav
		if res is AudioStreamOggVorbis:
			var ogg: AudioStreamOggVorbis = res.duplicate()
			ogg.loop = true
			return ogg
		if res is AudioStream:
			return res
	return null


func _exit_tree() -> void:
	stop_bgm()
	stop_loop_sfx()
	for sfx: AudioStreamPlayer in sfx_players:
		sfx.stop()
		sfx.stream = null
	sfx_cache.clear()


func stop_bgm() -> void:
	current_bgm = ""
	if bgm_player:
		bgm_player.stop()
		bgm_player.stream = null


func set_audio_paused(paused: bool) -> void:
	audio_paused = paused
	if bgm_player and bgm_player.stream:
		bgm_player.stream_paused = paused
		if not paused and not bgm_player.playing and not current_bgm.is_empty():
			bgm_player.play()
	if loop_sfx_player and loop_sfx_player.stream:
		loop_sfx_player.stream_paused = paused
		if not paused and not loop_sfx_player.playing and not current_loop_sfx.is_empty() and not OS.has_feature("headless"):
			loop_sfx_player.play()


func _load_bgm(id: String) -> AudioStream:
	for ext: String in ["ogg", "wav"]:
		var path: String = BGM_DIR + id + "." + ext
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = ResourceLoader.load(path)
		if res is AudioStreamOggVorbis:
			var ogg: AudioStreamOggVorbis = res
			ogg.loop = true
			return ogg
		if res is AudioStreamWAV:
			var wav: AudioStreamWAV = res
			if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				var frames: int = roundi(wav.get_length() * wav.mix_rate)
				if frames > 0:
					wav.loop_end = frames
			return wav
		if res is AudioStream:
			return res
	return null


func _load_sfx(id: String) -> AudioStream:
	if sfx_cache.has(id):
		return sfx_cache[id]
	for ext: String in ["wav", "ogg"]:
		var path: String = SFX_DIR + id + "." + ext
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = ResourceLoader.load(path)
		if res is AudioStream:
			if res is AudioStreamWAV:
				(res as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
			sfx_cache[id] = res
			return res
	return null


func _on_bgm_finished() -> void:
	if not current_bgm.is_empty() and not audio_paused and bgm_player and bgm_player.stream:
		bgm_player.play()


func apply_player(snapshot: Dictionary, force := false) -> void:
	if snapshot.is_empty():
		return
	const Dto := preload("res://scripts/api_dto.gd")
	var normalized := Dto.normalize_player(snapshot, player)
	if not force and not player.is_empty() and player.has("id") and normalized.has("id"):
		if str(player.id) == str(normalized.id) and player.has("revision") and normalized.has("revision"):
			if int(normalized.revision) < int(player.revision):
				return
	player = normalized
	player_changed.emit()


func reset_player(snapshot: Dictionary = {}) -> void:
	if snapshot.is_empty():
		player = {}
		player_changed.emit()
		return
	apply_player(snapshot, true)
