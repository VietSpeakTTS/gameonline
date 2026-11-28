extends Control
## Victory / defeat / stage-clear results with animated rows and buttons.


func show_results(title: String, color: Color, sub: String, lines: Array, buttons: Array) -> void:
	size = Vector2(1920, 1080)
	UIKit.rect(self, Vector2.ZERO, Vector2(1920, 1080), Color(0, 0, 0, 0.55))
	var p := Panel.new()
	p.position = Vector2(560, 150)
	p.size = Vector2(800, 780)
	add_child(p)
	var t := UIKit.label(self, title, Vector2(0, 180), 80, color, 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	t.pivot_offset = Vector2(960, 50)
	t.scale = Vector2(1.8, 1.8)
	create_tween().tween_property(t, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	UIKit.label(self, sub, Vector2(0, 290), 30, Color(1, 0.95, 0.8), 1920, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 360.0
	var i := 0
	for line in lines:
		var a := UIKit.label(self, str(line[0]), Vector2(620, y), 32, Color(0.85, 0.85, 1))
		var b := UIKit.label(self, str(line[1]), Vector2(1000, y), 32, UIKit.GOLD, 300, HORIZONTAL_ALIGNMENT_RIGHT, true)
		for n in [a, b]:
			n.modulate.a = 0.0
			create_tween().tween_property(n, "modulate:a", 1.0, 0.25).set_delay(0.15 * i)
		y += 56.0
		i += 1
	var items: Array = []
	for bt in buttons:
		items.append([bt[0], bt[1]])
	var n := items.size()
	var bw := 360.0
	var x0 := 960.0 - (n * bw + (n - 1) * 20.0) / 2.0
	var made: Array[Button] = []
	for k in n:
		var it: Array = items[k]
		made.append(UIKit.button(self, str(it[0]), Vector2(x0 + k * (bw + 20.0), 830), Vector2(bw, 76), it[1]))
	for k in made.size():
		made[k].focus_neighbor_left = made[(k - 1 + n) % n].get_path()
		made[k].focus_neighbor_right = made[(k + 1) % n].get_path()
	if made.size() > 0:
		made[0].grab_focus.call_deferred()
