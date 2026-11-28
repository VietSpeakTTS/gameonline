extends BossBase
## BOSS 02 · IRON CRAB — claw smash, ground slam shockwave (exposes weak core),
## armor mode (damage ×0.25), charge rush.

var armor_t := 0.0


func _setup() -> void:
	boss_id = "iron_crab"


func attacks() -> Array:
	var list := [
		{"id": "claw_smash", "weight": 3.0, "min": 0, "max": 400, "cd": 1.8, "prep": 0.7, "rec": 0.7, "pose": "attack", "prep_pose": "special"},
		{"id": "ground_slam", "weight": 2.5, "min": 0, "max": 2000, "cd": 4.5, "prep": 0.9, "rec": 1.7, "pose": "special", "weak": 1.8},
		{"id": "charge", "weight": 2.0, "min": 320, "max": 2000, "cd": 5.0, "prep": 0.6, "rec": 0.9, "pose": "attack", "prep_pose": "idle"},
	]
	if armor_t <= 0.0:
		list.append({"id": "armor_up", "weight": 1.5, "min": 0, "max": 2000, "cd": 14.0, "prep": 0.4, "rec": 0.2, "pose": "special"})
	return list


func _physics_process(delta: float) -> void:
	armor_t = maxf(0.0, armor_t - delta)
	super(delta)


func damage_taken_mult() -> float:
	if armor_t > 0.0:
		return 0.25
	return 1.0


func _tint(t: Color) -> Color:
	if armor_t > 0.0:
		return Color(0.8, 0.95, 1.35)
	return t


func _attack(id: String, t: float, _delta: float) -> bool:
	match id:
		"claw_smash":
			if t >= 0.1 and not v.has("hit"):
				v.hit = true
				melee(Rect2(40, -360, 330, 360), 120.0, {"knockdown": true, "knockback": Vector2(600, -400)})
				VFXManager.burst(global_position + Vector2(facing * 250, 0), "debris", 0.8)
				VFXManager.shake(0.35)
				AudioManager.play_sfx("slam")
			return t > 0.35
		"ground_slam":
			if not v.has("go"):
				v.go = true
				var p := global_position + Vector2(facing * 200, 0)
				VFXManager.cracks(p, 1.4)
				VFXManager.burst(p, "debris", 1.4)
				VFXManager.burst(p, "dust", 1.4)
				VFXManager.shockwave(p, 1.0)
				VFXManager.shake(0.6)
				AudioManager.play_sfx("shockwave")
				ground_wave(facing, 820.0, 90.0)
			if enraged and t >= 0.35 and not v.has("w2"):
				v.w2 = true
				ground_wave(facing, 1000.0, 70.0)
			if t >= 0.5 and not v.has("weak"):
				v.weak = true
				alert.emit("ĐIỂM YẾU LỘ RA!", Color(1, 0.8, 0.2))
			return t > 0.55
		"armor_up":
			if not v.has("go"):
				v.go = true
				armor_t = 6.0
				AudioManager.play_sfx("shield")
				VFXManager.ring(global_position + Vector2(0, -180), Color(1.2, 1.8, 3.0), 360, 0.5, 14)
				alert.emit("GIÁP THÉP KÍCH HOẠT!", Color(0.6, 0.85, 1))
			return t > 0.3
		"charge":
			if not v.has("go"):
				v.go = true
				AudioManager.play_sfx("dash")
				Hitbox.spawn(self, self, "boss", Rect2(-200, -300, 400, 300), hitdata(80, {"knockback": Vector2(700, -350), "knockdown": true}), 72)
			velocity.x = facing * 900.0 * float(diff.move)
			if Engine.get_physics_frames() % 4 == 0:
				VFXManager.burst(global_position, "dust", 0.5)
			var at_wall := global_position.x <= GameManager.ARENA_LEFT + 160.0 or global_position.x >= GameManager.ARENA_RIGHT - 160.0
			if t > 1.2 or (at_wall and t > 0.2):
				for c in get_children():
					if c is Hitbox:
						c.queue_free()
				velocity.x = 0.0
				if at_wall:
					VFXManager.shake(0.4)
					AudioManager.play_sfx("slam")
				return true
			return false
	return true


func _draw_extra() -> void:
	if state == S.RECOVERY and str(cur.get("id", "")) == "ground_slam":
		var p := Vector2(0, -150)
		var k := 0.6 + 0.4 * sin(_t * 14.0)
		draw_circle(p, 60.0 * k, Color(3.0, 1.3, 0.3, 0.5))
		draw_arc(p, 75.0, 0.0, TAU, 32, Color(3.5, 2.0, 0.4), 5.0)
