extends CanvasLayer
## Pause menu (runs while the tree is paused).

signal closed

const SETTINGS := preload("res://scripts/ui/settings_menu.gd")

var _root: Control
var _sub: Control = null


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.size = Vector2(1920, 1080)
	add_child(_root)
	UIKit.rect(_root, Vector2.ZERO, Vector2(1920, 1080), Color(0, 0, 0, 0.6))
	var p := Panel.new()
	p.position = Vector2(660, 200)
	p.size = Vector2(600, 680)
	_root.add_child(p)
	UIKit.label(_root, "TẠM DỪNG", Vector2(0, 230), 72, UIKit.GOLD, 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	UIKit.menu(_root, [
		["TIẾP TỤC", _resume],
		["CHƠI LẠI", func(): SceneManager.goto("battle")],
		["CÀI ĐẶT", _open_settings],
		["VỀ MENU CHÍNH", func(): SceneManager.goto("menu")],
	], Vector2(700, 380), Vector2(520, 80), 24)
	UIKit.label(_root, "ESC: tiếp tục", Vector2(0, 820), 24, Color(0.8, 0.8, 0.9), 1920, HORIZONTAL_ALIGNMENT_CENTER)


func _resume() -> void:
	closed.emit()
	queue_free()


func _open_settings() -> void:
	_root.visible = false
	_sub = Control.new()
	_sub.set_script(SETTINGS)
	_sub.closed.connect(func():
		_sub.queue_free()
		_sub = null
		_root.visible = true
		UIKit.menu(_root, [], Vector2.ZERO)
		for c in _root.get_children():
			if c is Button:
				c.grab_focus()
				break)
	add_child(_sub)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _sub == null:
		get_viewport().set_input_as_handled()
		AudioManager.play_ui("ui_back")
		_resume()
