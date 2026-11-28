extends Node
## Scene switching with a fade transition.

const SCENES := {
	"boot": "res://scenes/core/boot.tscn",
	"menu": "res://scenes/ui/main_menu.tscn",
	"stage_select": "res://scenes/ui/stage_select.tscn",
	"settings": "res://scenes/ui/settings_screen.tscn",
	"how_to": "res://scenes/ui/how_to_play.tscn",
	"records": "res://scenes/ui/records.tscn",
	"credits": "res://scenes/ui/credits.tscn",
	"ending": "res://scenes/ui/ending.tscn",
	"battle": "res://scenes/core/battle.tscn",
}

var _layer: CanvasLayer
var _fade: ColorRect
var _busy := false
var current := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)


func goto(key: String, fade := 0.25) -> void:
	if _busy:
		return
	_busy = true
	current = key
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_fade, "color:a", 1.0, fade)
	await tw.finished
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameManager.battle = null
	VFXManager.reset()
	get_tree().change_scene_to_file(SCENES.get(key, key))
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween().set_ignore_time_scale(true)
	tw2.tween_property(_fade, "color:a", 0.0, fade)
	_busy = false


func quit() -> void:
	get_tree().quit()
