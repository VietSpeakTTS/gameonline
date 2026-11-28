extends Control
## Main menu: CHƠI GAME · TIẾP TỤC · CHỌN MÀN · HƯỚNG DẪN · CÀI ĐẶT · KỶ LỤC · THOÁT

const SETTINGS := preload("res://scripts/ui/settings_menu.gd")

var _hero: AnimatedSprite2D
var _menu_root: Control
var _t := 0.0


func _ready() -> void:
	size = Vector2(1920, 1080)
	UIKit.background(self, "res://assets/ui/title_art.png", 0.25)
	var grad := UIKit.rect(self, Vector2(0, 640), Vector2(1920, 440), Color(0, 0, 0, 0.35))
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.logo(self, 960, 40, 1.0)
	_menu_root = Control.new()
	_menu_root.size = Vector2(1920, 1080)
	add_child(_menu_root)
	_build_menu()
	UIKit.label(self, "V1.0 · Godot 4 · ↑↓ chọn · ENTER/SPACE xác nhận · F11 toàn màn hình", Vector2(0, 1036), 22,
		Color(0.85, 0.85, 1, 0.8), 1920, HORIZONTAL_ALIGNMENT_CENTER)
	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(960, 1100)
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(1000, 10)
	sparks.amount = 40
	sparks.lifetime = 4.0
	sparks.direction = Vector2(0, -1)
	sparks.initial_velocity_min = 80
	sparks.initial_velocity_max = 220
	sparks.gravity = Vector2.ZERO
	sparks.texture = VFXManager.soft_tex
	sparks.scale_amount_min = 0.1
	sparks.scale_amount_max = 0.25
	sparks.color = Color(1, 0.8, 0.3, 0.7)
	sparks.material = VFXManager.add_material
	add_child(sparks)
	AudioManager.play_music("music_menu")
	AudioManager.stop_ambience()


func _build_menu() -> void:
	for c in _menu_root.get_children():
		c.queue_free()
	var has_progress := int(SaveManager.data.unlocked) > 1
	UIKit.menu(_menu_root, [
		["CHƠI GAME", func(): GameManager.start_story(0)],
		["TIẾP TỤC", func(): GameManager.start_story(mini(int(SaveManager.data.unlocked) - 1, 5)), has_progress],
		["CHỌN MÀN", func(): SceneManager.goto("stage_select")],
		["HƯỚNG DẪN", func(): SceneManager.goto("how_to")],
		["CÀI ĐẶT", _open_settings],
		["KỶ LỤC", func(): SceneManager.goto("records")],
		["THOÁT", func(): SceneManager.quit()],
	], Vector2(700, 430), Vector2(520, 70), 14)


func _open_settings() -> void:
	_menu_root.visible = false
	var s := Control.new()
	s.set_script(SETTINGS)
	s.closed.connect(func():
		s.queue_free()
		_menu_root.visible = true
		_build_menu())
	add_child(s)
