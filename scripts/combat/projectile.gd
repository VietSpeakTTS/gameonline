class_name Projectile
extends Area2D
## Pooled projectile with procedural visuals (orb, bolt, dragon, wave, web, ink,
## shard, bomb). Spawned through Projectile.fire(spec). Hits enemy-team hurtboxes.

static var _pool: Array[Projectile] = []
static var _active := 0
const MAX_ACTIVE := 90

var spec: Dictionary = {}
var team := "hero"
var vel := Vector2.ZERO
var life := 2.0
var radius := 16.0
var color := Color(3, 2.4, 0.6)
var visual := "orb"
var owner_entity: Node = null
var alive := false
var _hits: Dictionary = {}
var _t := 0.0
var _trail: PackedVector2Array = PackedVector2Array()
var _shape: CircleShape2D
var _base_y := 0.0


static func fire(s: Dictionary) -> Projectile:
	var root: Node = GameManager.battle.projectile_root if GameManager.battle else null
	if root == null or _active >= MAX_ACTIVE:
		return null
	var p: Projectile = null
	while _pool.size() > 0 and p == null:
		var c: Projectile = _pool.pop_back()
		if is_instance_valid(c):
			p = c
	if p == null:
		p = Projectile.new()
		p.monitorable = false
		var cs := CollisionShape2D.new()
		p._shape = CircleShape2D.new()
		cs.shape = p._shape
		p.add_child(cs)
		root.add_child(p)
	p._activate(s)
	return p


static func clear_pool() -> void:
	_pool.clear()
	_active = 0


func _activate(s: Dictionary) -> void:
	spec = s
	team = str(s.get("team", "hero"))
	owner_entity = s.get("owner")
	position = s.get("pos", Vector2.ZERO)
	_base_y = position.y
	vel = s.get("vel", Vector2(800, 0))
	life = float(s.get("life", 2.0))
	radius = float(s.get("radius", 16.0))
	color = s.get("color", Color(3, 2.4, 0.6))
	visual = str(s.get("visual", "orb"))
	_shape.radius = radius
	collision_layer = 0
	collision_mask = Hurtbox.LAYER_ENEMY if team == "hero" else Hurtbox.LAYER_HERO
	_hits.clear()
	_t = 0.0
	_trail.clear()
	alive = true
	visible = true
	set_deferred("monitoring", true)
	material = VFXManager.add_material if visual not in ["web", "ink", "wave"] else null
	z_index = 22
	_active += 1
	if s.has("sfx"):
		AudioManager.play_sfx(str(s.sfx), -3.0)


func _deactivate() -> void:
	if not alive:
		return
	alive = false
	visible = false
	set_deferred("monitoring", false)
	_active = maxi(0, _active - 1)
	_pool.append(self)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_t += delta
	life -= delta
	var homing := float(spec.get("homing", 0.0))
	if homing > 0.0:
		var target := _find_target()
		if target:
			var desired: Vector2 = (target.global_position + Vector2(0, -120) - global_position).normalized() * vel.length()
			vel = vel.lerp(desired, clampf(homing * delta, 0.0, 1.0))
	vel.y += float(spec.get("gravity", 0.0)) * delta
	position += vel * delta
	if visual == "dragon":
		position.y = _base_y + sin(_t * 9.0) * 55.0
	if spec.get("ground", false):
		position.y = GameManager.GROUND_Y - radius * 0.6
	_trail.insert(0, position)
	if _trail.size() > 14:
		_trail.resize(14)
	if visual == "dragon" and Engine.get_physics_frames() % 3 == 0:
		VFXManager.burst(position, "fire", 0.25)
	elif visual == "wave" and Engine.get_physics_frames() % 4 == 0:
		VFXManager.burst(Vector2(position.x, GameManager.GROUND_Y), "dust", 0.4)
	queue_redraw()
	_check_hits()
	var out := position.x < -200 or position.x > 2120 or position.y > GameManager.GROUND_Y + 40
	if life <= 0.0 or out:
		if out and position.y > GameManager.GROUND_Y and spec.get("explode_on_ground", false):
			_impact()
		_deactivate()


func _find_target() -> Node2D:
	var b = GameManager.battle
	if b == null:
		return null
	return b.hero if team != "hero" else b.boss


func _check_hits() -> void:
	if not monitoring:
		return
	for a in get_overlapping_areas():
		if not (a is Hurtbox):
			continue
		var hurt := a as Hurtbox
		if hurt.team == team or not hurt.enabled:
			continue
		var id := hurt.get_instance_id()
		if _hits.has(id):
			continue
		_hits[id] = true
		var hit: Dictionary = (spec.get("hit", {}) as Dictionary).duplicate()
		hit["dir"] = 1 if vel.x >= 0.0 else -1
		var dealt := hurt.receive(hit, self)
		if dealt > 0.0 and is_instance_valid(owner_entity) and owner_entity.has_method("on_hit_landed"):
			owner_entity.on_hit_landed(dealt, hit, hurt.entity)
		if not spec.get("pierce", false):
			_impact()
			_deactivate()
			return


func _impact() -> void:
	var fx := str(spec.get("impact", "spark"))
	match fx:
		"explosion":
			VFXManager.explosion(position, float(spec.get("impact_size", 1.0)), color)
			var r := float(spec.get("aoe", 0.0))
			if r > 0.0 and GameManager.battle:
				var hit: Dictionary = (spec.get("hit", {}) as Dictionary).duplicate()
				hit["damage"] = float(hit.get("damage", 50)) * 0.5
				Hitbox.spawn(GameManager.battle.projectile_root, owner_entity, team,
					Rect2(position - Vector2(r, r), Vector2(r, r) * 2.0), hit, 3)
		"ice":
			VFXManager.burst(position, "ice", 1.0)
			VFXManager.glow(position, Color(1.5, 2.5, 3.5), 120, 0.25)
		"electric":
			VFXManager.burst(position, "electric", 1.0)
			VFXManager.lightning(position + Vector2(-60, -50), position + Vector2(60, 40), Color(2, 3, 5), 0.2, 6)
		"web":
			VFXManager.burst(position, "web", 1.0)
		"ink":
			VFXManager.burst(position, "ink", 1.0)
		"violet":
			VFXManager.burst(position, "violet", 1.0)
			VFXManager.glow(position, Color(2.5, 0.8, 3.5), 160, 0.3)
		_:
			VFXManager.burst(position, "hit", 0.8)
			VFXManager.glow(position, color, 110, 0.2)


func _draw() -> void:
	if not alive:
		return
	var tex := VFXManager.soft_tex
	match visual:
		"bolt":
			var dir := vel.normalized()
			var tail := -dir * radius * 5.0
			draw_line(tail, Vector2.ZERO, Color(color, 0.5), radius * 1.4)
			draw_line(tail * 0.6, Vector2.ZERO, Color(color.r + 1.0, color.g + 1.0, color.b + 1.0), radius * 0.5)
			draw_texture_rect(tex, Rect2(-Vector2.ONE * radius * 1.6, Vector2.ONE * radius * 3.2), false, color)
		"dragon":
			for i in range(_trail.size() - 1, -1, -1):
				var p := _trail[i] - position
				var k := 1.0 - float(i) / _trail.size()
				var s := radius * (0.6 + 1.4 * k)
				draw_texture_rect(tex, Rect2(p - Vector2.ONE * s, Vector2.ONE * s * 2.0), false,
					Color(color.r * k + 0.5, color.g * k * 0.6, color.b * 0.3, k))
			var head := radius * 2.4
			draw_texture_rect(tex, Rect2(-Vector2.ONE * head, Vector2.ONE * head * 2.0), false, Color(4.0, 2.4, 0.8))
			var fwd := 1.0 if vel.x >= 0.0 else -1.0
			draw_colored_polygon(PackedVector2Array([Vector2(fwd * radius * 1.8, -6), Vector2(fwd * radius * 0.6, -radius * 1.4), Vector2(fwd * radius * 0.2, -4)]), Color(3.5, 1.6, 0.3))
			draw_circle(Vector2(fwd * radius * 0.9, -radius * 0.4), 4.0, Color(5, 5, 4))
		"wave":
			var h := radius * 2.2
			var w := radius * 1.6
			var pts := PackedVector2Array()
			for i in 13:
				var f := float(i) / 12.0
				pts.append(Vector2(-w + f * 2.0 * w, radius * 0.6 - sin(f * PI) * h * (0.85 + 0.15 * sin(_t * 30.0 + f * 6.0))))
			pts.append(Vector2(w, radius * 0.6))
			draw_colored_polygon(pts, Color(color, 0.85))
			draw_polyline(pts, Color(color.r * 1.6, color.g * 1.6, color.b * 1.6), 4.0)
		"web":
			draw_circle(Vector2.ZERO, radius, Color(0.95, 0.95, 1.0, 0.9))
			for i in 6:
				var a := TAU * i / 6.0 + _t * 3.0
				draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * radius * 1.8, Color(1, 1, 1, 0.8), 2.0)
		"ink":
			draw_circle(Vector2.ZERO, radius, Color(0.3, 0.08, 0.45))
			draw_circle(Vector2(-radius * 0.3, -radius * 0.3), radius * 0.3, Color(0.6, 0.4, 0.8))
		"bomb":
			var pulse := 1.0 + sin(_t * 18.0) * 0.08
			draw_texture_rect(tex, Rect2(-Vector2.ONE * radius * 2.2 * pulse, Vector2.ONE * radius * 4.4 * pulse), false, Color(color, 0.8))
			draw_texture_rect(tex, Rect2(-Vector2.ONE * radius * pulse, Vector2.ONE * radius * 2.0 * pulse), false, Color(5, 4.5, 3))
		"shard":
			var d := vel.normalized()
			var n := d.orthogonal()
			draw_colored_polygon(PackedVector2Array([d * radius * 1.6, n * radius * 0.5, -d * radius, -n * radius * 0.5]), color)
		_:
			for i in range(_trail.size() - 1, 0, -1):
				var p := _trail[i] - position
				var k := 1.0 - float(i) / _trail.size()
				var s := radius * k
				draw_texture_rect(tex, Rect2(p - Vector2.ONE * s, Vector2.ONE * s * 2.0), false, Color(color, k * 0.6))
			draw_texture_rect(tex, Rect2(-Vector2.ONE * radius * 2.0, Vector2.ONE * radius * 4.0), false, color)
			draw_circle(Vector2.ZERO, radius * 0.45, Color(4, 4, 3.5))
