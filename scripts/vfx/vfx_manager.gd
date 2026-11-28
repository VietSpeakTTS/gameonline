extends Node
## VFXManager: camera shake/zoom/focus, hit stop, slow motion, screen flash,
## screen-space shockwave + chromatic aberration + heat haze, speed lines,
## pooled particle presets, explosions, lightning, beams, rings, cracks,
## afterimages and text pops. All effects respect Settings (quality,
## screen shake, reduced flash).

const SCREEN_FX := preload("res://shaders/screen_fx.gdshader")
const SPEED_LINES := preload("res://shaders/speed_lines.gdshader")
const BEAM_SHADER := preload("res://shaders/energy_beam.gdshader")
const VIEW := Vector2(1920, 1080)
const MAX_SHAKE := 34.0
const MAX_PARTICLE_NODES := 160

## size = particle size in px, vel = [min,max], colors = gradient stops (HDR allowed)
const PRESETS := {
	"hit": {"amount": 16, "life": 0.28, "vel": [420, 950], "spread": 180.0, "gravity": 0.0, "size": [10, 22], "colors": [Color(4.0, 3.4, 1.6), Color(2.0, 0.7, 0.1, 0.0)], "add": true, "damp": 2200.0, "tex": "spark"},
	"hit_heavy": {"amount": 30, "life": 0.4, "vel": [600, 1400], "spread": 180.0, "gravity": 0.0, "size": [14, 34], "colors": [Color(5.0, 4.5, 2.5), Color(2.5, 0.8, 0.1, 0.0)], "add": true, "damp": 2600.0, "tex": "spark"},
	"block": {"amount": 14, "life": 0.25, "vel": [300, 700], "spread": 70.0, "gravity": 0.0, "size": [8, 18], "colors": [Color(1.8, 2.6, 4.0), Color(0.3, 0.6, 1.5, 0.0)], "add": true, "damp": 2000.0, "tex": "spark"},
	"dust": {"amount": 14, "life": 0.6, "vel": [80, 260], "spread": 70.0, "gravity": -60.0, "size": [26, 60], "colors": [Color(0.75, 0.68, 0.58, 0.7), Color(0.6, 0.55, 0.5, 0.0)], "add": false, "damp": 300.0, "tex": "soft"},
	"smoke": {"amount": 12, "life": 1.2, "vel": [60, 200], "spread": 180.0, "gravity": -120.0, "size": [60, 140], "colors": [Color(0.25, 0.22, 0.25, 0.75), Color(0.15, 0.13, 0.15, 0.0)], "add": false, "damp": 120.0, "tex": "soft"},
	"fire": {"amount": 22, "life": 0.6, "vel": [150, 520], "spread": 180.0, "gravity": -500.0, "size": [30, 70], "colors": [Color(4.0, 2.6, 0.8), Color(2.5, 0.6, 0.1, 0.7), Color(0.4, 0.1, 0.05, 0.0)], "add": true, "damp": 500.0, "tex": "soft"},
	"gold": {"amount": 20, "life": 0.7, "vel": [100, 420], "spread": 180.0, "gravity": -220.0, "size": [10, 24], "colors": [Color(4.0, 3.2, 1.0), Color(2.0, 1.2, 0.2, 0.0)], "add": true, "damp": 300.0, "tex": "soft"},
	"electric": {"amount": 18, "life": 0.22, "vel": [500, 1300], "spread": 180.0, "gravity": 0.0, "size": [6, 16], "colors": [Color(2.5, 4.0, 5.0), Color(0.5, 1.5, 3.0, 0.0)], "add": true, "damp": 3000.0, "tex": "spark"},
	"ice": {"amount": 16, "life": 0.6, "vel": [200, 600], "spread": 180.0, "gravity": 900.0, "size": [8, 18], "colors": [Color(2.2, 3.0, 3.6), Color(1.0, 1.6, 2.4, 0.0)], "add": true, "damp": 200.0, "tex": "spark"},
	"debris": {"amount": 16, "life": 1.1, "vel": [400, 1000], "spread": 60.0, "gravity": 2400.0, "size": [8, 20], "colors": [Color(0.45, 0.36, 0.28), Color(0.3, 0.25, 0.2, 0.0)], "add": false, "damp": 0.0, "tex": "square", "dir": Vector2(0, -1)},
	"skate_spark": {"amount": 10, "life": 0.3, "vel": [250, 650], "spread": 40.0, "gravity": 1400.0, "size": [6, 14], "colors": [Color(4.0, 2.6, 0.8), Color(2.0, 0.6, 0.1, 0.0)], "add": true, "damp": 200.0, "tex": "spark", "dir": Vector2(0, -1)},
	"ink": {"amount": 14, "life": 0.7, "vel": [200, 600], "spread": 180.0, "gravity": 1400.0, "size": [14, 30], "colors": [Color(0.35, 0.12, 0.5), Color(0.2, 0.05, 0.3, 0.0)], "add": false, "damp": 100.0, "tex": "soft"},
	"web": {"amount": 12, "life": 0.5, "vel": [150, 450], "spread": 180.0, "gravity": 600.0, "size": [8, 18], "colors": [Color(1.0, 1.0, 1.0, 0.9), Color(0.8, 0.8, 0.9, 0.0)], "add": false, "damp": 300.0, "tex": "soft"},
	"heal": {"amount": 20, "life": 0.9, "vel": [60, 200], "spread": 180.0, "gravity": -350.0, "size": [10, 22], "colors": [Color(1.0, 3.5, 1.4), Color(0.4, 1.5, 0.6, 0.0)], "add": true, "damp": 100.0, "tex": "soft"},
	"violet": {"amount": 18, "life": 0.5, "vel": [200, 700], "spread": 180.0, "gravity": 0.0, "size": [12, 28], "colors": [Color(3.0, 1.2, 4.0), Color(1.0, 0.2, 1.6, 0.0)], "add": true, "damp": 1200.0, "tex": "soft"},
	"confetti": {"amount": 60, "life": 2.2, "vel": [400, 1000], "spread": 50.0, "gravity": 900.0, "size": [8, 14], "colors": [Color(1, 0.9, 0.2), Color(1, 0.3, 0.5), Color(0.3, 0.8, 1, 0.0)], "add": false, "damp": 80.0, "tex": "square", "dir": Vector2(0, -1)},
}

var camera: Camera2D
var world_fx: Node2D
var dimmer: CanvasItem
var soft_tex: Texture2D
var spark_tex: Texture2D
var square_tex: Texture2D
var add_material: CanvasItemMaterial
var title_font: Font

var _trauma := 0.0
var _cam_home := Vector2(960, 540)
var _hitstop_until := 0
var _slowmo_scale := 1.0
var _slowmo_until := 0
var _last_flash := 0
var _last_tick := 0
var _pools: Dictionary = {}
var _particle_nodes := 0
var _overlay: CanvasLayer
var _flash_rect: ColorRect
var _speed_rect: ColorRect
var _speed_mat: ShaderMaterial
var _screen_rect: ColorRect
var _screen_mat: ShaderMaterial
var _wave := -1.0
var _wave_strength := 1.0
var _aberr := 0.0
var _speed := 0.0
var _speed_target := 0.0
var _heat := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	soft_tex = _radial_texture(64)
	spark_tex = _spark_texture()
	square_tex = _square_texture()
	add_material = CanvasItemMaterial.new()
	add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	title_font = load("res://assets/fonts/Bungee-Regular.ttf")
	_build_overlay()
	_last_tick = Time.get_ticks_msec()


func _radial_texture(size: int) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.65))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t


func _spark_texture() -> Texture2D:
	var img := Image.create(6, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 6:
			var a := (1.0 - absf(x - 2.5) / 3.0) * (1.0 - absf(y - 12.0) / 12.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a * 1.6, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _square_texture() -> Texture2D:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)


func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 5
	add_child(_overlay)
	_screen_rect = ColorRect.new()
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = SCREEN_FX
	_screen_rect.material = _screen_mat
	_screen_rect.visible = false
	_overlay.add_child(_screen_rect)
	_speed_rect = ColorRect.new()
	_speed_mat = ShaderMaterial.new()
	_speed_mat.shader = SPEED_LINES
	_speed_rect.material = _speed_mat
	_speed_rect.visible = false
	_overlay.add_child(_speed_rect)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_overlay.add_child(_flash_rect)
	for r in [_screen_rect, _speed_rect, _flash_rect]:
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = Vector2.ZERO
		r.size = VIEW


# --- registration ----------------------------------------------------------------

func register(cam: Camera2D, fx_root: Node2D, dim: CanvasItem) -> void:
	camera = cam
	world_fx = fx_root
	dimmer = dim
	_cam_home = cam.position
	_pools.clear()
	_particle_nodes = 0


func reset() -> void:
	camera = null
	world_fx = null
	dimmer = null
	_pools.clear()
	_particle_nodes = 0
	_trauma = 0.0
	_wave = -1.0
	_aberr = 0.0
	_heat = 0.0
	_screen_mat.set_shader_parameter("heat", 0.0)
	_speed = 0.0
	_speed_target = 0.0
	_hitstop_until = 0
	_slowmo_until = 0
	_slowmo_scale = 1.0
	Engine.time_scale = 1.0
	_flash_rect.color.a = 0.0
	_screen_rect.visible = false
	_speed_rect.visible = false


func quality() -> int:
	return SettingsManager.quality_level()


func quality_mult() -> float:
	return [0.35, 0.7, 1.0, 1.4][quality()]


# --- time ----------------------------------------------------------------------

func hitstop(frames: int) -> void:
	if GameManager.test_mode or frames <= 0:
		return
	var until := Time.get_ticks_msec() + int(frames * 1000.0 / 60.0)
	_hitstop_until = maxi(_hitstop_until, until)
	Engine.time_scale = 0.02


func slow_motion(scale_k: float, duration: float) -> void:
	if GameManager.test_mode:
		return
	_slowmo_scale = scale_k
	_slowmo_until = Time.get_ticks_msec() + int(duration * 1000.0)
	if _hitstop_until == 0:
		Engine.time_scale = scale_k


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := minf((now - _last_tick) / 1000.0, 0.1)
	_last_tick = now
	if _slowmo_until > 0 and now >= _slowmo_until:
		_slowmo_until = 0
		_slowmo_scale = 1.0
		if _hitstop_until == 0:
			Engine.time_scale = 1.0
	if _hitstop_until > 0 and now >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = _slowmo_scale
	# camera shake (camera only -> HUD never shakes)
	if is_instance_valid(camera):
		if _trauma > 0.0:
			var k: float = MAX_SHAKE * _trauma * _trauma * float(SettingsManager.get_value("shake_strength"))
			camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * k
			_trauma = maxf(0.0, _trauma - 1.8 * dt)
		else:
			camera.offset = Vector2.ZERO
	# screen shader
	if _wave >= 0.0:
		_wave += dt / 0.7
		if _wave >= 1.0:
			_wave = -1.0
			_screen_mat.set_shader_parameter("wave_radius", -1.0)
		else:
			_screen_mat.set_shader_parameter("wave_radius", _wave * 0.95)
			_screen_mat.set_shader_parameter("wave_strength", 0.045 * (1.0 - _wave) * _wave_strength)
	_aberr = maxf(0.0, _aberr - dt * 0.05)
	_screen_mat.set_shader_parameter("aberration", _aberr)
	_screen_rect.visible = quality() >= 2 and (_wave >= 0.0 or _aberr > 0.0005 or _heat > 0.0)
	_speed = move_toward(_speed, _speed_target, dt * 4.0)
	_speed_mat.set_shader_parameter("intensity", _speed)
	_speed_rect.visible = _speed > 0.01


# --- camera ---------------------------------------------------------------------

func shake(amount: float) -> void:
	if not SettingsManager.get_value("screen_shake"):
		return
	_trauma = minf(1.0, _trauma + amount)


func zoom_punch(amount: float, duration := 0.25) -> void:
	if not is_instance_valid(camera):
		return
	var tw := camera.create_tween().set_ignore_time_scale(true)
	tw.tween_property(camera, "zoom", Vector2.ONE * (1.0 + amount), duration * 0.3).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(camera, "zoom", Vector2.ONE, duration * 0.7).set_trans(Tween.TRANS_QUAD)


func focus(world_pos: Vector2, zoom: float, duration := 0.35) -> void:
	if not is_instance_valid(camera):
		return
	var half := VIEW / (2.0 * zoom)
	var p := Vector2(clampf(world_pos.x, half.x, VIEW.x - half.x), clampf(world_pos.y, half.y, VIEW.y - half.y))
	var tw := camera.create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(camera, "position", p, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(camera, "zoom", Vector2.ONE * zoom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func release(duration := 0.4) -> void:
	focus(_cam_home, 1.0, duration)


# --- screen effects ---------------------------------------------------------------

func flash(color: Color, strength := 0.6, duration := 0.15) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_flash < 120:
		return
	_last_flash = now
	if SettingsManager.get_value("reduced_flash"):
		strength *= 0.25
	_flash_rect.color = Color(color.r, color.g, color.b, strength)
	var tw := _flash_rect.create_tween().set_ignore_time_scale(true)
	tw.tween_property(_flash_rect, "color:a", 0.0, duration)


func shockwave(world_pos: Vector2, strength := 1.0) -> void:
	if quality() < 2 or not is_instance_valid(camera):
		return
	var sp: Vector2 = camera.get_viewport().get_canvas_transform() * world_pos
	_screen_mat.set_shader_parameter("wave_center", sp / VIEW)
	_wave = 0.0
	_wave_strength = strength


func aberration(amount := 0.012) -> void:
	if quality() >= 2:
		_aberr = maxf(_aberr, amount)


func heat(rect_world: Rect2, amount: float) -> void:
	if quality() < 2 or not is_instance_valid(camera):
		return
	var xf := camera.get_viewport().get_canvas_transform()
	var a: Vector2 = (xf * rect_world.position) / VIEW
	var b: Vector2 = (xf * rect_world.end) / VIEW
	_screen_mat.set_shader_parameter("heat_rect", Vector4(a.x, a.y, b.x, b.y))
	_heat = amount
	_screen_mat.set_shader_parameter("heat", amount)


func speed_lines(on: bool, intensity := 0.8, center_world := Vector2(-1, -1)) -> void:
	_speed_target = intensity if on else 0.0
	if on and center_world.x >= 0.0 and is_instance_valid(camera):
		var sp: Vector2 = camera.get_viewport().get_canvas_transform() * center_world
		_speed_mat.set_shader_parameter("center", sp / VIEW)
	elif on:
		_speed_mat.set_shader_parameter("center", Vector2(0.5, 0.5))


func dim(alpha: float, duration := 0.3) -> void:
	if not is_instance_valid(dimmer):
		return
	var tw := dimmer.create_tween().set_ignore_time_scale(true)
	tw.tween_property(dimmer, "modulate:a", alpha, duration)


# --- particles ------------------------------------------------------------------

func burst(pos: Vector2, preset: String, mult := 1.0, dir := Vector2.ZERO, tint := Color.WHITE) -> void:
	if not is_instance_valid(world_fx) or not PRESETS.has(preset):
		return
	var cfg: Dictionary = PRESETS[preset]
	var p := _get_particles(preset)
	if p == null:
		return
	p.global_position = pos
	p.amount = maxi(2, int(float(cfg.amount) * mult * quality_mult()))
	if dir != Vector2.ZERO:
		p.direction = dir.normalized()
		p.spread = minf(float(cfg.spread), 40.0)
	else:
		p.direction = cfg.get("dir", Vector2.RIGHT)
		p.spread = float(cfg.spread)
	p.modulate = tint
	p.restart()
	p.emitting = true


func _get_particles(preset: String) -> CPUParticles2D:
	var pool: Array = _pools.get(preset, [])
	_pools[preset] = pool
	while pool.size() > 0:
		var cand: CPUParticles2D = pool.pop_back()
		if is_instance_valid(cand):
			return cand
	if _particle_nodes >= MAX_PARTICLE_NODES:
		return null
	var cfg: Dictionary = PRESETS[preset]
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = float(cfg.life)
	p.initial_velocity_min = float(cfg.vel[0])
	p.initial_velocity_max = float(cfg.vel[1])
	p.gravity = Vector2(0, float(cfg.gravity))
	p.damping_min = float(cfg.damp) * 0.7
	p.damping_max = float(cfg.damp)
	var tex: Texture2D = soft_tex
	match str(cfg.tex):
		"spark":
			tex = spark_tex
			p.particle_flag_align_y = true
		"square":
			tex = square_tex
			p.angle_min = 0.0
			p.angle_max = 360.0
			p.angular_velocity_min = -500.0
			p.angular_velocity_max = 500.0
	p.texture = tex
	var tsize := maxf(tex.get_width(), tex.get_height())
	p.scale_amount_min = float(cfg.size[0]) / tsize
	p.scale_amount_max = float(cfg.size[1]) / tsize
	var ramp := Gradient.new()
	var cols: Array = cfg.colors
	ramp.set_color(0, cols[0])
	ramp.set_color(1, cols[cols.size() - 1])
	if cols.size() > 2:
		ramp.add_point(0.5, cols[1])
	p.color_ramp = ramp
	if cfg.add:
		p.material = add_material
	p.z_index = 20
	p.finished.connect(_on_particles_done.bind(p, preset))
	world_fx.add_child(p)
	_particle_nodes += 1
	return p


func _on_particles_done(p: CPUParticles2D, preset: String) -> void:
	if is_instance_valid(p) and _pools.has(preset):
		(_pools[preset] as Array).append(p)


# --- composite effects -------------------------------------------------------------

func glow(pos: Vector2, color: Color, size: float, duration := 0.3) -> Sprite2D:
	if not is_instance_valid(world_fx):
		return null
	var s := Sprite2D.new()
	s.texture = soft_tex
	s.material = add_material
	s.modulate = color
	s.position = pos
	s.z_index = 25
	var k := size / 64.0
	s.scale = Vector2(k, k) * 0.4
	world_fx.add_child(s)
	var tw := s.create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector2(k, k), duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, duration).set_delay(duration * 0.2)
	tw.chain().tween_callback(s.queue_free)
	return s


func ring(pos: Vector2, color: Color, radius: float, duration := 0.4, width := 10.0) -> void:
	if not is_instance_valid(world_fx):
		return
	var l := Line2D.new()
	l.default_color = color
	l.width = width
	l.material = add_material
	l.position = pos
	l.z_index = 24
	world_fx.add_child(l)
	var set_r := func(r: float) -> void:
		var pts := PackedVector2Array()
		for i in 49:
			var a := TAU * i / 48.0
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.45))
		l.points = pts
	var tw := l.create_tween().set_parallel(true)
	tw.tween_method(set_r, radius * 0.1, radius, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "width", 1.0, duration)
	tw.tween_property(l, "modulate:a", 0.0, duration)
	tw.chain().tween_callback(l.queue_free)


func explosion(pos: Vector2, size := 1.0, color := Color(3.0, 1.6, 0.4), sound := true) -> void:
	glow(pos, color, 320.0 * size, 0.4)
	glow(pos, Color(4, 4, 3.5), 140.0 * size, 0.18)
	burst(pos, "fire", size)
	burst(pos, "hit_heavy", size * 0.8)
	burst(pos, "smoke", size * 0.8)
	if size >= 0.8:
		burst(pos + Vector2(0, 20), "debris", size)
	ring(pos, color, 240.0 * size, 0.45, 14.0 * size)
	if size >= 1.0:
		shockwave(pos, minf(size, 1.5))
	shake(0.25 * size)
	if sound:
		AudioManager.play_sfx("explosion_big" if size >= 1.3 else "explosion", -2.0)


func lightning(from: Vector2, to: Vector2, color := Color(2.5, 3.5, 5.0), duration := 0.3, width := 10.0) -> void:
	if not is_instance_valid(world_fx):
		return
	var b := Bolt.new()
	b.setup(from, to, color, duration, width, add_material)
	world_fx.add_child(b)


func energy_beam(origin: Vector2, dir: Vector2, length: float, width: float, duration: float, color: Color) -> Node2D:
	if not is_instance_valid(world_fx):
		return null
	var b := Beam.new()
	b.setup(origin, dir, length, width, duration, color, BEAM_SHADER)
	world_fx.add_child(b)
	return b


func cracks(pos: Vector2, size := 1.0, glow_color := Color(3.0, 1.8, 0.4)) -> void:
	if not is_instance_valid(world_fx):
		return
	var c := Cracks.new()
	c.setup(pos, size, glow_color, add_material)
	world_fx.add_child(c)


func afterimage(src: CanvasItem, color := Color(2.0, 1.6, 0.4, 0.55), duration := 0.3) -> void:
	if not is_instance_valid(world_fx) or not is_instance_valid(src):
		return
	var tex: Texture2D = null
	var s := Sprite2D.new()
	if src is AnimatedSprite2D:
		var a := src as AnimatedSprite2D
		tex = a.sprite_frames.get_frame_texture(a.animation, a.frame)
		s.offset = a.offset
		s.centered = a.centered
		s.flip_h = a.flip_h
	elif src is Sprite2D:
		var sp := src as Sprite2D
		tex = sp.texture
		s.offset = sp.offset
		s.centered = sp.centered
		s.flip_h = sp.flip_h
	if tex == null:
		return
	s.texture = tex
	s.global_transform = (src as Node2D).global_transform
	s.modulate = color
	s.material = add_material
	s.z_index = 5
	world_fx.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, duration)
	tw.tween_callback(s.queue_free)


func text_pop(pos: Vector2, text: String, color := Color.WHITE, font_size := 44, duration := 0.8) -> void:
	if not is_instance_valid(world_fx):
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", title_font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1))
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(400, 60)
	l.pivot_offset = Vector2(200, 30)
	l.position = pos - Vector2(200, 30)
	l.z_index = 40
	l.scale = Vector2(1.6, 1.6)
	world_fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)
	tw.tween_property(l, "position:y", l.position.y - 70.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, duration * 0.5).set_delay(duration * 0.5)
	tw.tween_callback(l.queue_free)


# --- inner effect nodes ------------------------------------------------------------

class Bolt extends Node2D:
	var a: Vector2
	var b: Vector2
	var t := 0.0
	var dur := 0.3
	var w := 10.0
	var glow_line: Line2D
	var core: Line2D
	var _regen := 0.0

	func setup(from: Vector2, to: Vector2, color: Color, duration: float, width: float, mat: Material) -> void:
		a = from
		b = to
		dur = duration
		w = width
		z_index = 30
		glow_line = Line2D.new()
		glow_line.width = width * 3.0
		glow_line.default_color = Color(color.r, color.g, color.b, 0.45)
		glow_line.material = mat
		core = Line2D.new()
		core.width = width
		core.default_color = Color(color.r * 1.5 + 1.0, color.g * 1.5 + 1.0, color.b * 1.5 + 1.0)
		core.material = mat
		add_child(glow_line)
		add_child(core)
		_make()

	func _make() -> void:
		var pts := PackedVector2Array()
		var n := 12
		var perp := (b - a).orthogonal().normalized()
		for i in n + 1:
			var f := float(i) / n
			var off := 0.0 if i == 0 or i == n else randf_range(-1, 1) * (b - a).length() * 0.06
			pts.append(a.lerp(b, f) + perp * off)
		glow_line.points = pts
		core.points = pts

	func _process(delta: float) -> void:
		t += delta
		_regen -= delta
		if _regen <= 0.0:
			_regen = 0.04
			_make()
		modulate.a = 1.0 - clampf((t - dur * 0.6) / (dur * 0.4), 0.0, 1.0)
		if t >= dur:
			queue_free()


class Beam extends Node2D:
	var rect: ColorRect
	var length := 1000.0
	var width := 80.0
	var dur := 1.0
	var t := 0.0
	var origin_glow: Sprite2D

	func setup(origin: Vector2, dir: Vector2, len_px: float, w: float, duration: float, color: Color, shader: Shader) -> void:
		position = origin
		rotation = dir.angle()
		length = len_px
		width = w
		dur = duration
		z_index = 28
		rect = ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("beam_color", color)
		rect.material = m
		rect.size = Vector2(1, width)
		rect.position = Vector2(0, -width / 2.0)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)
		origin_glow = Sprite2D.new()
		origin_glow.texture = VFXManager.soft_tex
		origin_glow.material = VFXManager.add_material
		origin_glow.modulate = Color(color.r * 2.0, color.g * 2.0, color.b * 2.0)
		origin_glow.scale = Vector2.ONE * (width / 28.0)
		add_child(origin_glow)

	func _process(delta: float) -> void:
		t += delta
		var grow := clampf(t / 0.12, 0.0, 1.0)
		var shrink := 1.0 - clampf((t - dur + 0.2) / 0.2, 0.0, 1.0)
		var w := width * shrink * (1.0 + sin(t * 40.0) * 0.06)
		rect.size = Vector2(length * grow, w)
		rect.position = Vector2(0, -w / 2.0)
		origin_glow.scale = Vector2.ONE * (w / 24.0) * (1.0 + sin(t * 30.0) * 0.1)
		if t >= dur:
			queue_free()


class Cracks extends Node2D:
	var lines: Array[Line2D] = []
	var t := 0.0

	func setup(pos: Vector2, size: float, glow_color: Color, mat: Material) -> void:
		position = pos
		z_index = 2
		for i in 7:
			var dir := Vector2(randf_range(-1, 1), randf_range(-0.12, 0.12)).normalized()
			var pts := PackedVector2Array([Vector2.ZERO])
			var p := Vector2.ZERO
			for k in 5:
				p += dir.rotated(randf_range(-0.5, 0.5)) * randf_range(25, 55) * size
				p.y = clampf(p.y, -14.0, 14.0)
				pts.append(p)
			var dark := Line2D.new()
			dark.points = pts
			dark.width = 7.0 * size
			dark.default_color = Color(0.08, 0.06, 0.05, 0.9)
			add_child(dark)
			var hot := Line2D.new()
			hot.points = pts
			hot.width = 3.0 * size
			hot.default_color = glow_color
			hot.material = mat
			add_child(hot)
			lines.append(hot)

	func _process(delta: float) -> void:
		t += delta
		for l in lines:
			l.modulate.a = maxf(0.0, 1.0 - t / 0.8)
		modulate.a = 1.0 - clampf((t - 1.2) / 0.6, 0.0, 1.0)
		if t > 1.8:
			queue_free()
