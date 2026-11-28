class_name Hero
extends CharacterBody2D
## GOLDEN HERO: skating superhero. FSM-driven movement, 4-hit melee chain,
## blocking, weapons, energy specials (8 skills), ultimate cinematic.

signal skill_used(id: String)
signal hit_landed(damage: float, crit: bool)
signal took_damage(amount: float)
signal weapon_changed(id: String, ammo: int)
signal message(text: String, color: Color)
signal died

enum S { INTRO, IDLE, MOVE, AIR, CROUCH, ATTACK, SHOOT, CHARGE, CAST, HIT, KNOCKDOWN, GETUP, VICTORY, DEFEAT }

const FRAMES_DIR := "res://assets/characters/hero/"
const SKILL_ORDER: Array[String] = ["energy_ball", "dragon_beam", "fire_dragon", "solar_bomb",
	"thunder_storm", "ground_shockwave", "golden_awakening", "ultimate"]
const ANIMS := {
	"idle": [["idle_0", "idle_1"], 2.5, true],
	"skate": [["skate_0", "skate_1"], 6.0, true],
	"skate_back": [["skate_1", "skate_0"], 4.0, true],
	"jump": [["jump_0"], 1.0, false],
	"fall": [["fall_0"], 1.0, false],
	"crouch": [["crouch_0"], 1.0, false],
	"block": [["block_0"], 1.0, false],
	"punch": [["punch_0", "punch_1"], 1.0, false],
	"kick": [["kick_0", "kick_1"], 1.0, false],
	"shoot": [["shoot_0"], 1.0, false],
	"charge": [["charge_0"], 1.0, false],
	"energy": [["energy_0"], 1.0, false],
	"ultimate": [["ultimate_0"], 1.0, false],
	"hit": [["hit_0"], 1.0, false],
	"knockdown": [["knockdown_0"], 1.0, false],
	"victory": [["victory_0"], 1.0, false],
	"defeat": [["defeat_0"], 1.0, false],
}

var cfg: Dictionary = {}
var state: int = S.INTRO
var state_t := 0.0
var facing := 1
var hp := 1000.0
var max_hp := 1000.0
var energy := 100.0
var energy_max := 100.0
var ultimate := 0.0
var ultimate_max := 100.0
var weapon_id := ""
var ammo := 0
var cooldowns: Dictionary = {}
var buffs: Dictionary = {}
var shield_hp := 0.0
var practice := false
var stats := {"damage_dealt": 0.0, "damage_taken": 0.0, "skills": 0}

var _speed := 560.0
var _accel := 3200.0
var _friction := 1800.0
var _gravity := 2800.0
var _slow_t := 0.0
var _slow_k := 1.0
var _invuln := 0.0
var _stun := 0.0
var _block_flash := 0.0
var _combo_step := 0
var _last_atk_end := -10.0
var _atk: Dictionary = {}
var _atk_spawned := false
var _queued := false
var _charge_t := 0.0
var _charge_snd := false
var _cast_id := ""
var _cast_cfg: Dictionary = {}
var _released := false
var _ult: Dictionary = {}
var _fire_cd := 0.0
var _fx_t := 0.0
var _brake_t := 0.0
var _skate_t := 0.0
var _was_air := false
var _t := 0.0

var sprite: AnimatedSprite2D
var fx_mat: ShaderMaterial
var hurtbox: Hurtbox
var aura: Sprite2D
var wheel_glow: Sprite2D
var shield_fx: Sprite2D
var weapon_sprite: Sprite2D
var charge_particles: CPUParticles2D
var _orb: Sprite2D


func _ready() -> void:
	cfg = GameManager.hero_cfg
	max_hp = float(cfg.hp)
	hp = max_hp
	energy_max = float(cfg.energy_max)
	energy = energy_max * 0.5
	ultimate_max = float(cfg.ultimate_max)
	_speed = float(cfg.speed)
	_accel = float(cfg.accel)
	_friction = float(cfg.friction)
	_gravity = float(cfg.gravity)
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 8.0
	var cs := CollisionShape2D.new()
	var body := RectangleShape2D.new()
	body.size = Vector2(60, 230)
	cs.shape = body
	cs.position = Vector2(0, -115)
	add_child(cs)
	_build_visuals()
	hurtbox = Hurtbox.attach(self, "hero", Vector2(80, 250), Vector2(0, -125))
	_play("idle")


func _build_visuals() -> void:
	var add := VFXManager.add_material
	aura = Sprite2D.new()
	aura.texture = VFXManager.soft_tex
	aura.material = add
	aura.position = Vector2(0, -140)
	aura.scale = Vector2(6, 8)
	aura.modulate = Color(1.7, 1.25, 0.35, 0.0)
	add_child(aura)
	wheel_glow = Sprite2D.new()
	wheel_glow.texture = VFXManager.soft_tex
	wheel_glow.material = add
	wheel_glow.position = Vector2(0, -6)
	wheel_glow.scale = Vector2(2.4, 0.45)
	wheel_glow.modulate = Color(3.0, 2.0, 0.4, 0.3)
	add_child(wheel_glow)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = _build_frames()
	sprite.centered = false
	sprite.offset = Vector2(-96, -188)
	sprite.scale = Vector2(GameManager.PX, GameManager.PX)
	fx_mat = ShaderMaterial.new()
	fx_mat.shader = preload("res://shaders/sprite_fx.gdshader")
	sprite.material = fx_mat
	fx_mat.set_shader_parameter("flash", 0.0)
	add_child(sprite)
	weapon_sprite = Sprite2D.new()
	weapon_sprite.scale = Vector2(3, 3)
	weapon_sprite.position = Vector2(70, -165)
	weapon_sprite.visible = false
	add_child(weapon_sprite)
	shield_fx = Sprite2D.new()
	shield_fx.texture = VFXManager.soft_tex
	shield_fx.material = add
	shield_fx.position = Vector2(0, -140)
	shield_fx.scale = Vector2(5.5, 6.5)
	shield_fx.modulate = Color(0.8, 1.6, 3.0, 0.45)
	shield_fx.visible = false
	add_child(shield_fx)
	charge_particles = CPUParticles2D.new()
	charge_particles.emitting = false
	charge_particles.amount = int(36 * VFXManager.quality_mult())
	charge_particles.lifetime = 0.45
	charge_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	charge_particles.emission_sphere_radius = 190.0
	charge_particles.gravity = Vector2.ZERO
	charge_particles.radial_accel_min = -1600.0
	charge_particles.radial_accel_max = -1100.0
	charge_particles.texture = VFXManager.soft_tex
	charge_particles.scale_amount_min = 0.15
	charge_particles.scale_amount_max = 0.35
	charge_particles.color = Color(2.4, 1.8, 0.6)
	charge_particles.material = add
	charge_particles.position = Vector2(0, -150)
	add_child(charge_particles)


func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var fallback: Texture2D = _tex("idle_0")
	for anim in ANIMS:
		var def: Array = ANIMS[anim]
		sf.add_animation(anim)
		sf.set_animation_speed(anim, float(def[1]))
		sf.set_animation_loop(anim, bool(def[2]))
		for fname in def[0]:
			var t := _tex(str(fname))
			sf.add_frame(anim, t if t else fallback)
	return sf


func _tex(fname: String) -> Texture2D:
	var p := FRAMES_DIR + fname + ".png"
	return load(p) if ResourceLoader.exists(p) else null


# --- helpers --------------------------------------------------------------------

func _set_state(s: int) -> void:
	if s != state:
		state = s
		state_t = 0.0


func _play(anim: String, frame := -1) -> void:
	if sprite.animation != anim:
		sprite.play(anim)
	if frame >= 0:
		sprite.frame = frame
		sprite.pause()


func boss() -> Node2D:
	var b = GameManager.battle
	return b.boss if b and is_instance_valid(b.boss) else null


func hand_pos() -> Vector2:
	return global_position + Vector2(facing * 105, -175)


func dmg_mult() -> float:
	var m := float(cfg.attack)
	if buffs.has("damage"):
		m *= float(GameManager.items.damage.value)
	if buffs.has("awakening"):
		m *= float(GameManager.skills.golden_awakening.damage_mult)
	return m


func speed_mult() -> float:
	var m := 1.0
	if buffs.has("speed"):
		m *= float(GameManager.items.speed.value)
	if buffs.has("awakening"):
		m *= float(GameManager.skills.golden_awakening.speed_mult)
	if _slow_t > 0.0:
		m *= _slow_k
	return m


func _face_boss() -> void:
	var b := boss()
	if b:
		var d := b.global_position.x - global_position.x
		if absf(d) > 10.0:
			facing = 1 if d > 0.0 else -1


func add_energy(v: float) -> void:
	energy = clampf(energy + v, 0.0, energy_max)


func add_ultimate(v: float) -> void:
	ultimate = clampf(ultimate + v, 0.0, ultimate_max)


func is_busy() -> bool:
	return state in [S.CAST, S.KNOCKDOWN, S.GETUP, S.VICTORY, S.DEFEAT, S.INTRO]


# --- main loop ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	state_t += delta
	_tick_timers(delta)
	var grounded := is_on_floor()
	var ix := Input.get_axis("move_left", "move_right")
	var down := Input.is_action_pressed("crouch")
	if state in [S.IDLE, S.MOVE, S.AIR, S.CROUCH]:
		_face_boss()
	match state:
		S.INTRO, S.VICTORY, S.DEFEAT:
			velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
		S.IDLE, S.MOVE:
			if not grounded:
				_set_state(S.AIR)
			elif _try_special(ix, down, true):
				pass
			elif _try_attack(true, down):
				pass
			elif Input.is_action_just_pressed("jump"):
				_jump(ix)
			elif down:
				_set_state(S.CROUCH)
			else:
				_skate(ix, delta)
				_set_state(S.MOVE if ix != 0.0 or absf(velocity.x) > 60.0 else S.IDLE)
		S.CROUCH:
			velocity.x = move_toward(velocity.x, 0.0, _friction * 2.0 * delta)
			if not _try_special(ix, down, true) and not _try_attack(true, true):
				if not down:
					_set_state(S.IDLE)
		S.AIR:
			velocity.x = move_toward(velocity.x, ix * _speed * speed_mult(), _accel * 0.6 * delta)
			if not _try_special(ix, down, false):
				_try_attack(false, false)
			if grounded and state_t > 0.05:
				_land()
		S.ATTACK:
			_update_attack(delta, grounded)
		S.SHOOT:
			_update_shoot(delta, ix)
		S.CHARGE:
			_update_charge(delta)
		S.CAST:
			_update_cast(delta)
		S.HIT:
			velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
			if state_t >= _stun and grounded:
				_set_state(S.IDLE)
		S.KNOCKDOWN:
			if grounded:
				velocity.x = move_toward(velocity.x, 0.0, _friction * 1.5 * delta)
			if grounded and state_t > 0.9:
				if hp <= 0.0:
					_set_state(S.DEFEAT)
					died.emit()
				else:
					_set_state(S.GETUP)
					VFXManager.burst(global_position, "dust", 0.7)
		S.GETUP:
			if state_t > 0.3:
				_invuln = 1.0
				_set_state(S.IDLE)
	var hover: bool = state == S.CAST and _cast_id in ["thunder_storm", "ultimate", "golden_awakening"]
	if hover:
		velocity.y = move_toward(velocity.y, 0.0, 6000.0 * delta)
	elif not grounded:
		velocity.y += _gravity * delta
	move_and_slide()
	global_position.x = clampf(global_position.x, GameManager.ARENA_LEFT, GameManager.ARENA_RIGHT)
	if grounded and not _was_air:
		pass
	_was_air = not is_on_floor()
	_update_visuals(delta, ix)


func _tick_timers(delta: float) -> void:
	_invuln = maxf(0.0, _invuln - delta)
	_slow_t = maxf(0.0, _slow_t - delta)
	_block_flash = maxf(0.0, _block_flash - delta)
	_fire_cd = maxf(0.0, _fire_cd - delta)
	for k in cooldowns.keys():
		cooldowns[k] = maxf(0.0, float(cooldowns[k]) - delta)
	for k in buffs.keys():
		buffs[k] = float(buffs[k]) - delta
		if float(buffs[k]) <= 0.0:
			buffs.erase(k)
			if k == "shield":
				shield_hp = 0.0
	if state not in [S.CHARGE, S.CAST, S.DEFEAT]:
		var regen := float(cfg.energy_regen) * (2.0 if buffs.has("awakening") else 1.0)
		if practice:
			regen *= 4.0
		add_energy(regen * delta)


func _skate(ix: float, delta: float) -> void:
	var target := ix * _speed * speed_mult()
	if ix != 0.0:
		var braking := signf(ix) != signf(velocity.x) and absf(velocity.x) > 300.0
		velocity.x = move_toward(velocity.x, target, _accel * (1.6 if braking else 1.0) * delta)
		if braking and _brake_t <= 0.0:
			_brake_t = 0.35
			AudioManager.play_sfx("skate_brake", -6.0)
		if braking:
			VFXManager.burst(global_position + Vector2(-signf(velocity.x) * 10.0, -6), "skate_spark", 0.5,
				Vector2(-signf(ix) * 0.6, -1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
	_brake_t -= delta


func _jump(ix: float) -> void:
	velocity.y = -float(cfg.jump)
	velocity.x = ix * _speed * speed_mult()
	_set_state(S.AIR)
	AudioManager.play_sfx("jump", -4.0)
	VFXManager.burst(global_position, "dust", 0.6)


func _land() -> void:
	_set_state(S.IDLE)
	AudioManager.play_sfx("land", -6.0)
	VFXManager.burst(global_position, "dust", 0.8)
	sprite.scale = Vector2(GameManager.PX * 1.12, GameManager.PX * 0.86)


# --- melee & weapons -----------------------------------------------------------------

func _try_attack(grounded: bool, down: bool) -> bool:
	if not (Input.is_action_just_pressed("attack") or InputManager.buffered("attack", 5)):
		return false
	if Input.is_action_pressed("special"):
		return false
	InputManager.consume("attack")
	if weapon_id != "":
		_set_state(S.SHOOT)
		_fire_weapon()
		return true
	if not grounded:
		_start_attack(cfg.air_kick)
	elif down:
		_start_attack(cfg.low_kick)
	else:
		var now := Time.get_ticks_msec() / 1000.0
		if now - _last_atk_end > float(cfg.combo_window):
			_combo_step = 0
		_start_attack(cfg.melee[_combo_step])
		_combo_step = (_combo_step + 1) % (cfg.melee as Array).size()
	return true


func _start_attack(a: Dictionary) -> void:
	_atk = a
	_atk_spawned = false
	_queued = false
	_set_state(S.ATTACK)
	if is_on_floor():
		velocity.x = facing * 140.0
	AudioManager.play_sfx(str(a.anim), -8.0, 0.1)


func _update_attack(delta: float, grounded: bool) -> void:
	var st := float(_atk.startup)
	var act := float(_atk.active)
	var rec := float(_atk.recovery)
	_play(str(_atk.anim), 0 if state_t < st else 1)
	if grounded:
		velocity.x = move_toward(velocity.x, 0.0, _friction * 1.5 * delta)
	elif _atk.id != "air_kick":
		pass
	if state_t >= st and not _atk_spawned:
		_atk_spawned = true
		var b: Array = _atk.box
		var rect := Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
		if facing < 0:
			rect.position.x = -rect.position.x - rect.size.x
		var crit := randf() < float(cfg.crit_chance)
		var kb: Array = _atk.knockback
		var hit := {
			"damage": float(_atk.damage) * dmg_mult() * (float(cfg.crit_mult) if crit else 1.0),
			"dir": facing, "knockback": Vector2(float(kb[0]), float(kb[1])),
			"hitstun": float(_atk.hitstun), "hitstop": int(_atk.hitstop), "poise": float(_atk.poise),
			"crit": crit, "melee": true, "heavy": _atk.get("heavy", false),
		}
		Hitbox.spawn(self, self, "hero", rect, hit, int(act * 60.0) + 2)
	if state_t >= st and (Input.is_action_just_pressed("attack") or InputManager.buffered("attack", 4)):
		_queued = true
		InputManager.consume("attack")
	if state_t >= st + act:
		# cancel windows: specials, ultimate, next combo hit
		if _try_special(0.0, Input.is_action_pressed("crouch"), grounded):
			return
		if _queued and grounded and _atk.id in ["punch1", "punch2", "kick1"]:
			_last_atk_end = Time.get_ticks_msec() / 1000.0
			_start_attack(cfg.melee[_combo_step])
			_combo_step = (_combo_step + 1) % (cfg.melee as Array).size()
			return
	if state_t >= st + act + rec or (not grounded and _atk.id != "air_kick" and state_t > st + act):
		_last_atk_end = Time.get_ticks_msec() / 1000.0
		_set_state(S.IDLE if grounded else S.AIR)
	elif _atk.id == "air_kick" and grounded and state_t > st:
		_land()


func _fire_weapon() -> void:
	if weapon_id == "" or _fire_cd > 0.0:
		return
	var w: Dictionary = GameManager.weapons[weapon_id]
	_fire_cd = 1.0 / float(w.rate)
	var col: Array = w.color
	var spd := float(w.speed)
	Projectile.fire({
		"team": "hero", "owner": self, "pos": hand_pos() + Vector2(facing * 30, 10),
		"vel": Vector2(facing * spd, 0), "life": float(w.range) / spd, "radius": float(w.radius),
		"color": Color(float(col[0]), float(col[1]), float(col[2])), "visual": str(w.visual),
		"impact": str(w.impact), "impact_size": float(w.get("impact_size", 1.0)), "aoe": float(w.get("aoe", 0)),
		"pierce": bool(w.get("pierce", false)), "sfx": str(w.sfx),
		"hit": {"damage": float(w.damage) * dmg_mult(), "knockback": Vector2(60, 0), "hitstop": 1,
			"poise": float(w.get("poise", 2)), "slow": float(w.get("slow", 0)), "element": str(w.effect)},
	})
	VFXManager.glow(hand_pos() + Vector2(facing * 40, 10), Color(col[0], col[1], col[2]), 70, 0.1)
	velocity.x -= facing * 40.0
	ammo -= 1
	weapon_changed.emit(weapon_id, ammo)
	if ammo <= 0:
		message.emit("HẾT ĐẠN!", Color(1, 0.5, 0.4))
		weapon_id = ""
		weapon_changed.emit("", 0)


func _update_shoot(delta: float, ix: float) -> void:
	_play("shoot")
	velocity.x = move_toward(velocity.x, ix * _speed * 0.4, _accel * delta)
	if Input.is_action_pressed("attack") and weapon_id != "":
		_fire_weapon()
	elif state_t > 0.18:
		_set_state(S.IDLE)
	if _try_special(ix, false, is_on_floor()):
		return


func pickup_weapon(id: String) -> void:
	weapon_id = id
	ammo = int(GameManager.weapons[id].ammo)
	var p := "res://assets/weapons/%s.png" % id
	weapon_sprite.texture = load(p) if ResourceLoader.exists(p) else null
	weapon_changed.emit(id, ammo)
	AudioManager.play_sfx("pickup")


func apply_item(id: String) -> void:
	var it: Dictionary = GameManager.items[id]
	match id:
		"heal":
			hp = minf(max_hp, hp + float(it.value))
			VFXManager.burst(global_position + Vector2(0, -140), "heal", 1.2)
		"energy":
			add_energy(float(it.value))
			VFXManager.burst(global_position + Vector2(0, -140), "electric", 1.0)
		"speed", "damage":
			buffs[id] = float(it.duration)
			VFXManager.burst(global_position + Vector2(0, -140), "gold", 1.0)
		"shield":
			buffs["shield"] = float(it.duration)
			shield_hp = float(it.value)
			AudioManager.play_sfx("shield")
	AudioManager.play_sfx("powerup")


# --- specials -------------------------------------------------------------------------

func _try_special(ix: float, down: bool, grounded: bool) -> bool:
	if not (Input.is_action_just_pressed("special") or InputManager.buffered("special", 5)):
		return false
	var attack_held := Input.is_action_pressed("attack") or InputManager.buffered("attack", 10)
	InputManager.consume("special")
	if attack_held and ultimate >= ultimate_max:
		InputManager.consume("attack")
		return _cast("ultimate")
	if not grounded:
		if Input.is_action_pressed("jump") and state_t < 0.4:
			return _cast("thunder_storm") or _cast("energy_ball")
		return _cast("energy_ball")
	if Input.is_action_pressed("jump"):
		return _cast("thunder_storm") or _cast("energy_ball")
	if down:
		return _cast("ground_shockwave") or _cast("energy_ball")
	var fwd := ix * facing
	if fwd > 0.3:
		return _cast("fire_dragon") or _cast("energy_ball")
	if fwd < -0.3:
		return _cast("solar_bomb") or _cast("energy_ball")
	_charge_t = 0.0
	_charge_snd = false
	_set_state(S.CHARGE)
	velocity.x *= 0.3
	return true


func can_cast(id: String) -> bool:
	var s: Dictionary = GameManager.skills[id]
	if float(cooldowns.get(id, 0.0)) > 0.0:
		return false
	if id == "ultimate":
		return ultimate >= ultimate_max
	return energy >= float(s.get("energy", 0))


func _cast(id: String) -> bool:
	if not can_cast(id):
		if id != "energy_ball":
			message.emit("CHƯA ĐỦ NĂNG LƯỢNG" if float(cooldowns.get(id, 0.0)) <= 0.0 else "ĐANG HỒI CHIÊU", Color(1, 0.6, 0.4))
			AudioManager.play_ui("ui_back")
		return false
	var s: Dictionary = GameManager.skills[id]
	if id == "ultimate":
		ultimate = 0.0
	else:
		energy -= float(s.get("energy", 0))
	cooldowns[id] = float(s.cooldown)
	_cast_id = id
	_cast_cfg = s
	_released = false
	_ult = {}
	_set_state(S.CAST)
	stats.skills += 1
	skill_used.emit(id)
	velocity.x *= 0.2
	match id:
		"solar_bomb", "golden_awakening":
			AudioManager.play_sfx("charge", -2.0)
			charge_particles.emitting = true
		"thunder_storm":
			AudioManager.play_sfx("thunder", -2.0)
			VFXManager.dim(0.45, 0.25)
		"ultimate":
			_invuln = 3.5
			AudioManager.play_sfx("charge")
			charge_particles.emitting = true
			if GameManager.battle:
				GameManager.battle.freeze_enemies(true)
			VFXManager.focus(global_position + Vector2(0, -160), 1.55, 0.35)
			VFXManager.dim(0.65, 0.3)
	return true


func _update_charge(delta: float) -> void:
	_charge_t += delta
	velocity.x = move_toward(velocity.x, 0.0, _friction * 2.0 * delta)
	_play("charge")
	charge_particles.emitting = true
	if not _charge_snd and _charge_t > 0.15:
		_charge_snd = true
		AudioManager.play_sfx("charge", -4.0)
	if _charge_t > 1.4 and int(_charge_t * 10.0) % 2 == 0:
		VFXManager.burst(global_position, "gold", 0.3)
	if Input.is_action_just_pressed("attack"):
		charge_particles.emitting = false
		_set_state(S.IDLE)
		return
	if not Input.is_action_pressed("special"):
		charge_particles.emitting = false
		if _charge_t < 0.3:
			_cast("energy_ball")
		elif _charge_t < 1.4:
			if not _cast("dragon_beam"):
				_cast("energy_ball")
		else:
			if not _cast("golden_awakening") and not _cast("dragon_beam"):
				_cast("energy_ball")
		if state == S.CHARGE:
			_set_state(S.IDLE)


func _update_cast(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
	if _cast_id == "ultimate":
		_update_ultimate()
		return
	var windup := float(_cast_cfg.windup)
	var pose := str(_cast_cfg.pose)
	if _cast_id == "solar_bomb" or _cast_id == "golden_awakening":
		_play("ultimate" if state_t < windup else "energy")
		if _cast_id == "solar_bomb":
			_update_orb()
	else:
		_play("charge" if state_t < windup * 0.6 else pose)
	if not _released and state_t >= windup:
		_released = true
		charge_particles.emitting = false
		_release(_cast_id)
	if state_t >= float(_cast_cfg.total):
		_end_cast()


func _end_cast() -> void:
	charge_particles.emitting = false
	_set_state(S.IDLE if is_on_floor() else S.AIR)


func _skill_hit(dmg: float, extra := {}) -> Dictionary:
	var crit := randf() < float(cfg.crit_chance) * 0.5
	var h := {"damage": dmg * dmg_mult() * (float(cfg.crit_mult) if crit else 1.0), "dir": facing,
		"knockback": Vector2(260, 0), "hitstop": 3, "poise": 14, "crit": crit, "skill": true}
	h.merge(extra, true)
	return h


func _col(arr: Array) -> Color:
	return Color(float(arr[0]), float(arr[1]), float(arr[2]))


func _release(id: String) -> void:
	var s: Dictionary = GameManager.skills[id]
	var root: Node2D = GameManager.battle.projectile_root if GameManager.battle else get_parent()
	match id:
		"energy_ball":
			Projectile.fire({"team": "hero", "owner": self, "pos": hand_pos(), "vel": Vector2(facing * float(s.speed), 0),
				"life": 1.4, "radius": 22.0, "color": _col(s.color), "visual": "orb", "impact": "spark",
				"sfx": "energy_ball", "hit": _skill_hit(float(s.damage))})
			VFXManager.glow(hand_pos(), _col(s.color), 140, 0.15)
		"dragon_beam":
			var hp_ := hand_pos()
			var length := (GameManager.ARENA_RIGHT + 150.0 - hp_.x) if facing > 0 else (hp_.x + 150.0)
			VFXManager.energy_beam(hp_, Vector2(facing, 0), length, float(s.width), float(s.duration), _col(s.color))
			var rx := hp_.x if facing > 0 else hp_.x - length
			Hitbox.spawn(root, self, "hero", Rect2(rx, hp_.y - s.width * 0.45, length, s.width * 0.9),
				_skill_hit(float(s.damage), {"knockback": Vector2(140, 0), "hitstop": 1, "poise": 6}),
				int(float(s.duration) * 60.0), int(s.tick))
			VFXManager.shockwave(hp_, 0.8)
			VFXManager.shake(0.45)
			VFXManager.zoom_punch(0.04)
			VFXManager.heat(Rect2(rx, hp_.y - 120, length, 240), 1.0)
			get_tree().create_timer(float(s.duration)).timeout.connect(func(): VFXManager.heat(Rect2(), 0.0))
			VFXManager.glow(Vector2(hp_.x + facing * length * 0.5, GameManager.GROUND_Y), Color(2.0, 1.4, 0.3, 0.6), 600, float(s.duration))
			AudioManager.play_sfx("beam")
			velocity.x = -facing * 220.0
		"fire_dragon":
			Projectile.fire({"team": "hero", "owner": self, "pos": hand_pos(), "vel": Vector2(facing * float(s.speed), 0),
				"life": 1.8, "radius": 30.0, "color": _col(s.color), "visual": "dragon", "impact": "explosion",
				"impact_size": 1.0, "sfx": "fire_dragon", "hit": _skill_hit(float(s.damage), {"knockback": Vector2(420, -120), "element": "fire", "poise": 30})})
			VFXManager.burst(hand_pos(), "fire", 1.0)
		"thunder_storm":
			var b := boss()
			var bx := b.global_position.x if b else global_position.x + facing * 500.0
			for i in int(s.strikes):
				var delay := 0.05 + i * 0.17
				var x := bx + (randf_range(-60, 60) if i < 3 else randf_range(-220, 220))
				get_tree().create_timer(delay).timeout.connect(_lightning_strike.bind(x, float(s.damage)))
			get_tree().create_timer(1.2).timeout.connect(func(): VFXManager.dim(0.0, 0.4))
		"ground_shockwave":
			var feet := global_position
			VFXManager.ring(feet, Color(3.0, 2.0, 0.6), 460, 0.5, 18)
			VFXManager.cracks(feet, 1.3)
			VFXManager.burst(feet, "debris", 1.4)
			VFXManager.burst(feet, "dust", 1.6)
			VFXManager.shockwave(feet, 1.2)
			VFXManager.shake(0.6)
			AudioManager.play_sfx("shockwave")
			Hitbox.spawn(root, self, "hero", Rect2(feet.x - 220, feet.y - 180, 440, 180),
				_skill_hit(60, {"knockback": Vector2(500, -260), "poise": 30}), 4)
			for d in [facing, -facing]:
				Projectile.fire({"team": "hero", "owner": self, "pos": feet + Vector2(d * 60, -20), "vel": Vector2(d * 950, 0),
					"life": 1.0, "radius": 36.0, "color": _col(s.color), "visual": "wave", "ground": true, "pierce": true,
					"impact": "spark", "hit": _skill_hit(float(s.damage) * (1.0 if d == facing else 0.5), {"knockback": Vector2(700, -150), "poise": 35})})
		"solar_bomb":
			if is_instance_valid(_orb):
				_orb.queue_free()
			Projectile.fire({"team": "hero", "owner": self, "pos": global_position + Vector2(facing * 60, -300),
				"vel": Vector2(facing * float(s.speed), 160), "life": 2.5, "radius": 60.0, "color": _col(s.color),
				"visual": "bomb", "impact": "explosion", "impact_size": 1.8, "aoe": 200.0, "explode_on_ground": true,
				"hit": _skill_hit(float(s.damage), {"knockback": Vector2(600, -300), "poise": 60, "element": "fire"})})
			AudioManager.play_sfx("solar_bomb")
		"golden_awakening":
			buffs["awakening"] = float(s.duration)
			VFXManager.flash(Color(1, 0.85, 0.3), 0.6, 0.3)
			VFXManager.shockwave(global_position + Vector2(0, -140), 1.3)
			VFXManager.ring(global_position, Color(4, 3, 1), 500, 0.6, 20)
			VFXManager.burst(global_position, "debris", 1.2, Vector2.UP)
			VFXManager.burst(global_position + Vector2(0, -140), "gold", 2.0)
			VFXManager.dim(0.0, 0.6)
			VFXManager.shake(0.5)
			AudioManager.play_sfx("transform")
			message.emit("THỨC TỈNH HOÀNG KIM!", Color(1, 0.85, 0.3))


func _update_orb() -> void:
	if not _released:
		if not is_instance_valid(_orb):
			_orb = Sprite2D.new()
			_orb.texture = VFXManager.soft_tex
			_orb.material = VFXManager.add_material
			_orb.z_index = 25
			GameManager.battle.projectile_root.add_child(_orb)
			VFXManager.slow_motion(0.6, 0.5)
		var k := clampf(state_t / float(_cast_cfg.windup), 0.0, 1.0)
		_orb.global_position = global_position + Vector2(facing * 30, -300)
		_orb.scale = Vector2.ONE * (0.5 + 3.5 * k) * (1.0 + sin(_t * 30.0) * 0.06)
		_orb.modulate = Color(4.0, 2.8, 0.9)
		VFXManager.burst(_orb.global_position, "gold", 0.2)


func _lightning_strike(x: float, dmg: float) -> void:
	if not GameManager.battle:
		return
	var g := GameManager.GROUND_Y
	VFXManager.lightning(Vector2(x + randf_range(-80, 80), -40), Vector2(x, g), Color(2.5, 3.5, 5.0), 0.3, 14)
	VFXManager.lightning(Vector2(x, g - 4), Vector2(x + 180, g - 6), Color(2, 3, 5), 0.2, 5)
	VFXManager.lightning(Vector2(x, g - 4), Vector2(x - 180, g - 6), Color(2, 3, 5), 0.2, 5)
	VFXManager.burst(Vector2(x, g), "electric", 1.2)
	VFXManager.glow(Vector2(x, g - 60), Color(2, 3, 5), 260, 0.25)
	VFXManager.flash(Color(0.8, 0.9, 1.0), 0.25, 0.1)
	VFXManager.shake(0.25)
	AudioManager.play_sfx("lightning_strike", -2.0, 0.15)
	Hitbox.spawn(GameManager.battle.projectile_root, self, "hero", Rect2(x - 55, 0, 110, g),
		_skill_hit(dmg, {"element": "electric", "knockback": Vector2(80, 0), "poise": 18}), 4)


func _update_ultimate() -> void:
	var t := state_t
	var s: Dictionary = _cast_cfg
	_play("charge" if t < 0.9 else "ultimate" if t < 1.3 else "energy")
	aura.modulate.a = clampf(t / 1.0, 0.0, 0.7)
	aura.scale = Vector2(6, 8) * (1.0 + minf(t, 1.3) * 0.35)
	if t > 0.3 and not _ult.has("lines"):
		_ult.lines = true
		VFXManager.speed_lines(true, 0.9, global_position + Vector2(0, -160))
		VFXManager.ring(global_position + Vector2(0, -150), Color(4, 3, 1), 380, 0.7, 16)
	if t > 0.55 and not _ult.has("banner"):
		_ult.banner = true
		AudioManager.play_sfx("ultimate")
		if GameManager.battle:
			GameManager.battle.hud.show_skill_banner(str(s.name_vi), str(s.name), true)
	if t > 0.9 and not _ult.has("burst"):
		_ult.burst = true
		VFXManager.burst(global_position + Vector2(0, -150), "gold", 2.5)
		VFXManager.burst(global_position, "debris", 1.5, Vector2.UP)
		VFXManager.shake(0.4)
	if t >= float(s.windup) and not _ult.has("fire"):
		_ult.fire = true
		charge_particles.emitting = false
		VFXManager.release(0.3)
		VFXManager.flash(Color(1, 0.9, 0.5), 0.45, 0.3)
		VFXManager.aberration(0.022)
		VFXManager.shockwave(hand_pos(), 1.6)
		VFXManager.shake(1.0)
		if GameManager.battle:
			GameManager.battle.freeze_enemies(false)
		var hp_ := hand_pos()
		var length := (GameManager.ARENA_RIGHT + 200.0 - hp_.x) if facing > 0 else (hp_.x + 200.0)
		VFXManager.energy_beam(hp_, Vector2(facing, 0), length, 320, 1.15, Color(1.0, 0.8, 0.25))
		VFXManager.energy_beam(hp_, Vector2(facing, 0), length, 140, 1.15, Color(1.0, 1.0, 0.8))
		var rx := hp_.x if facing > 0 else hp_.x - length
		Hitbox.spawn(GameManager.battle.projectile_root, self, "hero", Rect2(rx, hp_.y - 150, length, 300),
			_skill_hit(float(s.damage), {"knockback": Vector2(90, 0), "hitstop": 0, "poise": 15}), 66, int(s.tick))
		VFXManager.heat(Rect2(rx, hp_.y - 220, length, 440), 1.6)
		AudioManager.play_sfx("beam", 2.0)
		AudioManager.play_sfx("explosion_big")
		velocity.x = -facing * 300.0
	if t > 2.45 and not _ult.has("boom"):
		_ult.boom = true
		var b := boss()
		if b:
			for i in 5:
				var p := b.global_position + Vector2(randf_range(-160, 160), randf_range(-420, -60))
				get_tree().create_timer(i * 0.09).timeout.connect(VFXManager.explosion.bind(p, 1.2, Color(4, 2.4, 0.6), i == 0))
			if b.has_method("knock_back"):
				b.knock_back(facing * 600.0)
		VFXManager.speed_lines(false)
		VFXManager.heat(Rect2(), 0.0)
	if t >= float(s.total):
		VFXManager.dim(0.0, 0.4)
		VFXManager.speed_lines(false)
		if GameManager.battle:
			GameManager.battle.freeze_enemies(false)
		_end_cast()


# --- damage -------------------------------------------------------------------------

func on_hit_landed(dealt: float, hit: Dictionary, target: Node) -> void:
	stats.damage_dealt += dealt
	add_ultimate(dealt * 0.045)
	if hit.get("melee", false):
		add_energy(3.0)
	VFXManager.hitstop(int(hit.get("hitstop", 2)))
	var p: Vector2 = global_position + Vector2(facing * 130, -190)
	if target is Node2D and not hit.get("melee", false):
		p = (target as Node2D).global_position + Vector2(randf_range(-40, 40), randf_range(-260, -120))
	var heavy: bool = hit.get("heavy", false) or float(hit.damage) >= 80.0
	VFXManager.burst(p, "hit_heavy" if heavy else "hit", 1.0, Vector2(facing, -0.2))
	VFXManager.glow(p, Color(3, 2.6, 1.4), 120 if heavy else 70, 0.12)
	if hit.get("crit", false):
		VFXManager.text_pop(p + Vector2(0, -60), "CRIT!", Color(1, 0.35, 0.25), 40)
		AudioManager.play_sfx("crit", -2.0)
	else:
		AudioManager.play_sfx("hit_heavy" if heavy else "hit_light", -2.0, 0.1)
	if heavy:
		VFXManager.shake(0.2)
		VFXManager.zoom_punch(0.025, 0.18)
	hit_landed.emit(dealt, bool(hit.get("crit", false)))


func take_hit(hit: Dictionary, source: Node) -> float:
	if state in [S.DEFEAT, S.VICTORY, S.KNOCKDOWN, S.GETUP, S.INTRO] or _invuln > 0.0:
		return 0.0
	var dmg := float(hit.get("damage", 50)) * float(GameManager.diff().boss_dmg) / float(cfg.defense)
	var src_x: float = (source as Node2D).global_position.x if source is Node2D else global_position.x + facing
	var from_front := signf(src_x - global_position.x) == float(facing)
	var away := -1.0 if src_x > global_position.x else 1.0
	if state == S.CROUCH and from_front and not hit.get("unblockable", false):
		dmg *= 0.15
		_block_flash = 0.25
		velocity.x = away * 260.0
		VFXManager.burst(global_position + Vector2(facing * 60, -150), "block", 1.0, Vector2(-away, -0.3))
		AudioManager.play_sfx("block")
		add_energy(2.0)
		_apply_damage(dmg)
		return dmg
	if shield_hp > 0.0:
		var absorbed := minf(shield_hp, dmg)
		shield_hp -= absorbed
		dmg -= absorbed
		VFXManager.ring(global_position + Vector2(0, -140), Color(1, 2, 4), 200, 0.3, 8)
		AudioManager.play_sfx("shield", -4.0)
		if shield_hp <= 0.0:
			buffs.erase("shield")
		if dmg <= 0.0:
			return 0.01
	_apply_damage(dmg)
	add_ultimate(dmg * 0.1)
	took_damage.emit(dmg)
	if float(hit.get("slow", 0.0)) > 0.0:
		apply_slow(0.5, float(hit.slow))
	charge_particles.emitting = false
	if is_instance_valid(_orb):
		_orb.queue_free()
	if state == S.CAST and _cast_id == "thunder_storm":
		VFXManager.dim(0.0, 0.3)
	_combo_step = 0
	Fx_flash()
	VFXManager.burst(global_position + Vector2(0, -150), "hit_heavy", 0.8)
	VFXManager.shake(0.3)
	VFXManager.hitstop(4)
	AudioManager.play_sfx("hit_heavy")
	var kb: Vector2 = hit.get("knockback", Vector2(300, 0))
	if hp <= 0.0 or hit.get("knockdown", false):
		velocity = Vector2(away * maxf(absf(kb.x), 420.0), -700.0)
		_set_state(S.KNOCKDOWN)
	else:
		_stun = float(hit.get("hitstun", 0.3))
		velocity.x = away * absf(kb.x)
		_invuln = 0.35
		_set_state(S.HIT)
	return dmg


func _apply_damage(dmg: float) -> void:
	hp -= dmg
	stats.damage_taken += dmg
	if practice:
		hp = maxf(hp, 1.0)
	hp = maxf(hp, 0.0)


func Fx_flash() -> void:
	fx_mat.set_shader_parameter("flash_color", Color(1, 0.3, 0.3))
	var tw := create_tween()
	tw.tween_method(func(v: float): fx_mat.set_shader_parameter("flash", v), 0.9, 0.0, 0.2)


func apply_slow(k: float, t: float) -> void:
	_slow_k = k
	_slow_t = maxf(_slow_t, t)


func start_fight() -> void:
	_set_state(S.IDLE)


func victory() -> void:
	_set_state(S.VICTORY)
	velocity.x = 0.0


func freeze_for_end() -> void:
	if state not in [S.KNOCKDOWN, S.DEFEAT]:
		_set_state(S.INTRO)


# --- visuals ----------------------------------------------------------------------------

func _update_visuals(delta: float, ix: float) -> void:
	sprite.flip_h = facing < 0
	weapon_sprite.flip_h = facing < 0
	weapon_sprite.position = Vector2(facing * 70, -165)
	var grounded := is_on_floor()
	match state:
		S.IDLE, S.INTRO:
			_play("idle")
		S.MOVE:
			_play("skate_back" if velocity.x * facing < -40.0 else "skate")
			sprite.speed_scale = clampf(absf(velocity.x) / _speed, 0.4, 1.6)
		S.AIR:
			_play("jump" if velocity.y < 0.0 else "fall")
		S.CROUCH:
			_play("block" if _block_flash > 0.0 else "crouch")
		S.HIT:
			_play("hit")
		S.KNOCKDOWN:
			_play("hit" if not grounded or state_t < 0.25 else "knockdown")
		S.GETUP:
			_play("crouch")
		S.VICTORY:
			_play("victory")
		S.DEFEAT:
			_play("defeat")
	# squash recovery, lean, breathing
	var base := GameManager.PX
	sprite.scale = sprite.scale.lerp(Vector2(base, base), 12.0 * delta)
	if state == S.IDLE:
		sprite.scale.y = base * (1.0 + sin(_t * 3.0) * 0.012)
	sprite.rotation = lerpf(sprite.rotation, (velocity.x / _speed) * 0.07 if state == S.MOVE else 0.0, 10.0 * delta)
	# skate effects
	var speed_x := absf(velocity.x)
	wheel_glow.modulate.a = 0.25 + clampf(speed_x / _speed, 0.0, 1.0) * 0.6 + (0.5 if buffs.has("awakening") else 0.0)
	if grounded and speed_x > 250.0:
		_skate_t -= delta
		if _skate_t <= 0.0:
			_skate_t = 0.45
			AudioManager.play_sfx("skate", -14.0, 0.1)
		if Engine.get_physics_frames() % 6 == 0:
			VFXManager.burst(global_position + Vector2(-signf(velocity.x) * 30.0, -4), "dust", 0.25)
	var fast := speed_x > 420.0 or (state == S.MOVE and (buffs.has("awakening") or buffs.has("speed")))
	_fx_t -= delta
	if fast and _fx_t <= 0.0 and speed_x > 150.0:
		_fx_t = 0.05
		VFXManager.afterimage(sprite, Color(2.0, 1.5, 0.4, 0.5) if buffs.has("awakening") else Color(0.6, 1.2, 2.5, 0.4), 0.25)
	# aura & glow
	var awak := buffs.has("awakening")
	if state == S.CHARGE:
		aura.modulate.a = clampf(_charge_t / 1.4, 0.15, 1.0) * (0.8 + sin(_t * 20.0) * 0.2)
		aura.scale = Vector2(6, 8) * (0.8 + _charge_t * 0.4)
	elif state == S.CAST and _cast_id in ["solar_bomb", "golden_awakening"] and not _released:
		aura.modulate.a = 0.6
		aura.scale = Vector2(7, 9) * (1.0 + sin(_t * 25.0) * 0.06)
	elif state == S.CAST and _cast_id == "ultimate":
		pass
	elif awak:
		aura.modulate.a = 0.45 + sin(_t * 8.0) * 0.15
		aura.scale = Vector2(6, 8)
	else:
		aura.modulate.a = move_toward(aura.modulate.a, 0.0, 3.0 * delta)
	fx_mat.set_shader_parameter("tint", Color(1.35, 1.25, 0.85) if awak else Color(1, 1, 1))
	fx_mat.set_shader_parameter("outline_glow", (0.7 + sin(_t * 10.0) * 0.3) if awak else 0.0)
	shield_fx.visible = shield_hp > 0.0
	if shield_fx.visible:
		shield_fx.modulate.a = 0.35 + sin(_t * 6.0) * 0.1
	weapon_sprite.visible = weapon_id != "" and state in [S.IDLE, S.MOVE, S.SHOOT, S.AIR, S.CROUCH]
	if _invuln > 0.0 and state in [S.IDLE, S.MOVE, S.AIR, S.CROUCH]:
		sprite.modulate.a = 0.55 if int(_t * 20.0) % 2 == 0 else 1.0
	else:
		sprite.modulate.a = 1.0
	queue_redraw()


func _draw() -> void:
	var gy := GameManager.GROUND_Y - global_position.y
	draw_set_transform(Vector2(0, gy), 0.0, Vector2(1.0, 0.2))
	var k := clampf(1.0 - absf(gy) / 600.0, 0.3, 1.0)
	draw_circle(Vector2.ZERO, 80.0 * k, Color(0, 0, 0, 0.35 * k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if state == S.CHARGE:
		var w := 140.0
		var f := clampf(_charge_t / 1.4, 0.0, 1.0)
		var col := Color(1, 0.85, 0.3) if _charge_t < 1.4 else Color(1, 0.4, 0.2).lerp(Color(1, 1, 0.6), 0.5 + 0.5 * sin(_t * 20.0))
		draw_rect(Rect2(-w / 2.0, -330, w, 12), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2.0 + 2, -328, (w - 4) * f, 8), col)
		draw_line(Vector2(-w / 2.0 + w * 0.3 / 1.4, -332), Vector2(-w / 2.0 + w * 0.3 / 1.4, -316), Color.WHITE, 2.0)
