extends Node
## Audio buses (Master/Music/SFX/Ambience/UI), pooled SFX, crossfading music, ambience loops.

const BUSES: Array[String] = ["Music", "SFX", "Ambience", "UI"]
const SFX_DIR := "res://assets/audio/sfx/"
const AMB_DIR := "res://assets/audio/ambience/"
const MUSIC_DIR := "res://assets/music/"
const POOL := 24

var _cache: Dictionary = {}
var _sfx: Array[AudioStreamPlayer] = []
var _next := 0
var _ui: AudioStreamPlayer
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_name := ""
var _amb: AudioStreamPlayer
var _amb_name := ""
var _last_play: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Buses are declared in res://default_bus_layout.tres. Adding them at runtime
	# breaks web sample playback (bus graph gets wired into a loop → silence).
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx.append(p)
	_ui = _make("UI")
	_music_a = _make("Music")
	_music_b = _make("Music")
	_amb = _make("Ambience")


func _make(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _stream(path: String, loop := false) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		_cache[path] = null
		return null
	var st: AudioStream = load(path)
	if loop and st is AudioStreamWAV:
		var w := st as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	_cache[path] = st
	return st


func play_sfx(sound: String, volume_db := 0.0, pitch_var := 0.05) -> void:
	# Avoid stacking the same sound many times in one frame.
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sound, -100)) < 30:
		return
	_last_play[sound] = now
	var st := _stream(SFX_DIR + sound + ".wav")
	if st == null:
		return
	var p := _sfx[_next]
	_next = (_next + 1) % POOL
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func play_ui(sound: String) -> void:
	var st := _stream(SFX_DIR + sound + ".wav")
	if st:
		_ui.stream = st
		_ui.play()


func play_music(track: String, fade := 0.8) -> void:
	if track == _music_name and (_music_a.playing or _music_b.playing):
		return
	var st := _stream(MUSIC_DIR + track + ".wav", track != "music_victory")
	_music_name = track
	var old := _music_a if _music_a.playing else _music_b
	var new := _music_b if old == _music_a else _music_a
	if st:
		new.stream = st
		new.volume_db = -40.0
		new.play()
		create_tween().tween_property(new, "volume_db", 0.0, fade)
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -40.0, fade)
		tw.tween_callback(old.stop)


func stop_music(fade := 0.6) -> void:
	_music_name = ""
	for p in [_music_a, _music_b]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -40.0, fade)
			tw.tween_callback(p.stop)


func play_ambience(track: String) -> void:
	if track == _amb_name:
		return
	_amb_name = track
	var st := _stream(AMB_DIR + track + ".wav", true)
	if st:
		_amb.stream = st
		_amb.play()
	else:
		_amb.stop()


func stop_ambience() -> void:
	_amb_name = ""
	_amb.stop()


func apply_volumes() -> void:
	_set_bus("Master", float(SettingsManager.get_value("vol_master")))
	_set_bus("Music", float(SettingsManager.get_value("vol_music")))
	_set_bus("SFX", float(SettingsManager.get_value("vol_sfx")))
	_set_bus("Ambience", float(SettingsManager.get_value("vol_ambience")))
	_set_bus("UI", float(SettingsManager.get_value("vol_ui")))


func _set_bus(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(idx, linear <= 0.001)
