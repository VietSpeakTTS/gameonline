extends BossBase
## BOSS 05 · KRAKEN LORD — tentacles burst from telegraphed spots, purple homing
## orb volleys, ink zones, low tentacle sweep, summons mini squids.


func _setup() -> void:
	boss_id = "kraken_lord"


func attacks() -> Array:
	return [
		{"id": "tentacles", "weight": 3.0, "min": 0, "max": 2000, "cd": 3.5, "prep": 0.9, "rec": 0.8, "pose": "special"},
		{"id": "orbs", "weight": 2.5, "min": 280, "max": 2000, "cd": 3.0, "prep": 0.6, "rec": 0.6, "pose": "attack"},
		{"id": "sweep", "weight": 2.5, "min": 0, "max": 450, "cd": 2.2, "prep": 0.55, "rec": 0.7, "pose": "attack", "warn": "NHẢY!"},
		{"id": "ink", "weight": 1.3, "min": 0, "max": 2000, "cd": 10.0, "prep": 0.5, "rec": 0.5, "pose": "special"},
		{"id": "summon", "weight": 1.0, "min": 0, "max": 2000, "cd": 14.0, "prep": 0.6, "rec": 0.5, "pose": "special"},
	]


func _telegraph(id: String) -> void:
	match id:
		"tentacles":
			var xs: Array = [hero_x()]
			var n := 4 if enraged else 3
			for i in n - 1:
				xs.append(clampf(hero_x() + (220.0 if i % 2 == 0 else -220.0) * (1 + i / 2), GameManager.ARENA_LEFT + 60, GameManager.ARENA_RIGHT - 60))
			v["xs"] = xs
			for x in xs:
				telegraph_ground(x, 170, _prep)
		"sweep":
			var x0 := global_position.x if facing > 0 else global_position.x - 520.0
			Telegraph.band(root(), Rect2(x0, GameManager.GROUND_Y - 150, 520, 150), _prep, Color(0.8, 0.2, 1.0))
		"ink":
			v["zx"] = hero_x()
			telegraph_ground(hero_x(), 440, _prep)


func _attack(id: String, t: float, _delta: float) -> bool:
	match id:
		"tentacles":
			if not v.has("go"):
				v.go = true
				for x in v.get("xs", [hero_x()]):
					tentacle_at(float(x), 85.0)
				AudioManager.play_sfx("slam")
				VFXManager.shake(0.4)
			return t > 0.5
		"orbs":
			if not v.has("go"):
				v.go = true
				var from := global_position + Vector2(facing * 120, -330)
				var base := aim_vel(from, 650)
				var n := 7 if enraged else 5
				for i in n:
					var ang := (i - (n - 1) / 2.0) * 0.18
					shoot({"pos": from, "vel": base.rotated(ang), "life": 3.0, "radius": 20.0, "visual": "orb",
						"color": Color(2.6, 0.8, 3.6), "impact": "violet", "homing": 0.9, "hit": hitdata(45)})
				AudioManager.play_sfx("plasma_cannon", -3.0)
			return t > 0.3
		"sweep":
			if t >= 0.08 and not v.has("hit"):
				v.hit = true
				melee(Rect2(0, -150, 520, 150), 90.0, {"knockdown": true, "knockback": Vector2(500, -500)}, 10)
				var t2: Node2D = TENTACLE.new()
				t2.height = 160.0
				t2.width = 90.0
				t2.rotation = facing * PI / 2.0
				t2.position = global_position + Vector2(facing * 80, -70)
				root().add_child(t2)
				AudioManager.play_sfx("dash")
			return t > 0.4
		"ink":
			if not v.has("go"):
				v.go = true
				var zx: float = v.get("zx", hero_x())
				Zone.spawn(root(), "ink", zx, 440, 6.0)
				VFXManager.burst(Vector2(zx, GameManager.GROUND_Y - 30), "ink", 2.0)
				VFXManager.dim(0.3, 0.3)
				get_tree().create_timer(2.5, false).timeout.connect(func(): VFXManager.dim(0.0, 0.8))
				AudioManager.play_sfx("ink")
			return t > 0.3
		"summon":
			if not v.has("go"):
				v.go = true
				for i in 2:
					spawn_minion("squid", global_position.x + randf_range(-250, 250))
				AudioManager.play_sfx("boss_roar", -6.0)
			return t > 0.3
	return true
