extends Node
## Display / graphics / audio / accessibility settings, saved to user://settings.json

signal changed

const PATH := "user://settings.json"
const RESOLUTIONS: Array[String] = ["1280x720", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
const DISPLAY_MODES: Array[String] = ["windowed", "borderless", "fullscreen"]
const QUALITIES: Array[String] = ["low", "medium", "high", "ultra"]
const FPS_LIMITS: Array[int] = [30, 60, 120, 144, 0]
const DEFAULTS := {
	"display_mode": "windowed",
	"resolution": "1280x720",
	"vsync": true,
	"max_fps": 60,
	"quality": "high",
	"screen_shake": true,
	"shake_strength": 1.0,
	"reduced_flash": false,
	"vol_master": 0.9,
	"vol_music": 0.65,
	"vol_sfx": 0.9,
	"vol_ambience": 0.6,
	"vol_ui": 0.8,
}

var s: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	s = DEFAULTS.duplicate(true)
	if is_web():
		s.quality = "medium"  # WebGL2: skip full-screen distortion shader by default
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.open(PATH, FileAccess.READ).get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			s.merge(parsed, true)
	apply.call_deferred()


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(s, "\t"))


func set_value(key: String, value: Variant) -> void:
	s[key] = value
	apply()
	save()


func get_value(key: String) -> Variant:
	return s.get(key, DEFAULTS.get(key))


func quality_level() -> int:
	return maxi(0, QUALITIES.find(str(s.quality)))


func is_web() -> bool:
	return OS.has_feature("web")


func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func apply() -> void:
	# Web: the browser paces frames via requestAnimationFrame; an engine FPS cap
	# fights it (stutter), and resizing the window desyncs the canvas from its
	# CSS size (mouse clicks land in the wrong place).
	Engine.max_fps = 0 if is_web() else int(s.max_fps)
	if not is_web() and not is_headless():
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if s.vsync else DisplayServer.VSYNC_DISABLED)
		_apply_window()
	AudioManager.apply_volumes()
	changed.emit()


func _apply_window() -> void:
	var win := get_window()
	match str(s.display_mode):
		"fullscreen":
			win.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		"borderless":
			win.mode = Window.MODE_FULLSCREEN
		_:
			win.mode = Window.MODE_WINDOWED
			var parts := str(s.resolution).split("x")
			var size := Vector2i(int(parts[0]), int(parts[1]))
			var screen := DisplayServer.screen_get_usable_rect(win.current_screen).size
			if size.x > screen.x or size.y > screen.y:
				size = Vector2i(int(screen.x * 0.9), int(screen.x * 0.9 * 9.0 / 16.0))
			win.size = size
			win.position = DisplayServer.screen_get_usable_rect(win.current_screen).position + (screen - size) / 2


func toggle_fullscreen() -> void:
	if is_web():
		var win := get_window()
		win.mode = Window.MODE_WINDOWED if win.mode != Window.MODE_WINDOWED else Window.MODE_FULLSCREEN
		return
	set_value("display_mode", "windowed" if str(s.display_mode) != "windowed" else "borderless")
