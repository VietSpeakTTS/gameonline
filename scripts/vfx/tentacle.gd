extends Node2D
## Procedural tentacle bursting out of the ground (Kraken Lord / Monster Emperor).

var height := 420.0
var width := 70.0
var color := Color(0.45, 0.15, 0.6)
var _t := 0.0
const LIFE := 0.75


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= LIFE:
		queue_free()


func _draw() -> void:
	var grow := clampf(_t / 0.12, 0.0, 1.0) * (1.0 - clampf((_t - LIFE + 0.2) / 0.2, 0.0, 1.0))
	var h := height * grow
	if h <= 2.0:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var f := float(i) / n
		var w := width * (1.0 - f * 0.85)
		var x := sin(f * 5.0 + _t * 14.0) * 26.0 * f
		left.append(Vector2(x - w / 2.0, -f * h))
		right.append(Vector2(x + w / 2.0, -f * h))
	right.reverse()
	var poly := left + right
	draw_colored_polygon(poly, color)
	draw_polyline(poly, Color(0.15, 0.03, 0.2), 4.0, true)
	for i in range(1, n, 2):
		var f := float(i) / n
		var x := sin(f * 5.0 + _t * 14.0) * 26.0 * f
		draw_circle(Vector2(x + width * 0.18 * (1.0 - f), -f * h), 7.0 * (1.0 - f * 0.7), Color(0.95, 0.6, 0.85))
