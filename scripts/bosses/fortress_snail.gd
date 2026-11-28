extends BossBase
## BOSS 04 · FORTRESS SNAIL — heavy defence: shell is nearly immune, the body is
## exposed only while firing cannons/laser and during recovery. Shell spin roll.

var in_shell := false
var hide_t := 0.0


func _setup() -> void:
	boss_id = "fortress_snail"


func attacks() -> Array:
	return [
		{"id": "cannon", "weight": 3.0, "min": 0, "max": 2000, "cd": 3.0, "prep": 0.7, "rec": 1.0, "pose": "attack", "weak": 1.5},
		{"id": "shell_spin", "weight": 2.0, "min": 0, "max": 2000, "cd": 6.5, "prep": 0.8, "rec": 1.3, "pose": "special", "weak": 1.6, "warn": "NHẢY QUA!"},
		{"id": "laser", "weight": 1.8, "min": 0, "max": 2000, "cd": 7.0, "prep": 1.0, "rec": 1.0, "pose": "attack", "weak": 1.5, "warn": "NHẢY QUA!"},
		{"id": "hide", "weight": 1.2, "min": 0, "max": 420, "cd": 8.0, "prep": 0.2, "rec": 0.4, "pose": "special"},
	]


func damage_taken_mult() -> float:
	if in_shell:
		return 0.12
	if state == S.ATTACK and str(cur.get("id", "")) in ["cannon", "laser"]:
		return 1.6
	return 0.6


func _tint(t: Color) -> Color:
	return Color(0.85, 0.9, 1.15) if in_shell else t


func _telegraph(id: String) -> void:
	if id == "cannon":
		var xs: Array = []
		var n := 4 if enraged else 3
		for i in n:
			xs.append(clampf(hero_x() + (i - (n - 1) / 2.0) * 230.0 + randf_range(-40, 40), GameManager.ARENA_LEFT + 60, GameManager.ARENA_RIGHT - 60))
		v["xs"] = xs
		for x in xs:
			telegraph_ground(x, 200, _prep + 0.9)
	elif id == "laser":
		Telegraph.band(root(), Rect2(GameManager.ARENA_LEFT - 80, GameManager.GROUND_Y - 150, GameManager.ARENA_RIGHT - GameManager.ARENA_LEFT + 160, 130), _prep, Color(0.8, 0.3, 1.0))


func _attack(id: String, t: float, _delta: float) -> bool:
	match id:
		"cannon":
			var xs: Array = v.get("xs", [hero_x()])
			for i in xs.size():
				var key := "c%d" % i
				if t >= i * 0.12 and not v.has(key):
					v[key] = true
					var from := global_position + Vector2(-facing * 40, -400)
					var flight := 0.9
					var g := 1600.0
					var dx: float = float(xs[i]) - from.x
					var dy: float = GameManager.GROUND_Y - from.y
					var vel := Vector2(dx / flight, (dy - 0.5 * g * flight * flight) / flight)
					shoot({"pos": from, "vel": vel, "gravity": g, "life": 3.0, "radius": 26.0, "visual": "orb",
						"color": Color(3.0, 1.8, 0.5), "impact": "explosion", "impact_size": 0.7, "aoe": 110.0,
						"explode_on_ground": true, "sfx": "plasma_cannon", "hit": hitdata(70, {"knockdown": true})})
					VFXManager.burst(from, "smoke", 0.6)
			return t > xs.size() * 0.12 + 0.2
		"shell_spin":
			if not v.has("go"):
				v.go = true
				in_shell = true
				v["dir"] = facing
				v["bounced"] = false
				AudioManager.play_sfx("dash")
				Hitbox.spawn(self, self, "boss", Rect2(-200, -175, 400, 175), hitdata(100, {"knockdown": true, "knockback": Vector2(650, -450)}), 600, 30)
			var dir: int = v.dir
			velocity.x = dir * 1100.0 * float(diff.move)
			sprite.rotation += dir * 0.25
			if Engine.get_physics_frames() % 3 == 0:
				VFXManager.burst(global_position, "skate_spark", 0.6)
			var wall := (dir < 0 and global_position.x <= GameManager.ARENA_LEFT + 180.0) or (dir > 0 and global_position.x >= GameManager.ARENA_RIGHT - 180.0)
			if wall:
				VFXManager.shake(0.4)
				AudioManager.play_sfx("slam")
				if v.bounced:
					in_shell = false
					velocity.x = 0.0
					sprite.rotation = 0.0
					for c in get_children():
						if c is Hitbox:
							c.queue_free()
					return true
				v.bounced = true
				v.dir = -dir
			return t > 4.0
		"laser":
			if not v.has("go"):
				v.go = true
				var from := global_position + Vector2(facing * 180, -90)
				var length := 2200.0
				VFXManager.energy_beam(from, Vector2(facing, 0), length, 110, 0.8, Color(0.9, 0.3, 1.0))
				var rx := from.x if facing > 0 else from.x - length
				Hitbox.spawn(root(), self, "boss", Rect2(rx, GameManager.GROUND_Y - 145, length, 120), hitdata(90, {"knockdown": true}), 46, 30)
				VFXManager.shake(0.4)
				AudioManager.play_sfx("beam", -2.0)
			return t > 0.85
		"hide":
			if not v.has("go"):
				v.go = true
				in_shell = true
				alert.emit("THU VÀO VỎ!", Color(0.7, 0.85, 1))
				AudioManager.play_sfx("shield")
			if t > 2.4 and not v.has("pop"):
				v.pop = true
				in_shell = false
				Hitbox.spawn(self, self, "boss", Rect2(-260, -260, 520, 260), hitdata(60, {"knockback": Vector2(600, -300)}), 6)
				VFXManager.ring(global_position, Color(2, 2.5, 1), 360, 0.4, 12)
				VFXManager.burst(global_position, "dust", 1.2)
				AudioManager.play_sfx("slam")
			return t > 2.6
	return true


func _update_visual(delta: float) -> void:
	var spin := state == S.ATTACK and str(cur.get("id", "")) == "shell_spin"
	var keep_rot := sprite.rotation
	super(delta)
	if spin:
		sprite.rotation = keep_rot
	if in_shell:
		_pose("special")
