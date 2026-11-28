extends CanvasLayer
## Battle HUD. Polls hero/boss each frame for bars; events (combo, banners,
## alerts) are pushed by battle.gd. Never shakes (separate CanvasLayer).

const COMBO_TIERS := [[30, "LEGENDARY!", Color(1, 0.4, 1)], [20, "UNSTOPPABLE!", Color(1, 0.3, 0.2)],
	[10, "AMAZING!", Color(1, 0.6, 0.1)], [5, "AWESOME!", Color(0.3, 1, 0.6)], [3, "GREAT!", Color(0.4, 0.8, 1)],
	[2, "GOOD!", Color(1, 1, 1)]]
const SKILL_KEYS := {"energy_ball": "X", "dragon_beam": "giữ X", "fire_dragon": "→X", "solar_bomb": "←X",
	"thunder_storm": "↑X", "ground_shockwave": "↓X", "golden_awakening": "giữ lâu", "ultimate": "SPC+X"}
const SKILL_COLORS := {"energy_ball": Color(1, 0.85, 0.3), "dragon_beam": Color(1, 0.7, 0.2), "fire_dragon": Color(1, 0.4, 0.15),
	"solar_bomb": Color(1, 0.6, 0.1), "thunder_storm": Color(0.5, 0.8, 1), "ground_shockwave": Color(0.85, 0.6, 0.3),
	"golden_awakening": Color(1, 0.95, 0.5), "ultimate": Color(1, 0.3, 0.2)}

var hero: Node = null
var boss: Node = null
var _hp_fill: ColorRect
var _hp_lag: ColorRect
var _hp_text: Label
var _en_fill: ColorRect
var _boss_fill: ColorRect
var _boss_lag: ColorRect
var _boss_name: Label
var _boss_avatar: TextureRect
var _phase: Label
var _timer: Label
var _stage: Label
var _round: Label
var _score: Label
var _weapon_icon: TextureRect
var _weapon_name: Label
var _ammo: Label
var _ult_fill: ColorRect
var _ult_text: Label
var _combo_num: Label
var _combo_word: Label
var _combo_root: Control
var _buffs: Label
var _center: Label
var _sub: Label
var _alert: Label
var _skills: Control
var _t := 0.0
var _hero_lag := 1.0
var _boss_lag_v := 1.0
var _last_tier := 0

const HP_W := 600.0
const BOSS_W := 600.0


func _ready() -> void:
	layer = 10
	_build()


func _panel(pos: Vector2, size: Vector2) -> void:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.modulate.a = 0.8
	add_child(p)


func _build() -> void:
	# --- hero (top-left)
	_panel(Vector2(16, 14), Vector2(800, 150))
	var av := TextureRect.new()
	var avp := "res://assets/ui/hero_avatar.png"
	av.texture = load(avp) if ResourceLoader.exists(avp) else null
	av.position = Vector2(28, 26)
	av.size = Vector2(126, 126)
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(av)
	UIKit.label(self, "GOLDEN HERO", Vector2(172, 18), 32, UIKit.GOLD, 0, 0, true)
	UIKit.rect(self, Vector2(170, 66), Vector2(HP_W + 8, 36), Color(0.05, 0.02, 0.08))
	UIKit.rect(self, Vector2(174, 70), Vector2(HP_W, 28), Color(0.3, 0.05, 0.08))
	_hp_lag = UIKit.rect(self, Vector2(174, 70), Vector2(HP_W, 28), Color(1, 0.95, 0.85))
	_hp_fill = UIKit.rect(self, Vector2(174, 70), Vector2(HP_W, 28), Color(0.25, 0.9, 0.35))
	_hp_text = UIKit.label(self, "1000/1000", Vector2(174, 64), 22, Color.WHITE, HP_W, HORIZONTAL_ALIGNMENT_CENTER)
	UIKit.label(self, "NĂNG LƯỢNG", Vector2(172, 106), 18, Color(0.6, 0.9, 1))
	UIKit.rect(self, Vector2(320, 110), Vector2(458, 22), Color(0.05, 0.02, 0.08))
	_en_fill = UIKit.rect(self, Vector2(324, 114), Vector2(450, 14), Color(0.3, 0.8, 1))
	_buffs = UIKit.label(self, "", Vector2(172, 168), 22, Color(1, 0.9, 0.5))
	# --- boss (top-right)
	_panel(Vector2(1104, 14), Vector2(800, 150))
	_boss_avatar = TextureRect.new()
	_boss_avatar.position = Vector2(1766, 26)
	_boss_avatar.size = Vector2(126, 126)
	_boss_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_boss_avatar)
	_boss_name = UIKit.label(self, "BOSS", Vector2(1110, 18), 32, Color(1, 0.45, 0.35), 640, HORIZONTAL_ALIGNMENT_RIGHT, true)
	UIKit.rect(self, Vector2(1142, 66), Vector2(BOSS_W + 8, 36), Color(0.05, 0.02, 0.08))
	UIKit.rect(self, Vector2(1146, 70), Vector2(BOSS_W, 28), Color(0.3, 0.05, 0.08))
	_boss_lag = UIKit.rect(self, Vector2(1146, 70), Vector2(BOSS_W, 28), Color(1, 0.95, 0.85))
	_boss_fill = UIKit.rect(self, Vector2(1146, 70), Vector2(BOSS_W, 28), Color(0.95, 0.25, 0.2))
	_phase = UIKit.label(self, "", Vector2(1110, 108), 22, Color(1, 0.75, 0.4), 640, HORIZONTAL_ALIGNMENT_RIGHT)
	# --- center top
	var tp := Panel.new()
	tp.position = Vector2(700, 10)
	tp.size = Vector2(520, 146)
	tp.modulate.a = 0.85
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tp)
	_timer = UIKit.label(self, "180", Vector2(860, 8), 64, Color.WHITE, 200, HORIZONTAL_ALIGNMENT_CENTER, true)
	_stage = UIKit.label(self, "", Vector2(660, 92), 22, Color(0.9, 0.85, 1), 600, HORIZONTAL_ALIGNMENT_CENTER)
	_round = UIKit.label(self, "", Vector2(660, 122), 20, UIKit.GOLD, 600, HORIZONTAL_ALIGNMENT_CENTER)
	# --- bottom
	_skills = SkillBar.new()
	_skills.position = Vector2(24, 948)
	_skills.size = Vector2(700, 120)
	add_child(_skills)
	UIKit.label(self, "ULTIMATE", Vector2(760, 976), 22, Color(1, 0.6, 0.4), 400, HORIZONTAL_ALIGNMENT_CENTER, true)
	UIKit.rect(self, Vector2(756, 1010), Vector2(408, 30), Color(0.05, 0.02, 0.08))
	_ult_fill = UIKit.rect(self, Vector2(760, 1014), Vector2(400, 22), Color(1, 0.5, 0.15))
	_ult_text = UIKit.label(self, "", Vector2(660, 1040), 22, Color(1, 0.9, 0.4), 600, HORIZONTAL_ALIGNMENT_CENTER)
	_panel(Vector2(1440, 930), Vector2(464, 136))
	_weapon_icon = TextureRect.new()
	_weapon_icon.position = Vector2(1456, 944)
	_weapon_icon.size = Vector2(72, 72)
	_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_weapon_icon)
	_weapon_name = UIKit.label(self, "TAY KHÔNG", Vector2(1540, 942), 26, Color.WHITE)
	_ammo = UIKit.label(self, "∞", Vector2(1540, 976), 24, Color(0.8, 0.8, 0.9))
	_score = UIKit.label(self, "ĐIỂM 0", Vector2(1456, 1020), 30, UIKit.GOLD, 430, HORIZONTAL_ALIGNMENT_RIGHT, true)
	# --- combo (right middle)
	_combo_root = Control.new()
	_combo_root.position = Vector2(1580, 360)
	_combo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_combo_root)
	_combo_num = UIKit.label(_combo_root, "", Vector2(0, 0), 96, UIKit.GOLD, 300, HORIZONTAL_ALIGNMENT_CENTER, true)
	UIKit.label(_combo_root, "COMBO", Vector2(0, 110), 30, Color.WHITE, 300, HORIZONTAL_ALIGNMENT_CENTER, true)
	_combo_word = UIKit.label(_combo_root, "", Vector2(-150, 160), 44, Color.WHITE, 600, HORIZONTAL_ALIGNMENT_CENTER, true)
	_combo_word.pivot_offset = Vector2(300, 30)
	_combo_root.visible = false
	# --- center messages
	_center = UIKit.label(self, "", Vector2(0, 360), 110, UIKit.GOLD, 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	_center.pivot_offset = Vector2(960, 70)
	_sub = UIKit.label(self, "", Vector2(0, 500), 40, Color.WHITE, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	_alert = UIKit.label(self, "", Vector2(0, 220), 48, Color(1, 0.4, 0.3), 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	_alert.pivot_offset = Vector2(960, 30)


func bind(h: Node, b: Node) -> void:
	hero = h
	boss = b
	(_skills as SkillBar).hero = h
	if b:
		var bc: Dictionary = b.cfg
		_boss_name.text = str(bc.get("name_vi", "BOSS"))
		var p := "res://assets/bosses/%s/avatar.png" % b.boss_id
		_boss_avatar.texture = load(p) if ResourceLoader.exists(p) else null
		_boss_lag_v = 1.0


func set_stage(text: String, round_text: String) -> void:
	_stage.text = text
	_round.text = round_text


func set_timer(sec: float) -> void:
	_timer.text = "∞" if sec < 0.0 else str(int(ceil(sec)))
	_timer.modulate = Color(1, 0.35, 0.3) if sec >= 0.0 and sec <= 15.0 and int(_t * 4.0) % 2 == 0 else Color.WHITE


func set_score(s: int) -> void:
	_score.text = "ĐIỂM %07d" % s


func set_weapon(id: String, ammo: int) -> void:
	if id == "":
		_weapon_icon.texture = null
		_weapon_name.text = "TAY KHÔNG"
		_ammo.text = "Đấm / Đá: SPACE"
	else:
		var p := "res://assets/weapons/%s.png" % id
		_weapon_icon.texture = load(p) if ResourceLoader.exists(p) else null
		_weapon_name.text = str(GameManager.weapons[id].name)
		_ammo.text = "ĐẠN: %d" % ammo


func set_combo(n: int) -> void:
	if n < 2:
		_combo_root.visible = false
		_last_tier = 0
		return
	_combo_root.visible = true
	_combo_num.text = str(n)
	_combo_num.scale = Vector2(1.3, 1.3)
	create_tween().tween_property(_combo_num, "scale", Vector2.ONE, 0.12)
	for tier in COMBO_TIERS:
		if n >= int(tier[0]):
			if int(tier[0]) > _last_tier:
				_last_tier = int(tier[0])
				_combo_word.text = str(tier[1])
				_combo_word.add_theme_color_override("font_color", tier[2])
				_combo_word.scale = Vector2(2.0, 2.0)
				_combo_word.modulate.a = 1.0
				var tw := create_tween()
				tw.tween_property(_combo_word, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.9)
				tw.tween_property(_combo_word, "modulate:a", 0.0, 0.4)
				AudioManager.play_sfx("combo")
				_spark(Vector2(1730, 540), tier[2])
			break


func _spark(pos: Vector2, col: Color) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 30
	p.lifetime = 0.6
	p.spread = 180.0
	p.initial_velocity_min = 200.0
	p.initial_velocity_max = 600.0
	p.gravity = Vector2(0, 600)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 9.0
	p.color = col
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func show_center(text: String, sub := "", duration := 1.5, color := UIKit.GOLD) -> void:
	_center.text = text
	_center.add_theme_color_override("font_color", color)
	_sub.text = sub
	_center.modulate.a = 1.0
	_sub.modulate.a = 1.0
	_center.scale = Vector2(2.2, 2.2)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_center, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if duration > 0.0:
		tw.tween_interval(duration)
		tw.tween_property(_center, "modulate:a", 0.0, 0.3)
		tw.parallel().tween_property(_sub, "modulate:a", 0.0, 0.3)


func show_skill_banner(vi: String, en: String, big := false) -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var bar := UIKit.rect(root, Vector2(0, 0), Vector2(1920, 150 if big else 100), Color(0, 0, 0, 0.6))
	var l := UIKit.label(root, vi, Vector2(0, 8 if big else 6), 72 if big else 50, UIKit.GOLD, 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	UIKit.label(root, en, Vector2(0, 96 if big else 64), 28 if big else 22, Color(1, 0.7, 0.4), 1920, HORIZONTAL_ALIGNMENT_CENTER)
	root.position = Vector2(-1920, 300 if big else 250)
	var tw := root.create_tween().set_ignore_time_scale(true)
	tw.tween_property(root, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9 if big else 0.6)
	tw.tween_property(root, "position:x", 1920.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)
	l.add_theme_color_override("font_outline_color", Color(0.4, 0.1, 0.0))
	bar.color = Color(0.15, 0.05, 0.0, 0.7) if big else Color(0, 0, 0, 0.55)


func show_alert(text: String, color := Color(1, 0.4, 0.3)) -> void:
	_alert.text = text
	_alert.add_theme_color_override("font_color", color)
	_alert.modulate.a = 1.0
	_alert.scale = Vector2(1.5, 1.5)
	var tw := create_tween()
	tw.tween_property(_alert, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(1.2)
	tw.tween_property(_alert, "modulate:a", 0.0, 0.3)


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(hero):
		var r: float = clampf(hero.hp / hero.max_hp, 0.0, 1.0)
		_hp_fill.size.x = HP_W * r
		_hero_lag = move_toward(_hero_lag, r, delta * 0.4) if _hero_lag > r else r
		_hp_lag.size.x = HP_W * _hero_lag
		_hp_fill.color = Color(0.95, 0.25, 0.2) if r < 0.25 and int(_t * 5.0) % 2 == 0 else (Color(0.95, 0.75, 0.2) if r < 0.5 else Color(0.25, 0.9, 0.35))
		_hp_text.text = "%d / %d" % [int(ceil(hero.hp)), int(hero.max_hp)]
		var e: float = hero.energy / hero.energy_max
		_en_fill.size.x = 450.0 * e
		_en_fill.color = Color(0.3, 0.8, 1).lerp(Color(0.8, 1, 1), 0.5 + 0.5 * sin(_t * 6.0)) if e >= 0.99 else Color(0.3, 0.8, 1)
		var u: float = hero.ultimate / hero.ultimate_max
		_ult_fill.size.x = 400.0 * u
		if u >= 1.0:
			_ult_fill.color = Color(1, 0.4, 0.1).lerp(Color(1, 1, 0.5), 0.5 + 0.5 * sin(_t * 10.0))
			_ult_text.text = "SẴN SÀNG!  SPACE + X"
			_ult_text.modulate.a = 0.6 + 0.4 * sin(_t * 8.0)
		else:
			_ult_fill.color = Color(1, 0.5, 0.15)
			_ult_text.text = ""
		var b: Array[String] = []
		var buffs: Dictionary = hero.buffs
		if buffs.has("awakening"):
			b.append("THỨC TỈNH %ds" % int(buffs.awakening))
		if buffs.has("damage"):
			b.append("SỨC MẠNH %ds" % int(buffs.damage))
		if buffs.has("speed"):
			b.append("TĂNG TỐC %ds" % int(buffs.speed))
		if hero.shield_hp > 0.0:
			b.append("KHIÊN %d" % int(hero.shield_hp))
		_buffs.text = "   ".join(b)
	if is_instance_valid(boss):
		var br: float = clampf(boss.hp / boss.max_hp, 0.0, 1.0)
		_boss_fill.size.x = BOSS_W * br
		_boss_fill.position.x = 1146.0 + BOSS_W * (1.0 - br)
		_boss_lag_v = move_toward(_boss_lag_v, br, delta * 0.35) if _boss_lag_v > br else br
		_boss_lag.size.x = BOSS_W * _boss_lag_v
		_boss_lag.position.x = 1146.0 + BOSS_W * (1.0 - _boss_lag_v)
		var phases: Array = boss.cfg.get("phases", [])
		var txt := ""
		if phases.size() > 0:
			txt = "GIAI ĐOẠN %d / %d" % [boss.phase, phases.size() + 1]
		if boss.enraged:
			txt += ("   " if txt != "" else "") + "NỔI GIẬN!"
		_phase.text = txt
	_skills.queue_redraw()


class SkillBar extends Control:
	var hero: Node = null

	func _draw() -> void:
		if not is_instance_valid(hero):
			return
		var font := UIKit.body_font()
		var i := 0
		for id in Hero.SKILL_ORDER:
			var s: Dictionary = GameManager.skills[id]
			var c := Vector2(40 + i * 84, 40)
			var col: Color = HUD_COLORS.get(id, Color.WHITE)
			var ready: bool = hero.can_cast(id)
			var cd: float = float(hero.cooldowns.get(id, 0.0))
			var cd_max: float = maxf(0.01, float(s.cooldown))
			draw_circle(c, 36, Color(0.05, 0.03, 0.1, 0.85))
			draw_circle(c, 30, Color(col, 0.9) if ready else Color(col.r * 0.3, col.g * 0.3, col.b * 0.3))
			if cd > 0.0:
				draw_arc(c, 18, -PI / 2.0, -PI / 2.0 + TAU * (cd / cd_max), 24, Color(0, 0, 0, 0.7), 36.0)
			draw_arc(c, 36, 0, TAU, 32, Color(1, 0.85, 0.3) if ready else Color(0.4, 0.4, 0.5), 3.0)
			var key: String = HUD_KEYS.get(id, "")
			draw_string(font, c + Vector2(-42, 62), key, HORIZONTAL_ALIGNMENT_CENTER, 84, 17, Color(1, 1, 1, 0.9))
			var abbr: String = HUD_ABBR.get(id, "?")
			draw_string(font, c + Vector2(-32, 7), abbr, HORIZONTAL_ALIGNMENT_CENTER, 64, 17, Color(0.05, 0.03, 0.1))
			i += 1

	const HUD_COLORS := {"energy_ball": Color(1, 0.85, 0.3), "dragon_beam": Color(1, 0.7, 0.2), "fire_dragon": Color(1, 0.4, 0.15),
		"solar_bomb": Color(1, 0.6, 0.1), "thunder_storm": Color(0.5, 0.8, 1), "ground_shockwave": Color(0.85, 0.6, 0.3),
		"golden_awakening": Color(1, 0.95, 0.5), "ultimate": Color(1, 0.3, 0.2)}
	const HUD_ABBR := {"energy_ball": "CẦU", "dragon_beam": "RỒNG", "fire_dragon": "HỎA", "solar_bomb": "BOM",
		"thunder_storm": "SÉT", "ground_shockwave": "ĐỊA", "golden_awakening": "THỨC", "ultimate": "ULT"}
	const HUD_KEYS := {"energy_ball": "X", "dragon_beam": "giữ X", "fire_dragon": "→ X", "solar_bomb": "← X",
		"thunder_storm": "↑ X", "ground_shockwave": "↓ X", "golden_awakening": "giữ lâu", "ultimate": "SPC+X"}
