class_name BossBase
extends CharacterBody2D
## Boss finite state machine: INTRO → OBSERVE → (MOVE) → PREPARE (telegraph)
## → ATTACK → RECOVERY (punish window) …, plus HIT, STUNNED (poise break),
## ENRAGE, PHASE transitions and DEFEAT. Subclasses define `attacks()` and
## `_attack(id, t, delta) -> bool` (true = finished).

signal defeated
signal phase_changed(phase: int)
signal alert(text: String, color: Color)

enum S { INTRO, OBSERVE, MOVE, PREPARE, ATTACK, RECOVERY, HIT, STUNNED, ENRAGE, PHASE, DEFEAT }

const TENTACLE := preload("res://scripts/vfx/tentacle.gd")

@export var boss_id := "spider_king"

var cfg: Dictionary = {}
var diff: Dictionary = {}
var state: int = S.INTRO
var state_t := 0.0
var hp := 1000.0
var max_hp := 1000.0
var phase := 1
var enraged := false
var facing := -1
var frozen := false
var cur: Dictionary = {}
var atk_t := 0.0
var v: Dictionary = {}  # per-attack scratch vars
var cooldowns: Dictionary = {}
var poise_acc := 0.0
var knock_x := 0.0
var slow_t := 0.0
var intro_x := 1450.0
var sprite: Sprite2D
var fx_mat: ShaderMaterial
var hurtbox: Hurtbox
var warn: Label
var aura: CPUParticles2D
var textures: Dictionary = {}
var _t := 0.0
var _idle_wait := 0.6
var _prep := 0.5
var _leap: Dictionary = {}
var _defeat_t := 0.0


func _ready() -> void:
	_setup()
	cfg = GameManager.bosses.get(boss_id, {})
	diff = GameManager.diff()
	max_hp = float(cfg.get("hp", 2000)) * float(diff.boss_hp)
	hp = max_hp
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var body := RectangleShape2D.new()
	var bsz: Array = cfg.get("body", [240, 160])
	body.size = Vector2(float(bsz[0]), float(bsz[1]))
	cs.shape = body
	cs.position = Vector2(0, -body.size.y / 2.0)
	add_child(cs)
	var hb: Array = cfg.get("hurtbox", [300, 350])
	hurtbox = Hurtbox.attach(self, "boss", Vector2(float(hb[0]), float(hb[1])), Vector2(0, -float(hb[1]) / 2.0))
	for pose in ["idle", "attack", "hurt", "special"]:
		var p := "res://assets/bosses/%s/%s.png" % [boss_id, pose]
		textures[pose] = load(p) if ResourceLoader.exists(p) else null
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.offset = Vector2(-128, -250)
	sprite.scale = Vector2(GameManager.PX, GameManager.PX)
	sprite.texture = textures.idle
	fx_mat = ShaderMaterial.new()
	fx_mat.shader = preload("res://shaders/sprite_fx.gdshader")
	sprite.material = fx_mat
	fx_mat.set_shader_parameter("flash", 0.0)
	add_child(sprite)
	warn = Label.new()
	warn.text = "!"
	warn.add_theme_font_override("font", VFXManager.title_font)
	warn.add_theme_font_size_override("font_size", 96)
	warn.add_theme_color_override("font_color", Color(1, 0.25, 0.15))
	warn.add_theme_color_override("font_outline_color", Color(0.1, 0, 0))
	warn.add_theme_constant_override("outline_size", 14)
	warn.position = Vector2(-30, -float(hb[1]) - 170)
	warn.visible = false
	add_child(warn)
	aura = CPUParticles2D.new()
	aura.emitting = false
	aura.amount = int(30 * VFXManager.quality_mult())
	aura.lifetime = 0.9
	aura.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	aura.emission_rect_extents = Vector2(float(hb[0]) * 0.45, float(hb[1]) * 0.45)
	aura.position = Vector2(0, -float(hb[1]) / 2.0)
	aura.gravity = Vector2(0, -260)
	aura.texture = VFXManager.soft_tex
	aura.scale_amount_min = 0.3
	aura.scale_amount_max = 0.7
	aura.color = Color(3.0, 0.6, 0.3, 0.7)
	aura.material = VFXManager.add_material
	add_child(aura)


## Override for per-boss init.
func _setup() -> void:
	pass


## Override: list of attack dicts {id, weight, min, max, cd, prep, rec, pose, phase, weak}
func attacks() -> Array:
	return []


## Override: return true when the attack is finished.
func _attack(_id: String, _t2: float, _delta: float) -> bool:
	return true


## Override: called when an attack enters PREPARE (draw extra telegraphs).
func _telegraph(_id: String) -> void:
	pass


## Override: armor / shell damage multipliers.
func damage_taken_mult() -> float:
	return 1.0


func on_phase(_n: int) -> void:
	pass


# --- helpers --------------------------------------------------------------------

func hero() -> Node2D:
	var b = GameManager.battle
	return b.hero if b and is_instance_valid(b.hero) else null


func hero_x() -> float:
	var h := hero()
	return h.global_position.x if h else global_position.x - 300.0


func dist() -> float:
	return absf(hero_x() - global_position.x)


func dir_to_hero() -> int:
	return 1 if hero_x() > global_position.x else -1


func root() -> Node2D:
	return GameManager.battle.projectile_root


func spd() -> float:
	return float(cfg.speed) * float(diff.move) * (1.25 if enraged else 1.0) * (0.6 if slow_t > 0.0 else 1.0)


func hitdata(dmg: float, extra := {}) -> Dictionary:
	var h := {"damage": dmg * (1.15 if enraged else 1.0), "dir": facing, "knockback": Vector2(420, -120), "hitstun": 0.35}
	h.merge(extra, true)
	return h


## Forward-space rect (x>0 = in front). centered=true means rect is around the boss.
func melee(rect: Rect2, dmg: float, extra := {}, frames := 8) -> void:
	var r := rect
	if facing < 0:
		r.position.x = -r.position.x - r.size.x
	Hitbox.spawn(self, self, "boss", r, hitdata(dmg, extra), frames)


func shoot(s: Dictionary) -> void:
	s["team"] = "boss"
	s["owner"] = self
	if not s.has("hit"):
		s["hit"] = hitdata(50)
	Projectile.fire(s)


func aim_vel(from: Vector2, speed: float, y_off := -150.0) -> Vector2:
	var h := hero()
	var target := (h.global_position + Vector2(0, y_off)) if h else from + Vector2(facing * 100, 0)
	return (target - from).normalized() * speed


func ground_wave(dir: int, speed: float, dmg: float, col := Color(2.5, 1.4, 0.5), radius := 38.0) -> void:
	shoot({"pos": global_position + Vector2(dir * 140, -20), "vel": Vector2(dir * speed, 0), "life": 2.4,
		"radius": radius, "color": col, "visual": "wave", "ground": true, "pierce": true, "impact": "spark",
		"hit": hitdata(dmg, {"knockback": Vector2(520, -300)})})


func telegraph_ground(x: float, w: float, dur: float) -> void:
	Telegraph.ground(root(), x, w, dur)


func lightning_column(x: float, delay: float, dmg: float) -> void:
	telegraph_ground(x, 160, delay)
	get_tree().create_timer(delay, false).timeout.connect(func() -> void:
		if not is_instance_valid(self) or state == S.DEFEAT or GameManager.battle == null:
			return
		var g := GameManager.GROUND_Y
		VFXManager.lightning(Vector2(x + randf_range(-60, 60), -40), Vector2(x, g), Color(3.5, 1.5, 4.0), 0.3, 16)
		VFXManager.burst(Vector2(x, g), "electric", 1.0)
		VFXManager.flash(Color(0.9, 0.7, 1.0), 0.2, 0.1)
		AudioManager.play_sfx("lightning_strike", -3.0)
		Hitbox.spawn(root(), self, "boss", Rect2(x - 60, 0, 120, g), hitdata(dmg, {"knockdown": true, "knockback": Vector2(300, -500)}), 5))


func tentacle_at(x: float, dmg: float) -> void:
	var t: Node2D = TENTACLE.new()
	t.position = Vector2(x, GameManager.GROUND_Y)
	t.z_index = 6
	root().add_child(t)
	VFXManager.burst(Vector2(x, GameManager.GROUND_Y), "debris", 0.8)
	VFXManager.cracks(Vector2(x, GameManager.GROUND_Y), 0.8, Color(2.0, 0.6, 3.0))
	Hitbox.spawn(root(), self, "boss", Rect2(x - 55, GameManager.GROUND_Y - 420, 110, 420),
		hitdata(dmg, {"knockdown": true, "knockback": Vector2(260, -600)}), 18)


func start_leap(target_x: float, height: float, dur: float) -> void:
	var tx := clampf(target_x, GameManager.ARENA_LEFT + 150.0, GameManager.ARENA_RIGHT - 150.0)
	_leap = {"from": global_position, "to": Vector2(tx, GameManager.GROUND_Y), "h": height, "dur": dur, "t": 0.0}
	telegraph_ground(tx, 380, dur)
	AudioManager.play_sfx("jump", 0.0)


func leaping() -> bool:
	return not _leap.is_empty()


func roar() -> void:
	AudioManager.play_sfx("boss_roar")
	VFXManager.shake(0.5)
	VFXManager.ring(global_position + Vector2(0, -200), Color(3, 1, 0.5), 520, 0.6, 16)
	VFXManager.shockwave(global_position + Vector2(0, -200), 1.0)


func spawn_minion(kind: String, x: float) -> void:
	if GameManager.battle and GameManager.battle.minion_count() < 5:
		GameManager.battle.spawn_minion(kind, x)


func knock_back(px: float) -> void:
	knock_x += px * 0.5


func freeze(on: bool) -> void:
	frozen = on


func start_fight() -> void:
	_set_state(S.OBSERVE)
	_idle_wait = 0.8


func _set_state(s: int) -> void:
	state = s
	state_t = 0.0
	if hurtbox:
		hurtbox.enabled = s not in [S.INTRO, S.ENRAGE, S.PHASE, S.DEFEAT]


# --- main loop ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if frozen:
		return
	_t += delta
	state_t += delta
	slow_t = maxf(0.0, slow_t - delta)
	poise_acc = maxf(0.0, poise_acc - 25.0 * delta)
	for k in cooldowns.keys():
		cooldowns[k] = float(cooldowns[k]) - delta
	if state in [S.OBSERVE, S.MOVE, S.RECOVERY, S.PREPARE] and not leaping():
		facing = dir_to_hero()
	match state:
		S.INTRO:
			if global_position.x > intro_x + 5.0:
				velocity.x = -float(cfg.speed) * 1.2
			else:
				velocity.x = 0.0
		S.OBSERVE:
			velocity.x = move_toward(velocity.x, 0.0, 2000.0 * delta)
			_idle_wait -= delta
			if _idle_wait <= 0.0:
				_choose()
		S.MOVE:
			var r: Array = cfg.get("pref_range", [300, 700])
			var d := dist()
			var dir := 0
			if d > float(r[1]):
				dir = facing
			elif d < float(r[0]):
				dir = -facing
			velocity.x = move_toward(velocity.x, dir * spd(), 2400.0 * delta)
			if dir == 0 or state_t > 1.3:
				_set_state(S.OBSERVE)
				_idle_wait = 0.1
		S.PREPARE:
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * delta)
			if state_t >= _prep:
				warn.visible = false
				fx_mat.set_shader_parameter("flash", 0.0)
				_set_state(S.ATTACK)
				atk_t = 0.0
				v = {}
		S.ATTACK:
			atk_t += delta
			if _attack(str(cur.id), atk_t, delta):
				_set_state(S.RECOVERY)
		S.RECOVERY:
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * delta)
			if state_t >= float(cur.get("rec", 0.6)) * (0.8 if enraged else 1.0):
				_set_state(S.OBSERVE)
				_idle_wait = randf_range(0.25, 0.7) * float(diff.cooldown) * (0.7 if enraged else 1.0)
		S.HIT:
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * delta)
			if state_t > 0.28:
				_set_state(S.OBSERVE)
				_idle_wait = 0.2
		S.STUNNED:
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * delta)
			if state_t > 2.2:
				_set_state(S.OBSERVE)
				_idle_wait = 0.2
		S.ENRAGE, S.PHASE:
			velocity.x = 0.0
			if state_t > 1.8:
				hurtbox.enabled = true
				_set_state(S.OBSERVE)
				_idle_wait = 0.3
		S.DEFEAT:
			_defeat_update(delta)
	if not _leap.is_empty():
		_update_leap(delta)
	else:
		if not is_on_floor():
			velocity.y += 2800.0 * delta
		velocity.x += knock_x
		knock_x = move_toward(knock_x, 0.0, 3000.0 * delta)
		move_and_slide()
		velocity.x -= knock_x
	var margin := float((cfg.get("body", [240, 160]) as Array)[0]) * 0.5
	global_position.x = clampf(global_position.x, GameManager.ARENA_LEFT + margin, GameManager.ARENA_RIGHT - margin)
	_update_visual(delta)


func _update_leap(delta: float) -> void:
	_leap.t = float(_leap.t) + delta
	var k := clampf(float(_leap.t) / float(_leap.dur), 0.0, 1.0)
	var p: Vector2 = (_leap.from as Vector2).lerp(_leap.to, k)
	p.y -= sin(k * PI) * float(_leap.h)
	global_position = p
	velocity = Vector2.ZERO
	if k >= 1.0:
		_leap = {}
		on_land()


## Override: called when a leap lands.
func on_land() -> void:
	VFXManager.burst(global_position, "dust", 1.6)
	VFXManager.burst(global_position, "debris", 1.0)
	VFXManager.cracks(global_position, 1.2)
	VFXManager.shake(0.55)
	AudioManager.play_sfx("slam")
	Hitbox.spawn(self, self, "boss", Rect2(-230, -170, 460, 170), hitdata(100, {"knockdown": true, "knockback": Vector2(520, -520)}), 6)


func _choose() -> void:
	var options: Array = []
	var total := 0.0
	var d := dist()
	for a in attacks():
		if int(a.get("phase", 1)) > phase:
			continue
		if float(cooldowns.get(a.id, 0.0)) > 0.0:
			continue
		if d < float(a.get("min", 0)) or d > float(a.get("max", 99999)):
			continue
		options.append(a)
		total += float(a.get("weight", 1.0))
	if options.is_empty():
		_set_state(S.MOVE)
		return
	var r := randf() * total
	for a in options:
		r -= float(a.get("weight", 1.0))
		if r <= 0.0:
			cur = a
			break
	if r > 0.0:
		cur = options.back()
	cooldowns[cur.id] = float(cur.get("cd", 2.0)) * float(diff.cooldown) * (0.75 if enraged else 1.0)
	_prep = float(cur.get("prep", 0.5)) * float(diff.prepare) * (0.85 if enraged else 1.0)
	_set_state(S.PREPARE)
	warn.visible = true
	if cur.get("warn", "") != "":
		alert.emit(str(cur.warn), Color(1, 0.35, 0.25))
		AudioManager.play_sfx("warning", -4.0)
	_telegraph(str(cur.id))


# --- damage ---------------------------------------------------------------------------

func take_hit(hit: Dictionary, _source: Node) -> float:
	if state in [S.INTRO, S.ENRAGE, S.PHASE, S.DEFEAT]:
		return 0.0
	var mult := damage_taken_mult()
	if state == S.STUNNED:
		mult *= 1.5
	elif state == S.RECOVERY:
		mult *= float(cur.get("weak", 1.2))
	var dmg := float(hit.get("damage", 10)) * mult
	hp = maxf(0.0, hp - dmg)
	fx_mat.set_shader_parameter("flash_color", Color.WHITE)
	var tw := create_tween()
	tw.tween_method(func(x: float): fx_mat.set_shader_parameter("flash", x), 0.85, 0.0, 0.12)
	if mult < 0.5 and randf() < 0.35:
		VFXManager.text_pop(global_position + Vector2(0, -float((cfg.hurtbox as Array)[1]) * 0.7), "GIÁP CỨNG!", Color(0.7, 0.85, 1), 34)
		AudioManager.play_sfx("block", -6.0)
	elif mult >= 1.4 and randf() < 0.3:
		VFXManager.text_pop(global_position + Vector2(0, -float((cfg.hurtbox as Array)[1]) * 0.7), "ĐIỂM YẾU!", Color(1, 0.8, 0.2), 34)
	var kb: Vector2 = hit.get("knockback", Vector2(100, 0))
	var resist := 0.12 if state == S.ATTACK else 0.35
	knock_x += float(hit.get("dir", -facing)) * absf(kb.x) * resist
	if float(hit.get("slow", 0.0)) > 0.0:
		slow_t = float(hit.slow)
	if str(hit.get("element", "")) == "shock" and randf() < 0.15:
		poise_acc += 40.0
	AudioManager.play_sfx("boss_hurt", -10.0, 0.1)
	if state not in [S.ATTACK, S.STUNNED]:
		poise_acc += float(hit.get("poise", 5))
		if poise_acc >= float(cfg.get("poise", 200)):
			poise_acc = 0.0
			warn.visible = false
			_leap = {}
			_set_state(S.STUNNED)
			alert.emit("CHOÁNG!", Color(1, 0.9, 0.3))
			AudioManager.play_sfx("crit")
		elif float(hit.get("damage", 0)) >= 80.0 and state in [S.OBSERVE, S.MOVE, S.RECOVERY]:
			_set_state(S.HIT)
	if hp <= 0.0:
		_die()
	else:
		_check_thresholds()
	return dmg


func _check_thresholds() -> void:
	var ratio := hp / max_hp
	var phases: Array = cfg.get("phases", [])
	if phase - 1 < phases.size() and ratio <= float(phases[phase - 1]):
		phase += 1
		_begin_transition(S.PHASE)
		phase_changed.emit(phase)
		on_phase(phase)
		alert.emit("GIAI ĐOẠN %d!" % phase, Color(1, 0.4, 0.2))
	elif not enraged and cfg.has("enrage_at") and ratio <= float(cfg.enrage_at):
		enraged = true
		_begin_transition(S.ENRAGE)
		alert.emit("NỔI GIẬN!", Color(1, 0.3, 0.2))


func _begin_transition(s: int) -> void:
	warn.visible = false
	_leap = {}
	_set_state(s)
	hurtbox.enabled = false
	roar()
	VFXManager.flash(Color(1, 0.4, 0.3), 0.35, 0.25)
	aura.emitting = true


func _die() -> void:
	_set_state(S.DEFEAT)
	_leap = {}
	warn.visible = false
	aura.emitting = false
	hurtbox.enabled = false
	for c in get_children():
		if c is Hitbox:
			c.queue_free()
	_defeat_t = 0.0
	defeated.emit()


func _defeat_update(delta: float) -> void:
	velocity.x = 0.0
	_defeat_t += delta
	var hb: Array = cfg.hurtbox
	if int(_defeat_t * 10.0) != int((_defeat_t - delta) * 10.0) and _defeat_t < 2.4:
		var p := global_position + Vector2(randf_range(-float(hb[0]) * 0.5, float(hb[0]) * 0.5), -randf_range(40, float(hb[1])))
		VFXManager.explosion(p, randf_range(0.6, 1.1), Color(3.5, 1.8, 0.5), int(_defeat_t * 10.0) % 3 == 0)
	sprite.position = Vector2(randf_range(-6, 6), _defeat_t * 40.0)
	if _defeat_t > 2.4:
		sprite.modulate.a = maxf(0.0, 1.0 - (_defeat_t - 2.4) / 0.8)


# --- visuals --------------------------------------------------------------------------------

func _pose(name: String) -> void:
	var t: Texture2D = textures.get(name)
	if t == null:
		t = textures.idle
	if sprite.texture != t:
		sprite.texture = t


func _update_visual(delta: float) -> void:
	sprite.flip_h = facing < 0
	var base := GameManager.PX
	var sc := Vector2(base, base)
	var off := Vector2.ZERO
	var rot := 0.0
	match state:
		S.INTRO, S.OBSERVE:
			_pose("idle")
			sc.y *= 1.0 + sin(_t * 2.5) * 0.015
		S.MOVE:
			_pose("idle")
			off.y = -absf(sin(_t * 8.0)) * 10.0
			rot = sin(_t * 8.0) * 0.03
		S.PREPARE:
			_pose(str(cur.get("prep_pose", "special")))
			off.x = sin(_t * 70.0) * 4.0
			fx_mat.set_shader_parameter("flash_color", Color(1.0, 0.45, 0.1))
			fx_mat.set_shader_parameter("flash", 0.25 + 0.25 * sin(_t * 24.0))
			warn.position.y = -float((cfg.hurtbox as Array)[1]) - 170.0 - absf(sin(_t * 10.0)) * 20.0
		S.ATTACK:
			_pose(str(cur.get("pose", "attack")))
			sc.x *= 1.04
		S.RECOVERY:
			_pose("idle")
			sc.y *= 0.97
		S.HIT, S.STUNNED:
			_pose("hurt")
			if state == S.STUNNED:
				rot = sin(_t * 6.0) * 0.05
		S.ENRAGE, S.PHASE:
			_pose("special")
			off.x = sin(_t * 80.0) * 6.0
		S.DEFEAT:
			_pose("hurt")
	if leaping():
		_pose("special")
	sprite.scale = sc
	if state != S.DEFEAT:
		sprite.position = off
	sprite.rotation = rot
	var tint := Color(1, 1, 1)
	if enraged or phase >= 3:
		tint = Color(1.3, 0.85, 0.8)
	tint = _tint(tint)
	fx_mat.set_shader_parameter("tint", tint)
	queue_redraw()


## Override to change sprite tint (armor, shell).
func _tint(t: Color) -> Color:
	return t


func _draw() -> void:
	var hb: Array = cfg.get("hurtbox", [300, 350])
	var gy := GameManager.GROUND_Y - global_position.y
	draw_set_transform(Vector2(0, gy), 0.0, Vector2(1.0, 0.18))
	draw_circle(Vector2.ZERO, float(hb[0]) * 0.55, Color(0, 0, 0, 0.38))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if state == S.STUNNED:
		for i in 4:
			var a := _t * 4.0 + TAU * i / 4.0
			var p := Vector2(cos(a) * 90.0, -float(hb[1]) - 40.0 + sin(a) * 22.0)
			draw_circle(p, 12.0, Color(3, 2.6, 0.6))
	_draw_extra()


func _draw_extra() -> void:
	pass
