extends BossBase
## BOSS 03 · THUNDER SHRIMP — lightning-fast dash across the arena, 4-hit rush
## combo, electric bolts, quick repositioning steps.


func _setup() -> void:
	boss_id = "thunder_shrimp"


func attacks() -> Array:
	return [
		{"id": "rush", "weight": 3.0, "min": 0, "max": 320, "cd": 2.2, "prep": 0.4, "rec": 0.8, "pose": "attack", "prep_pose": "idle"},
		{"id": "dash", "weight": 2.5, "min": 200, "max": 2000, "cd": 4.0, "prep": 0.6, "rec": 0.9, "pose": "special", "weak": 1.4},
		{"id": "bolt", "weight": 2.5, "min": 260, "max": 2000, "cd": 2.6, "prep": 0.5, "rec": 0.6, "pose": "special"},
		{"id": "step", "weight": 1.2, "min": 0, "max": 2000, "cd": 4.0, "prep": 0.15, "rec": 0.2, "pose": "idle", "prep_pose": "idle"},
	]


func _telegraph(id: String) -> void:
	if id == "dash":
		var target := clampf(hero_x() + facing * 380.0, GameManager.ARENA_LEFT + 120.0, GameManager.ARENA_RIGHT - 120.0)
		v["tx"] = target
		var x0 := minf(global_position.x, target)
		Telegraph.band(root(), Rect2(x0, GameManager.GROUND_Y - 300, absf(target - global_position.x), 300), _prep, Color(0.3, 0.7, 1.0))


func _attack(id: String, t: float, _delta: float) -> bool:
	match id:
		"rush":
			for i in 4:
				var key := "h%d" % i
				if t >= i * 0.14 and not v.has(key):
					v[key] = true
					velocity.x = facing * 260.0
					var last := i == 3
					melee(Rect2(30, -330, 250, 220), 55.0 if last else 30.0,
						{"knockback": Vector2(520 if last else 120, -200 if last else 0), "hitstun": 0.25, "element": "electric"}, 6)
					VFXManager.burst(global_position + Vector2(facing * 200, -230), "electric", 0.5)
					AudioManager.play_sfx("punch", -4.0)
			return t > 0.6
		"dash":
			if not v.has("go"):
				v.go = true
				v["tx"] = v.get("tx", hero_x() + facing * 380.0)
				AudioManager.play_sfx("dash")
				AudioManager.play_sfx("electric_gun", -4.0)
				Hitbox.spawn(self, self, "boss", Rect2(-150, -320, 300, 320), hitdata(90, {"knockdown": true, "element": "electric", "knockback": Vector2(600, -400)}), 40)
			var tx: float = v.tx
			var dir := signf(tx - global_position.x)
			velocity.x = dir * 2300.0
			VFXManager.afterimage(sprite, Color(0.8, 2.0, 3.5, 0.5), 0.25)
			if Engine.get_physics_frames() % 3 == 0:
				VFXManager.burst(global_position + Vector2(0, -150), "electric", 0.4)
			if absf(tx - global_position.x) < 60.0 or t > 0.7:
				velocity.x = 0.0
				for c in get_children():
					if c is Hitbox:
						c.queue_free()
				return true
			return false
		"bolt":
			var n := 3 if enraged else 2
			for i in n:
				var key := "b%d" % i
				if t >= i * 0.2 and not v.has(key):
					v[key] = true
					var from := global_position + Vector2(facing * 120, -260)
					shoot({"pos": from, "vel": aim_vel(from, 1100), "life": 2.0, "radius": 18.0, "visual": "bolt",
						"color": Color(1.5, 3.0, 4.5), "impact": "electric", "sfx": "electric_gun",
						"hit": hitdata(55, {"element": "electric", "hitstun": 0.5})})
			return t > n * 0.2 + 0.1
		"step":
			if not v.has("go"):
				v.go = true
				var away := -dir_to_hero()
				v["tx"] = clampf(global_position.x + away * randf_range(300, 500), GameManager.ARENA_LEFT + 150.0, GameManager.ARENA_RIGHT - 150.0)
				AudioManager.play_sfx("dash", -6.0)
			velocity.x = signf(float(v.tx) - global_position.x) * 1500.0
			VFXManager.afterimage(sprite, Color(0.8, 2.0, 3.5, 0.4), 0.2)
			return absf(float(v.tx) - global_position.x) < 50.0 or t > 0.4
	return true
