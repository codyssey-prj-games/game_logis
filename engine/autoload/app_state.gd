extends Node

signal player_changed
signal sound_changed
signal settings_changed

const Store := preload("res://scripts/local_store.gd")
const BGM_DIR := "res://assets/audio/bgm/"
const SFX_DIR := "res://assets/audio/sfx/"
const BGM_BUS_DB := -9.0
const SFX_BUS_DB := -1.0
const SFX_POOL_SIZE := 4
const UI_CLICK_IDS := ["S03", "S04", "S05", "S06"]
const BGM_VOLUMES := {
	"B01": 0.0,
}
const SFX_VOLUMES := {
	"S03": -2.5, # 일반 버튼 · 탭 전환 (우드 키캡 똑)
	"S04": -2.5, # 주요 CTA · 확인 · 저장 (칼림바·마림바 또롱)
	"S05": -2.5, # 취소 · 뒤로가기 · 닫기 X (펠트 우드 통)
	"S06": -1.5, # 락커룸 장비 착탈 · 설정 토글 (기계식 버클 찰-칵)
	"S13": -1.0, # 근무브리핑 카운트다운 똑 (3·2·1)
	"S14": -0.5, # 근무 시작 철문 열림 드르르륵
	"S16": -4.0, # 박스 집기·회전 사각
	"S17": -2.5, # 정상 분류 착
	"S18": -2.5, # 오분류·실수·거절 뿅
	"S21": -2.0, # 적재 성공·운반 착지 툭
	"S28": -0.5, # 탕비실 자판기 상품 배출 덜컹
	"S29": -2.0, # 체력 회복·승급·최고 기록 띠링
	"S32": -1.5, # 일당 정산·화폐 보상 짤랑
}

var settings := Store.new("user://settings.json")
var player: Dictionary = {}
var features: Dictionary = {"ads": true, "google_login": true, "integrated_work": true}
var muted := false
var vibration := true
var bgm_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_cache: Dictionary = {}
var sfx_cursor := 0
var last_ui_sfx_ms := -1000
var last_priority_sfx_ms := -1000
var current_bgm := ""
var audio_paused := false


func _ready() -> void:
	_ensure_buses()
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "BgmPlayer"
	bgm_player.bus = "BGM"
	bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_player.finished.connect(_on_bgm_finished)
	add_child(bgm_player)
	for i in range(SFX_POOL_SIZE):
		var sfx := AudioStreamPlayer.new()
		sfx.name = "SfxPlayer%d" % i
		sfx.bus = "SFX"
		sfx.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(sfx)
		sfx_players.append(sfx)


func _ensure_buses() -> void:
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
	settings_changed.emit()
	return true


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


func play_sfx(id: String, pitch := 1.0) -> bool:
	if id.is_empty() or sfx_players.is_empty():
		return false
	var stream := _load_sfx(id)
	if not stream:
		return false
	var now := Time.get_ticks_msec()
	if id in UI_CLICK_IDS:
		if now - last_priority_sfx_ms < 80 or now - last_ui_sfx_ms < 35:
			return true
		last_ui_sfx_ms = now
	else:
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


func _exit_tree() -> void:
	stop_bgm()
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
