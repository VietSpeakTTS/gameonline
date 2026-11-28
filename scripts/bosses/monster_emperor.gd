extends BossBase
## BOSS 06 · MONSTER EMPEROR — final boss with 3 phases.
## P1: claw combo, orb volley, leap.  P2: + lightning columns, tentacles, summons.
## P3 (enraged): + EMPEROR NOVA (jumpable ground rings + orb rain with a gap), dash.


func _setup() -> void:
	boss_id = "monster_emperor"


func attacks() -> Array:
	return [
		{"id": "claws", "weight": 3.0, "min": 0, "max": 380, "cd": 1.8, "prep": 0.5, "rec": 0.7, "pose": "attack", "prep_pose": "idle"},
		{"id": "orbs", "weight": 2.0, "min": 280, "max": 2000, "cd": 3.2, "prep": 0.6, "rec": 0.6, "pose": "special"},
		{"id": "leap", "weight": 1.5, "min": 200, "max": 2000, "cd": 6.0, "prep": 0.7, "rec": 1.0, "pose": "special", "weak": 1.4},
		{"id": "lightning", "weight": 2.0, "min": 0, "max": 2000, "cd": 6.0, "prep": 0.6, "rec": 0.7, "pose": "special", "phase": 2},
		{"id": "tentacles", "weight": 2.0, "min": 0, "max": 2000, "cd": 5.0, "prep": 0.9, "rec": 0.8, "pose": "special", "phase": 2},
		{"id": "summon", "weight": 1.0, "min": 0, "max": 2000, "cd": 15.0, "prep": 0.6, "rec": 0.5, "pose": "special", "phase": 2},
		{"id": "nova", "weight": 1.6, "min": 0, "max": 2000, "cd": 11.0, "prep": 1.6, "rec": 1.5, "pose": "special", "phase": 3, "weak": 1.5, "warn": "EMPEROR NOVA – NHẢY QUA SÓNG!"},
		{"id": "dash", "weight": 1.5, "min": 300, "max": 2000, "cd": 5.0, "prep": 0.5, "rec": 0.8, "pose": "attack", "phase": 3},
	]


func on_phase(n: int) -> void:
	if n >= 3:
		enraged = true
		aura.color = Color(3.5, 1.2, 0.3, 0.8)
	VFXManager.shockwave(global_position + Vector2(0, -250), 1.5)
	VFXManager.burst(global_position + Vector2(0, -250), "fire", 2.0)
	AudioManager.play_sfx("explosion_big")


func _telegraph(id: String) -> void:
	match id:
		"tentacles":
			var xs: Array = [hero_x(), clampf(hero_x() + 240, 150, 1770), clampf(hero_x() - 240, 150, 1770)]
			v["xs"] = xs
			for x in xs:
				telegraph_ground(float(x), 170, _prep)
		"nova":
			VFXManager.dim(0.4, 0.4)
			AudioManager.play_sfx("charge")
			VFXManager.burst(global_position + Vector2(0, -280), "fire", 2.0)


func _attack(id: String, t: float, _delta: float) -> bool:
	match id:
		"claws":
			for i in 2:
				var key := "h%d" % i
				if t >= 0.08 + i * 0.25 and not v.has(key):
					v[key] = true
					velocity.x = facing * 300.0
					melee(Rect2(40, -400, 340, 360), 70.0 if i == 0 else 95.0,
						{"knockdown": i == 1, "knockback": Vector2(300 if i == 0 else 650, -350)}, 8)
					AudioManager.play_sfx("slam", -3.0)
					VFXManager.shake(0.3)
			return t > 0.65
		"orbs":
			if not v.has("go"):
				v.go = true
				var from := global_position + Vector2(facing * 140, -420)
				var n := 7 if phase >= 3 else 5
				for i in n:
					var ang := (i - (n - 1) / 2.0) * 0.2
					shoot({"pos": from, "vel": aim_vel(from, 700).rotated(ang), "life": 3.0, "radius": 22.0,
						"visual": "orb", "color": Color(4.0, 1.4, 0.4), "impact": "explosion", "impact_size": 0.4,
						"homing": 0.6, "hit": hitdata(50)})
				AudioManager.play_sfx("plasma_cannon")
			return t > 0.3
		"leap":
			if not v.has("go"):
				v.go = true
				start_leap(hero_x(), 620, 1.0)
			return not leaping() and t > 0.2
		"lightning":
			if not v.has("go"):
				v.go = true
				var n := 5 if phase >= 3 else 4
				for i in n:
					var x := clampf(hero_x() + (i - (n - 1) / 2.0) * 260.0, 150, 1770)
					lightning_column(x, 0.8 + i * 0.12, 80.0)
				AudioManager.play_sfx("thunder")
				VFXManager.dim(0.35, 0.3)
				get_tree().create_timer(1.8, false).timeout.connect(func(): VFXManager.dim(0.0, 0.5))
			return t > 0.4
		"tentacles":
			if not v.has("go"):
				v.go = true
				for x in v.get("xs", [hero_x()]):
					tentacle_at(float(x), 90.0)
				AudioManager.play_sfx("slam")
			return t > 0.5
		"summon":
			if not v.has("go"):
				v.go = true
				for k in ["spider", "crab", "squid"]:
					spawn_minion(k, global_position.x + randf_range(-300, 300))
				roar()
			return t > 0.4
		"nova":
			if not v.has("go"):
				v.go = true
				VFXManager.explosion(global_position + Vector2(0, -260), 1.6, Color(4, 1.8, 0.4))
				VFXManager.flash(Color(1, 0.6, 0.3), 0.5, 0.3)
				VFXManager.aberration(0.015)
				ground_wave(1, 900.0, 110.0, Color(4.0, 1.6, 0.4), 44.0)
				ground_wave(-1, 900.0, 110.0, Color(4.0, 1.6, 0.4), 44.0)
				# orb rain with a safe gap
				var gap := randf_range(300, 1600)
				var x := 160.0
				var i := 0
				while x < 1760.0:
					if absf(x - gap) > 170.0:
						var delay := 0.7 + (i % 3) * 0.15
						telegraph_ground(x, 120, delay)
						get_tree().create_timer(delay - 0.55, false).timeout.connect(_rain_orb.bind(x))
					x += 170.0
					i += 1
			if t > 0.6 and not v.has("w2"):
				v.w2 = true
				ground_wave(dir_to_hero(), 1100.0, 90.0, Color(4.0, 1.6, 0.4), 40.0)
			if t > 1.2 and not v.has("end"):
				v.end = true
				VFXManager.dim(0.0, 0.5)
			return t > 1.3
		"dash":
			if not v.has("go"):
				v.go = true
				v["tx"] = clampf(hero_x() + facing * 350.0, 200, 1720)
				Hitbox.spawn(self, self, "boss", Rect2(-200, -420, 400, 420), hitdata(100, {"knockdown": true, "knockback": Vector2(650, -400)}), 40)
				AudioManager.play_sfx("dash")
			velocity.x = signf(float(v.tx) - global_position.x) * 1700.0
			VFXManager.afterimage(sprite, Color(3, 1.2, 0.4, 0.45), 0.25)
			if absf(float(v.tx) - global_position.x) < 70.0 or t > 0.8:
				velocity.x = 0.0
				for c in get_children():
					if c is Hitbox:
						c.queue_free()
				return true
			return false
	return true


func _rain_orb(x: float) -> void:
	if state == S.DEFEAT or GameManager.battle == null:
		return
	shoot({"pos": Vector2(x, -60), "vel": Vector2(0, 1300), "life": 2.0, "radius": 26.0, "visual": "orb",
		"color": Color(4.0, 1.5, 0.4), "impact": "explosion", "impact_size": 0.5, "explode_on_ground": true,
		"hit": hitdata(60)})
