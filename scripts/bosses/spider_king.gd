extends BossBase
## BOSS 01 · SPIDER KING — web shots (slow), leap slam, summons spiderlings, web zones.


func _setup() -> void:
	boss_id = "spider_king"


func attacks() -> Array:
	return [
		{"id": "bite", "weight": 3.0, "min": 0, "max": 340, "cd": 1.4, "prep": 0.45, "rec": 0.6, "pose": "attack", "prep_pose": "idle"},
		{"id": "web_shot", "weight": 3.0, "min": 220, "max": 2000, "cd": 2.6, "prep": 0.6, "rec": 0.7, "pose": "special"},
		{"id": "leap", "weight": 2.0, "min": 180, "max": 2000, "cd": 5.5, "prep": 0.7, "rec": 1.1, "pose": "special", "weak": 1.4},
		{"id": "summon", "weight": 1.2, "min": 0, "max": 2000, "cd": 12.0, "prep": 0.7, "rec": 0.6, "pose": "special"},
		{"id": "web_zone", "weight": 1.4, "min": 0, "max": 2000, "cd": 9.0, "prep": 0.55, "rec": 0.5, "pose": "attack"},
	]


func _telegraph(id: String) -> void:
	if id == "web_zone":
		telegraph_ground(hero_x(), 380, _prep)
		v["zx"] = hero_x()


func _attack(id: String, t: float, _delta: float) -> bool:
	match id:
		"bite":
			if not v.has("go"):
				v.go = true
				velocity.x = facing * 520.0
				AudioManager.play_sfx("dash", -4.0)
			if t >= 0.14 and not v.has("hit"):
				v.hit = true
				melee(Rect2(40, -280, 280, 220), 85.0)
			return t > 0.4
		"web_shot":
			var n := 4 if enraged else 3
			for i in n:
				var key := "s%d" % i
				if t >= i * 0.15 and not v.has(key):
					v[key] = true
					var from := global_position + Vector2(facing * 150, -200)
					shoot({"pos": from, "vel": aim_vel(from, 900).rotated(randf_range(-0.12, 0.12)), "life": 2.2,
						"radius": 20.0, "visual": "web", "impact": "web", "sfx": "web",
						"hit": hitdata(45, {"slow": 2.5, "knockback": Vector2(120, 0)})})
			return t > n * 0.15 + 0.1
		"leap":
			if not v.has("go"):
				v.go = true
				start_leap(hero_x(), 560, 0.95)
			return not leaping() and t > 0.2
		"summon":
			if not v.has("go"):
				v.go = true
				AudioManager.play_sfx("boss_roar", -6.0)
				for i in (3 if enraged else 2):
					spawn_minion("spider", global_position.x + randf_range(-200, 200))
			return t > 0.4
		"web_zone":
			if not v.has("go"):
				v.go = true
				var zx: float = v.get("zx", hero_x())
				Zone.spawn(root(), "web", zx, 380, 6.0)
				VFXManager.burst(Vector2(zx, GameManager.GROUND_Y - 40), "web", 1.5)
				AudioManager.play_sfx("web")
			return t > 0.3
	return true
