extends Control
## Stage select with modes (Cốt truyện / Luyện tập / Boss Rush) and difficulty.

const MODES := ["CỐT TRUYỆN", "LUYỆN TẬP", "BOSS RUSH"]
const DIFFS := ["easy", "normal", "hard"]

var sel := 0
var mode := 0
var _cards: Array[Control] = []
var _info: Label
var _mode_label: Label
var _diff_label: Label
var _preview: TextureRect


func _ready() -> void:
	size = Vector2(1920, 1080)
	UIKit.background(self, "", 0.0)
	UIKit.label(self, "CHỌN MÀN", Vector2(0, 30), 64, UIKit.GOLD, 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	_preview = TextureRect.new()
	_preview.position = Vector2(60, 130)
	_preview.size = Vector2(1080, 608)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_preview)
	var p := Panel.new()
	p.position = Vector2(1170, 130)
	p.size = Vector2(690, 608)
	add_child(p)
	_info = UIKit.label(self, "", Vector2(1200, 150), 30)
	_info.size = Vector2(630, 560)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	for i in 6:
		var card := Control.new()
		card.position = Vector2(60 + i * 305, 770)
		card.size = Vector2(285, 170)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(_on_card_input.bind(i))
		add_child(card)
		_cards.append(card)
	_mode_label = UIKit.label(self, "", Vector2(60, 960), 32, Color(0.6, 0.9, 1), 900, HORIZONTAL_ALIGNMENT_LEFT, true)
	_diff_label = UIKit.label(self, "", Vector2(960, 960), 32, Color(1, 0.7, 0.4), 900, HORIZONTAL_ALIGNMENT_RIGHT, true)
	# Mouse: click the mode / difficulty labels to cycle them.
	for l in [_mode_label, _diff_label]:
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mode_label.gui_input.connect(func(e: InputEvent):
		if _is_click(e):
			_cycle_mode())
	_diff_label.gui_input.connect(func(e: InputEvent):
		if _is_click(e):
			_cycle_diff())
	# Buttons never take focus so arrow keys keep driving the stage cards.
	for spec in [["BẮT ĐẦU", Vector2(1200, 650), _start], ["QUAY LẠI", Vector2(1530, 650), _back]]:
		var b := UIKit.button(self, spec[0], spec[1], Vector2(300, 64), spec[2])
		b.focus_mode = Control.FOCUS_NONE
	UIKit.label(self, "←→ / click chọn màn  ·  ↑ / click chế độ  ·  ↓ / click độ khó  ·  ENTER / click lần 2 bắt đầu  ·  ESC quay lại",
		Vector2(0, 1020), 24, Color(0.85, 0.85, 1), 1920, HORIZONTAL_ALIGNMENT_CENTER)
	sel = mini(int(SaveManager.data.unlocked) - 1, 5)
	_refresh()


func _refresh() -> void:
	var diff_name := str(GameManager.difficulty_cfg[str(SaveManager.data.difficulty)].name)
	for i in 6:
		var card := _cards[i]
		for c in card.get_children():
			c.queue_free()
		var sid := GameManager.stage_id(i)
		var scfg: Dictionary = GameManager.stages[sid]
		var unlocked := SaveManager.is_unlocked(i) or mode == 2
		var bgp := "res://assets/backgrounds/%s.png" % sid
		if ResourceLoader.exists(bgp):
			var t := TextureRect.new()
			t.texture = load(bgp)
			t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			t.size = card.size
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.modulate = Color.WHITE if unlocked else Color(0.25, 0.25, 0.3)
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(t)
		var border := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = UIKit.GOLD if i == sel else Color(0.3, 0.25, 0.4)
		sb.set_border_width_all(8 if i == sel else 3)
		sb.set_corner_radius_all(8)
		border.add_theme_stylebox_override("panel", sb)
		border.size = card.size
		border.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(border)
		UIKit.label(card, "%d. %s" % [i + 1, str(scfg.name_vi)] if unlocked else "%d. ĐÃ KHÓA" % (i + 1),
			Vector2(8, 124), 20, Color.WHITE, 270, HORIZONTAL_ALIGNMENT_CENTER)
		if SaveManager.data.completed.has(i):
			UIKit.label(card, "XONG", Vector2(196, 4), 24, Color(0.4, 1, 0.5))
		card.scale = Vector2(1.06, 1.06) if i == sel else Vector2.ONE
	var sid := GameManager.stage_id(sel)
	var scfg: Dictionary = GameManager.stages[sid]
	var bc: Dictionary = GameManager.bosses[str(scfg.boss)]
	var bgp := "res://assets/backgrounds/%s.png" % sid
	_preview.texture = load(bgp) if ResourceLoader.exists(bgp) else null
	var hs := int(SaveManager.data.high_scores.get(sid, 0))
	var locked := not SaveManager.is_unlocked(sel) and mode != 2
	_info.text = "MÀN %d\n%s\n%s\n\nBOSS: %s\n%s\n%s\n\nKỷ lục: %d\n%s" % [sel + 1, str(scfg.name_vi), str(scfg.name_en),
		str(bc.name_vi), str(bc.name), str(bc.get("intro_vi", "")), hs,
		"[ĐÃ KHÓA – đánh bại boss trước để mở]" if locked else ""]
	var rush_ok: bool = SaveManager.data.boss_rush_unlocked
	_mode_label.text = "CHẾ ĐỘ: %s%s" % [MODES[mode], "" if mode != 2 or rush_ok else " (khóa – phá đảo để mở)"]
	_diff_label.text = "ĐỘ KHÓ: %s" % diff_name


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		sel = (sel + 5) % 6
		AudioManager.play_ui("ui_move")
		_refresh()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		sel = (sel + 1) % 6
		AudioManager.play_ui("ui_move")
		_refresh()
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("jump"):
		_cycle_mode()
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("crouch"):
		_cycle_diff()
	elif event.is_action_pressed("ui_accept") or (event.is_action_pressed("attack") and not event is InputEventMouseButton):
		_start()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_back()
	else:
		return
	get_viewport().set_input_as_handled()


static func _is_click(e: InputEvent) -> bool:
	return e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT


func _on_card_input(e: InputEvent, i: int) -> void:
	if not _is_click(e):
		return
	accept_event()
	if i == sel:
		_start()
	else:
		sel = i
		AudioManager.play_ui("ui_move")
		_refresh()


func _cycle_mode() -> void:
	mode = (mode + 1) % 3
	AudioManager.play_ui("ui_move")
	_refresh()


func _cycle_diff() -> void:
	var i := DIFFS.find(str(SaveManager.data.difficulty))
	SaveManager.set_difficulty(DIFFS[(i + 1) % 3])
	AudioManager.play_ui("ui_move")
	_refresh()


func _back() -> void:
	AudioManager.play_ui("ui_back")
	SceneManager.goto("menu")


func _start() -> void:
	match mode:
		0:
			if not SaveManager.is_unlocked(sel):
				AudioManager.play_ui("ui_back")
				return
			AudioManager.play_ui("ui_confirm")
			GameManager.start_story(sel)
		1:
			if not SaveManager.is_unlocked(sel):
				AudioManager.play_ui("ui_back")
				return
			AudioManager.play_ui("ui_confirm")
			GameManager.start_practice(sel)
		2:
			if not SaveManager.data.boss_rush_unlocked:
				AudioManager.play_ui("ui_back")
				return
			AudioManager.play_ui("ui_confirm")
			GameManager.start_boss_rush()
