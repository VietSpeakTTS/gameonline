extends Control
## Settings: display mode, resolution, VSync, FPS cap, graphics quality,
## screen shake, reduced flash, difficulty, 5 volume buses, key remapping.

signal closed

var _waiting := ""
var _bind_buttons: Dictionary = {}
var _first: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(1920, 1080)
	UIKit.rect(self, Vector2.ZERO, Vector2(1920, 1080), Color(0.02, 0.01, 0.06, 0.92))
	UIKit.label(self, "CÀI ĐẶT", Vector2(0, 24), 64, UIKit.GOLD, 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	var left := Panel.new()
	left.position = Vector2(60, 120)
	left.size = Vector2(880, 840)
	add_child(left)
	var right := Panel.new()
	right.position = Vector2(980, 120)
	right.size = Vector2(880, 840)
	add_child(right)
	var y := 140.0
	y = _section("HIỂN THỊ", 90, y)
	y = _option("Chế độ màn hình", 90, y, ["Cửa sổ", "Toàn màn hình (không viền)", "Toàn màn hình"],
		SettingsManager.DISPLAY_MODES.find(str(SettingsManager.get_value("display_mode"))),
		func(i): SettingsManager.set_value("display_mode", SettingsManager.DISPLAY_MODES[i]))
	y = _option("Độ phân giải", 90, y, SettingsManager.RESOLUTIONS,
		SettingsManager.RESOLUTIONS.find(str(SettingsManager.get_value("resolution"))),
		func(i): SettingsManager.set_value("resolution", SettingsManager.RESOLUTIONS[i]))
	y = _check("VSync", 90, y, bool(SettingsManager.get_value("vsync")), func(b): SettingsManager.set_value("vsync", b))
	var fps_names: Array = []
	for f in SettingsManager.FPS_LIMITS:
		fps_names.append("Không giới hạn" if f == 0 else "%d FPS" % f)
	y = _option("Giới hạn FPS", 90, y, fps_names, SettingsManager.FPS_LIMITS.find(int(SettingsManager.get_value("max_fps"))),
		func(i): SettingsManager.set_value("max_fps", SettingsManager.FPS_LIMITS[i]))
	y = _option("Chất lượng đồ họa", 90, y, ["Thấp", "Trung bình", "Cao", "Siêu cao"], SettingsManager.quality_level(),
		func(i): SettingsManager.set_value("quality", SettingsManager.QUALITIES[i]))
	y = _section("HIỆU ỨNG & TRÒ CHƠI", 90, y + 10)
	y = _check("Rung màn hình", 90, y, bool(SettingsManager.get_value("screen_shake")), func(b): SettingsManager.set_value("screen_shake", b))
	y = _slider("Độ rung", 90, y, float(SettingsManager.get_value("shake_strength")), func(v): SettingsManager.set_value("shake_strength", v))
	y = _check("Giảm chớp sáng", 90, y, bool(SettingsManager.get_value("reduced_flash")), func(b): SettingsManager.set_value("reduced_flash", b))
	var diffs := ["easy", "normal", "hard"]
	y = _option("Độ khó", 90, y, ["Dễ", "Thường", "Khó"], diffs.find(str(SaveManager.data.difficulty)),
		func(i): SaveManager.set_difficulty(diffs[i]))
	y = 140.0
	y = _section("ÂM THANH", 1010, y)
	for pair in [["Tổng", "vol_master"], ["Nhạc nền", "vol_music"], ["Hiệu ứng", "vol_sfx"], ["Môi trường", "vol_ambience"], ["Giao diện", "vol_ui"]]:
		var key: String = pair[1]
		y = _slider(str(pair[0]), 1010, y, float(SettingsManager.get_value(key)), func(v): SettingsManager.set_value(key, v))
	y = _section("ĐIỀU KHIỂN (bấm để đổi phím)", 1010, y + 10)
	for action in InputManager.REMAPPABLE:
		var a: String = action
		var b := Button.new()
		b.position = Vector2(1500, y)
		b.size = Vector2(320, 50)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(func(): _start_bind(a))
		add_child(b)
		_bind_buttons[a] = b
		UIKit.label(self, str(InputManager.ACTIONS[a].label), Vector2(1010, y + 6), 26)
		y += 58.0
	UIKit.button(self, "KHÔI PHỤC PHÍM MẶC ĐỊNH", Vector2(1010, y + 4), Vector2(520, 56), func():
		InputManager.reset_defaults()
		_refresh_binds())
	_refresh_binds()
	UIKit.label(self, "Gamepad: D-pad/Analog = di chuyển · A = SPACE · B = X · Start = tạm dừng   ·   F11: toàn màn hình",
		Vector2(0, 972), 22, Color(0.8, 0.85, 1), 1920, HORIZONTAL_ALIGNMENT_CENTER)
	var back := UIKit.button(self, "QUAY LẠI", Vector2(810, 1006), Vector2(300, 64), _close)
	back.add_theme_font_size_override("font_size", 28)
	if _first:
		_first.grab_focus.call_deferred()


func _section(text: String, x: float, y: float) -> float:
	UIKit.label(self, text, Vector2(x, y), 30, Color(1, 0.6, 0.35), 0, 0, true)
	return y + 54.0


func _row_label(text: String, x: float, y: float) -> void:
	UIKit.label(self, text, Vector2(x, y + 6), 26)


func _option(text: String, x: float, y: float, items: Array, selected: int, cb: Callable) -> float:
	_row_label(text, x, y)
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.select(maxi(0, selected))
	o.position = Vector2(x + 400, y)
	o.size = Vector2(400, 50)
	o.item_selected.connect(func(i):
		AudioManager.play_ui("ui_confirm")
		cb.call(i))
	add_child(o)
	if _first == null:
		_first = o
	return y + 60.0


func _check(text: String, x: float, y: float, on: bool, cb: Callable) -> float:
	_row_label(text, x, y)
	var c := CheckButton.new()
	c.button_pressed = on
	c.text = "BẬT" if on else "TẮT"
	c.position = Vector2(x + 400, y)
	c.size = Vector2(400, 50)
	c.toggled.connect(func(b):
		c.text = "BẬT" if b else "TẮT"
		AudioManager.play_ui("ui_confirm")
		cb.call(b))
	add_child(c)
	return y + 60.0


func _slider(text: String, x: float, y: float, value: float, cb: Callable) -> float:
	_row_label(text, x, y)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.position = Vector2(x + 400, y + 12)
	s.size = Vector2(320, 30)
	var pct := UIKit.label(self, "%d%%" % int(value * 100), Vector2(x + 730, y + 6), 24, UIKit.GOLD)
	s.value_changed.connect(func(v):
		pct.text = "%d%%" % int(v * 100)
		cb.call(v)
		AudioManager.play_ui("ui_move"))
	add_child(s)
	return y + 60.0


func _refresh_binds() -> void:
	for a in _bind_buttons:
		(_bind_buttons[a] as Button).text = InputManager.key_label(a)


func _start_bind(action: String) -> void:
	_waiting = action
	(_bind_buttons[action] as Button).text = "Nhấn phím..."


func _input(event: InputEvent) -> void:
	if _waiting != "" and event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.physical_keycode != KEY_ESCAPE:
			InputManager.set_key(_waiting, int(k.physical_keycode))
			AudioManager.play_ui("ui_confirm")
		_waiting = ""
		_refresh_binds()
		get_viewport().set_input_as_handled()
	elif _waiting == "" and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	AudioManager.play_ui("ui_back")
	SettingsManager.save()
	closed.emit()
