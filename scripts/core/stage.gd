extends Node2D
## Arena: parallax background (AI art), sky fallback, Vietnamese signboards
## composited with a real font, weather particles, lightning, neon flicker.

const SIGN_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")

var cfg: Dictionary = {}
var bg: Sprite2D
var signs_root: Node2D
var _neon: Array[CanvasItem] = []
var _lanterns: Array[Sprite2D] = []
var _t := 0.0
var _next_bolt := 4.0


func setup(stage_id: String) -> void:
	cfg = GameManager.stages.get(stage_id, {})
	var sky: Array = cfg.get("sky", ["#334", "#889"])
	var grad := Gradient.new()
	grad.set_color(0, Color(str(sky[0])))
	grad.set_color(1, Color(str(sky[1])))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 64
	gt.height = 64
	var skyr := Sprite2D.new()
	skyr.texture = gt
	skyr.centered = false
	skyr.scale = Vector2(2200.0 / 64.0, 1200.0 / 64.0)
	skyr.position = Vector2(-140, -60)
	skyr.z_index = -30
	add_child(skyr)
	bg = Sprite2D.new()
	var p := "res://assets/backgrounds/%s.png" % stage_id
	if ResourceLoader.exists(p):
		bg.texture = load(p)
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bg.centered = true
		var k := 2040.0 / bg.texture.get_width()
		bg.scale = Vector2(k, k)
		bg.position = Vector2(960, 540)
	var tint: Array = cfg.get("tint", [1, 1, 1])
	bg.modulate = Color(float(tint[0]), float(tint[1]), float(tint[2]))
	bg.z_index = -20
	add_child(bg)
	# street floor band so feet always read on the ground
	var floor_shade := Polygon2D.new()
	floor_shade.polygon = PackedVector2Array([Vector2(-100, GameManager.GROUND_Y - 6), Vector2(2020, GameManager.GROUND_Y - 6), Vector2(2020, 1200), Vector2(-100, 1200)])
	floor_shade.color = Color(0, 0, 0, 0.18)
	floor_shade.z_index = -15
	add_child(floor_shade)
	signs_root = Node2D.new()
	signs_root.z_index = -12
	add_child(signs_root)
	for s in cfg.get("signs", []):
		_make_sign(s)
	_weather(str(cfg.get("weather", "")))
	AudioManager.play_ambience(str(cfg.get("ambience", "")))


func _make_sign(s: Dictionary) -> void:
	var small: bool = s.get("small", false)
	var fsize := 30 if small else 40
	var txt := str(s.text)
	var w := SIGN_FONT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 48.0
	var h := fsize + 30.0
	var root := Node2D.new()
	root.position = Vector2(float(s.x), float(s.y))
	signs_root.add_child(root)
	var post_col := Color(0.12, 0.1, 0.1)
	if not small:
		var post := ColorRect.new()
		post.color = post_col
		post.size = Vector2(10, GameManager.GROUND_Y - float(s.y) - h)
		post.position = Vector2(w * 0.5 - 5, h)
		root.add_child(post)
	var panel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(str(s.bg))
	sb.border_color = Color(str(s.fg)).darkened(0.2)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	panel.add_theme_stylebox_override("panel", sb)
	panel.size = Vector2(w, h)
	root.add_child(panel)
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", SIGN_FONT)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", Color(str(s.fg)))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	l.size = Vector2(w, h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(l)
	if s.get("neon", false):
		var c := Color(str(s.fg))
		l.add_theme_color_override("font_color", Color(c.r * 2.2, c.g * 2.2, c.b * 2.2))
		_neon.append(l)


func _weather(kind: String) -> void:
	var p := CPUParticles2D.new()
	p.z_index = 15
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.position = Vector2(960, -40)
	p.emission_rect_extents = Vector2(1100, 10)
	var q := VFXManager.quality_mult()
	match kind:
		"rain", "storm", "drizzle":
			p.amount = int((260 if kind == "storm" else 160 if kind == "rain" else 70) * q)
			p.lifetime = 0.9
			p.direction = Vector2(-0.25, 1)
			p.spread = 3.0
			p.initial_velocity_min = 1500.0
			p.initial_velocity_max = 1900.0
			p.gravity = Vector2.ZERO
			p.texture = VFXManager.spark_tex
			p.particle_flag_align_y = true
			p.scale_amount_min = 1.0
			p.scale_amount_max = 1.8
			p.color = Color(0.7, 0.8, 1.0, 0.35)
		"petals":
			p.amount = int(40 * q)
			p.lifetime = 6.0
			p.direction = Vector2(-0.4, 1)
			p.spread = 25.0
			p.initial_velocity_min = 80.0
			p.initial_velocity_max = 160.0
			p.gravity = Vector2(-20, 40)
			p.angular_velocity_min = -180.0
			p.angular_velocity_max = 180.0
			p.texture = VFXManager.square_tex
			p.scale_amount_min = 1.0
			p.scale_amount_max = 1.6
			p.color = Color(0.95, 0.2, 0.15, 0.9)
		"dust", "lanterns":
			p.amount = int(30 * q)
			p.lifetime = 8.0
			p.position = Vector2(960, 600)
			p.emission_rect_extents = Vector2(1000, 400)
			p.direction = Vector2(0, -1)
			p.spread = 60.0
			p.initial_velocity_min = 10.0
			p.initial_velocity_max = 40.0
			p.gravity = Vector2.ZERO
			p.texture = VFXManager.soft_tex
			p.scale_amount_min = 0.08
			p.scale_amount_max = 0.18
			p.color = Color(2.0, 1.6, 0.8, 0.5) if kind == "lanterns" else Color(1, 1, 0.9, 0.35)
			p.material = VFXManager.add_material
		_:
			return
	p.emitting = true
	add_child(p)
	if kind == "lanterns":
		for i in 9:
			var g := Sprite2D.new()
			g.texture = VFXManager.soft_tex
			g.material = VFXManager.add_material
			g.position = Vector2(110 + i * 215, 120 + (i % 2) * 40)
			g.scale = Vector2(2.2, 2.6)
			g.modulate = Color(2.4, 0.9, 0.3, 0.55)
			g.z_index = -10
			add_child(g)
			_lanterns.append(g)


func _process(delta: float) -> void:
	_t += delta
	# subtle parallax with the hero position + camera shake
	var b = GameManager.battle
	if b and is_instance_valid(b.hero) and bg.texture:
		bg.position.x = lerpf(bg.position.x, 960.0 - (b.hero.global_position.x - 960.0) * 0.04, 4.0 * delta)
		signs_root.position.x = -(b.hero.global_position.x - 960.0) * 0.015
	for n in _neon:
		n.modulate.a = 0.55 if randf() < 0.02 else 1.0
	for i in _lanterns.size():
		_lanterns[i].modulate.a = 0.45 + 0.15 * sin(_t * 3.0 + i)
		_lanterns[i].position.y += sin(_t * 1.5 + i) * 0.1
	if cfg.get("lightning", false):
		_next_bolt -= delta
		if _next_bolt <= 0.0:
			_next_bolt = randf_range(5.0, 11.0)
			var x := randf_range(200, 1700)
			VFXManager.lightning(Vector2(x, -40), Vector2(x + randf_range(-200, 200), randf_range(250, 450)), Color(1.8, 2.2, 3.5), 0.25, 6)
			VFXManager.flash(Color(0.8, 0.85, 1.0), 0.22, 0.2)
			AudioManager.play_sfx("thunder", -12.0)
