class_name Zone
extends Area2D
## Ground hazard (spider web / kraken ink): slows the hero while inside.

var kind := "web"
var width := 300.0
var duration := 6.0
var slow := 0.5
var _t := 0.0


static func spawn(parent: Node, kind_name: String, x: float, w: float, dur: float) -> Zone:
	var z := Zone.new()
	z.kind = kind_name
	z.width = w
	z.duration = dur
	z.monitorable = false
	z.collision_layer = 0
	z.collision_mask = Hurtbox.LAYER_HERO
	z.position = Vector2(x, GameManager.GROUND_Y)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(w, 120)
	cs.shape = r
	cs.position = Vector2(0, -60)
	z.add_child(cs)
	z.z_index = 1
	parent.add_child(z)
	return z


func _physics_process(delta: float) -> void:
	_t += delta
	for a in get_overlapping_areas():
		if a is Hurtbox and (a as Hurtbox).team == "hero":
			var e = (a as Hurtbox).entity
			if e and e.has_method("apply_slow"):
				e.apply_slow(slow, 0.25)
	queue_redraw()
	if _t >= duration:
		queue_free()


func _draw() -> void:
	var fade := clampf(minf(_t / 0.3, (duration - _t) / 0.6), 0.0, 1.0)
	var hw := width / 2.0
	if kind == "web":
		var c := Color(0.95, 0.95, 1.0, 0.55 * fade)
		for i in 9:
			var x := -hw + width * i / 8.0
			draw_line(Vector2(x, 0), Vector2(x * 0.6, -70), c, 2.0)
		for k in 4:
			var y := -12.0 - k * 16.0
			var pts := PackedVector2Array()
			for i in 17:
				var f := float(i) / 16.0
				pts.append(Vector2(lerpf(-hw, hw, f) * (1.0 - k * 0.1), y + sin(f * PI * 8.0) * 4.0))
			draw_polyline(pts, c, 2.0)
	else:
		for i in 7:
			var f := float(i) / 6.0
			var r := 40.0 + 20.0 * sin(_t * 2.0 + i)
			draw_circle(Vector2(lerpf(-hw + 30, hw - 30, f), -10 - 6 * sin(_t * 3.0 + i)), r, Color(0.18, 0.04, 0.28, 0.6 * fade))
