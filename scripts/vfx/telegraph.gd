class_name Telegraph
extends Node2D
## Pulsing ground warning so every boss attack can be read and dodged.

var width := 300.0
var height := 0.0  # 0 = ground decal, >0 = vertical/horizontal band
var duration := 0.8
var color := Color(1.0, 0.15, 0.1)
var _t := 0.0


static func ground(parent: Node, x: float, w: float, dur: float, col := Color(1.0, 0.15, 0.1)) -> Telegraph:
	var t := Telegraph.new()
	t.position = Vector2(x, GameManager.GROUND_Y)
	t.width = w
	t.duration = dur
	t.color = col
	t.z_index = 3
	parent.add_child(t)
	return t


static func band(parent: Node, rect: Rect2, dur: float, col := Color(1.0, 0.2, 0.1)) -> Telegraph:
	var t := Telegraph.new()
	t.position = rect.position
	t.width = rect.size.x
	t.height = rect.size.y
	t.duration = dur
	t.color = col
	t.z_index = 3
	parent.add_child(t)
	return t


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= duration:
		queue_free()


func _draw() -> void:
	var k := _t / duration
	var pulse := 0.35 + 0.35 * absf(sin(_t * (10.0 + k * 20.0)))
	if height > 0.0:
		draw_rect(Rect2(0, 0, width, height), Color(color, pulse * 0.35))
		draw_rect(Rect2(0, 0, width, height), Color(color, pulse), false, 3.0)
		return
	var hw := width / 2.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, hw, Color(color, pulse * 0.45))
	draw_arc(Vector2.ZERO, hw, 0.0, TAU, 48, Color(color, 0.9), 6.0)
	draw_arc(Vector2.ZERO, hw * k, 0.0, TAU, 48, Color(1, 0.9, 0.4, 0.9), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 3:
		var y := -60.0 - i * 26.0 - fmod(_t * 120.0, 26.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-18, y), Vector2(18, y), Vector2(0, y + 16)]), Color(color, pulse))
