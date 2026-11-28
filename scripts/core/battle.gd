extends Node2D
## Battle orchestrator: builds arena, hero, boss, camera, HUD; runs intro,
## timer, combo/score, item drops, pause, victory/defeat and progression.

const STAGE_SCRIPT := preload("res://scripts/core/stage.gd")
const HUD_SCRIPT := preload("res://scripts/ui/hud.gd")
const PICKUP_SCRIPT := preload("res://scripts/weapons/pickup.gd")
const MINION_SCRIPT := preload("res://scripts/bosses/minion.gd")
const PAUSE_SCRIPT := preload("res://scripts/ui/pause_menu.gd")
const RESULTS_SCRIPT := preload("res://scripts/ui/results_panel.gd")
const ROUND_TIME := 180.0

var hero: Hero
var boss: BossBase
var stage: Node2D
var actors: Node2D
var projectile_root: Node2D
var fx_root: Node2D
var camera: Camera2D
var hud: CanvasLayer
var dimmer: ColorRect
var enemies_frozen := false
var fighting := false
var finished := false
var score := 0
var combo := 0
var max_combo := 0
var stage_i := 0
var time_left := ROUND_TIME
var elapsed := 0.0
var _combo_t := 0.0
var _item_t := 9.0
var _paused_menu: Node = null


func _ready() -> void:
	GameManager.battle = self
	Projectile.clear_pool()
	stage_i = GameManager.stage_index
	var sid := GameManager.stage_id(stage_i)
	var scfg := GameManager.stage_cfg(stage_i)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CANVAS
	e.glow_enabled = VFXManager.quality() >= 1
	e.glow_intensity = 0.42 if VFXManager.quality() >= 2 else 0.3
	e.glow_strength = 1.0
	e.glow_bloom = 0.05
	e.glow_hdr_threshold = 1.25
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.environment = e
	add_child(env)
	stage = Node2D.new()
	stage.set_script(STAGE_SCRIPT)
	add_child(stage)
	stage.setup(sid)
	dimmer = ColorRect.new()
	dimmer.color = Color(0.02, 0.0, 0.06, 1.0)
	dimmer.position = Vector2(-300, -200)
	dimmer.size = Vector2(2520, 1480)
	dimmer.modulate.a = 0.0
	dimmer.z_index = -5
	dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dimmer)
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	var fcs := CollisionShape2D.new()
	var fshape := RectangleShape2D.new()
	fshape.size = Vector2(4000, 200)
	fcs.shape = fshape
	fcs.position = Vector2(960, GameManager.GROUND_Y + 100)
	floor_body.add_child(fcs)
	add_child(floor_body)
	actors = Node2D.new()
	add_child(actors)
	projectile_root = Node2D.new()
	projectile_root.z_index = 20
	add_child(projectile_root)
	fx_root = Node2D.new()
	fx_root.z_index = 30
	add_child(fx_root)
	camera = Camera2D.new()
	camera.position = Vector2(960, 540)
	add_child(camera)
	camera.make_current()
	VFXManager.register(camera, fx_root, dimmer)

	hero = Hero.new()
	hero.position = Vector2(480, GameManager.GROUND_Y)
	hero.practice = GameManager.mode == GameManager.Mode.PRACTICE
	actors.add_child(hero)
	if GameManager.mode == GameManager.Mode.BOSS_RUSH and stage_i > 0:
		hero.hp = hero.max_hp * clampf(GameManager.run_hp_ratio + 0.35, 0.4, 1.0)
	var bid := str(scfg.get("boss", "spider_king"))
	boss = load("res://scenes/bosses/%s.tscn" % bid).instantiate()
	boss.position = Vector2(2150, GameManager.GROUND_Y)
	actors.add_child(boss)

	hud = CanvasLayer.new()
	hud.set_script(HUD_SCRIPT)
	add_child(hud)
	hud.bind(hero, boss)
	var round_txt := GameManager.mode_name()
	if GameManager.mode == GameManager.Mode.BOSS_RUSH:
		round_txt = "BOSS RUSH · TRẬN %d / 6" % (stage_i + 1)
		score = GameManager.run_score
	hud.set_stage("MÀN %d · %s" % [stage_i + 1, str(scfg.name_vi)], round_txt + "  ·  " + str(GameManager.diff().name))
	hud.set_score(score)
	hud.set_weapon("", 0)
	time_left = -1.0 if hero.practice else ROUND_TIME
	hud.set_timer(time_left)

	hero.hit_landed.connect(_on_hero_hit)
	hero.took_damage.connect(_on_hero_damaged)
	hero.skill_used.connect(_on_skill)
	hero.weapon_changed.connect(hud.set_weapon)
	hero.message.connect(hud.show_alert)
	hero.died.connect(_on_defeat)
	boss.defeated.connect(_on_boss_defeated)
	boss.alert.connect(hud.show_alert)
	AudioManager.play_music(str(scfg.get("music", "music_menu")))
	_intro()


func get_layer(_n: String) -> Node:
	return fx_root


func _wait(sec: float) -> void:
	await get_tree().create_timer(0.05 if GameManager.test_mode else sec, false).timeout


func _intro() -> void:
	var scfg := GameManager.stage_cfg(stage_i)
	hud.show_center("MÀN %d" % (stage_i + 1), "%s\n%s" % [str(scfg.name_vi), str(scfg.name_en)], 1.3)
	await _wait(1.7)
	if not is_inside_tree():
		return
	boss.roar()
	hud.show_center(str(boss.cfg.name_vi), "BOSS %02d · %s\n%s" % [stage_i + 1, str(boss.cfg.name), str(boss.cfg.get("intro_vi", ""))], 1.5, Color(1, 0.4, 0.3))
	await _wait(2.0)
	if not is_inside_tree():
		return
	boss.global_position.x = maxf(boss.global_position.x, 1400.0) if GameManager.test_mode else boss.global_position.x
	hud.show_center("CHIẾN!", "", 0.5, Color(1, 0.95, 0.5))
	AudioManager.play_sfx("ui_confirm")
	hero.start_fight()
	boss.start_fight()
	fighting = true


func _physics_process(delta: float) -> void:
	if not fighting or finished:
		return
	elapsed += delta
	if time_left >= 0.0:
		time_left -= delta
		hud.set_timer(maxf(time_left, 0.0))
		if time_left <= 0.0:
			_on_timeout()
			return
	_combo_t -= delta
	if _combo_t <= 0.0 and combo > 0:
		combo = 0
		hud.set_combo(0)
	_item_t -= delta
	if _item_t <= 0.0:
		_item_t = float(GameManager.diff().item_interval) * randf_range(0.8, 1.3)
		_spawn_item()
	_separate()


func _separate() -> void:
	if not is_instance_valid(boss) or boss.state == BossBase.S.DEFEAT or boss.leaping():
		return
	if hero.global_position.y < GameManager.GROUND_Y - 220.0:
		return
	var bw := float((boss.cfg.get("body", [240, 160]) as Array)[0]) * 0.5 + 40.0
	var dx: float = hero.global_position.x - boss.global_position.x
	if absf(dx) < bw:
		var s := signf(dx) if dx != 0.0 else -float(boss.facing)
		var nx := boss.global_position.x + s * bw
		if nx < GameManager.ARENA_LEFT or nx > GameManager.ARENA_RIGHT:
			boss.global_position.x -= s * (bw - absf(dx))
		else:
			hero.global_position.x = nx


func _spawn_item() -> void:
	var count := 0
	for c in actors.get_children():
		if c.get_script() == PICKUP_SCRIPT:
			count += 1
	if count >= 2:
		return
	var p := Area2D.new()
	p.set_script(PICKUP_SCRIPT)
	var x := randf_range(GameManager.ARENA_LEFT + 100, GameManager.ARENA_RIGHT - 100)
	if hero.weapon_id == "" and randf() < 0.4:
		p.setup("weapon", _weighted(GameManager.weapons), x)
	else:
		p.setup("item", _weighted(GameManager.items), x)
	actors.add_child(p)


func _weighted(table: Dictionary) -> String:
	var total := 0.0
	for k in table:
		total += float(table[k].get("weight", 1))
	var r := randf() * total
	for k in table:
		r -= float(table[k].get("weight", 1))
		if r <= 0.0:
			return k
	return table.keys()[0]


func spawn_minion(kind: String, x: float) -> void:
	var m := Node2D.new()
	m.set_script(MINION_SCRIPT)
	m.setup(kind)
	m.position = Vector2(clampf(x, GameManager.ARENA_LEFT, GameManager.ARENA_RIGHT), GameManager.GROUND_Y)
	m.add_to_group("minions")
	actors.add_child(m)


func minion_count() -> int:
	return get_tree().get_nodes_in_group("minions").size()


func freeze_enemies(on: bool) -> void:
	enemies_frozen = on
	if is_instance_valid(boss):
		boss.freeze(on)


func add_score(n: int, pos := Vector2(-1, -1)) -> void:
	var v := int(n * float(GameManager.diff().score))
	score += v
	hud.set_score(score)
	if pos.x >= 0.0:
		VFXManager.text_pop(pos, "+%d" % v, Color(1, 0.9, 0.4), 32)


# --- events -----------------------------------------------------------------------

func _on_hero_hit(dmg: float, _crit: bool) -> void:
	combo += 1
	max_combo = maxi(max_combo, combo)
	_combo_t = 2.0
	hud.set_combo(combo)
	score += int(dmg * (1.0 + combo * 0.05) * float(GameManager.diff().score))
	hud.set_score(score)


func _on_hero_damaged(_amount: float) -> void:
	if combo > 0:
		combo = 0
		hud.set_combo(0)


func _on_skill(id: String) -> void:
	var s: Dictionary = GameManager.skills[id]
	if s.get("banner", false) and id != "ultimate":
		hud.show_skill_banner(str(s.name_vi), str(s.name))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and fighting and not finished and _paused_menu == null:
		get_viewport().set_input_as_handled()
		open_pause()


func open_pause() -> void:
	get_tree().paused = true
	AudioManager.play_ui("ui_confirm")
	_paused_menu = CanvasLayer.new()
	_paused_menu.set_script(PAUSE_SCRIPT)
	_paused_menu.closed.connect(func():
		_paused_menu = null
		get_tree().paused = false)
	add_child(_paused_menu)


func _end_common() -> void:
	finished = true
	fighting = false
	VFXManager.speed_lines(false)
	VFXManager.dim(0.0, 0.3)
	for c in get_tree().get_nodes_in_group("minions"):
		c.queue_free()


func _on_boss_defeated() -> void:
	_end_common()
	hero.freeze_for_end()
	var final := boss.boss_id == "monster_emperor"
	VFXManager.slow_motion(0.25, 1.4 if final else 1.0)
	VFXManager.flash(Color(1, 0.95, 0.8), 0.7, 0.4)
	VFXManager.shockwave(boss.global_position + Vector2(0, -250), 1.6)
	VFXManager.zoom_punch(0.08, 0.6)
	VFXManager.shake(0.8)
	AudioManager.play_sfx("boss_defeat")
	AudioManager.stop_music(0.5)
	hud.show_center("K.O.!", "", 1.6, Color(1, 0.3, 0.2))
	await _wait(3.2 if final else 2.6)
	if not is_inside_tree():
		return
	hero.victory()
	AudioManager.play_music("music_victory", 0.1)
	AudioManager.play_sfx("victory")
	for i in 3:
		VFXManager.burst(Vector2(400 + i * 560, 200), "confetti", 1.0, Vector2(0, -1))
	var hp_ratio: float = hero.hp / hero.max_hp
	var d := float(GameManager.diff().score)
	var time_bonus := int(maxf(0.0, ROUND_TIME - elapsed) * 40.0 * d) if time_left >= 0.0 else 0
	var hp_bonus := int(hp_ratio * 6000.0 * d)
	var combo_bonus := int(max_combo * 120 * d)
	var total := score + time_bonus + hp_bonus + combo_bonus
	var rank := "S" if hp_ratio > 0.7 and elapsed < 100.0 else "A" if hp_ratio > 0.45 else "B" if hp_ratio > 0.2 else "C"
	var result := {"score": total, "base": score, "time_bonus": time_bonus, "hp_bonus": hp_bonus,
		"combo_bonus": combo_bonus, "max_combo": max_combo, "time": elapsed, "rank": rank}
	GameManager.run_hp_ratio = hp_ratio
	GameManager.on_stage_won(result)
	await _wait(1.0)
	if not is_inside_tree():
		return
	var lines := [["Điểm chiến đấu", str(score)], ["Thưởng thời gian", "+%d" % time_bonus],
		["Thưởng HP còn lại", "+%d" % hp_bonus], ["Combo cao nhất (%d)" % max_combo, "+%d" % combo_bonus],
		["Thời gian", "%d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]], ["TỔNG ĐIỂM", str(total)]]
	var buttons: Array = []
	match GameManager.mode:
		GameManager.Mode.STORY:
			if stage_i >= 5:
				buttons.append(["XEM KẾT THÚC", func(): SceneManager.goto("ending")])
			else:
				buttons.append(["MÀN TIẾP THEO", func(): GameManager.next_story_stage()])
			buttons.append(["CHƠI LẠI", func(): GameManager.start_story(stage_i)])
		GameManager.Mode.BOSS_RUSH:
			GameManager.run_score = total
			if stage_i < 5:
				buttons.append(["TRẬN TIẾP THEO", func(): GameManager.next_boss_rush()])
			else:
				GameManager.next_boss_rush()
				lines.append(["BOSS RUSH HOÀN THÀNH!", ""])
		GameManager.Mode.PRACTICE:
			buttons.append(["LUYỆN TIẾP", func(): GameManager.start_practice(stage_i)])
	buttons.append(["VỀ MENU", func(): SceneManager.goto("menu")])
	_show_results("CHIẾN THẮNG!" if stage_i < 5 or GameManager.mode != GameManager.Mode.STORY else "ĐÁNH BẠI HOÀNG ĐẾ!",
		Color(1, 0.85, 0.3), "HẠNG " + rank, lines, buttons)


func _on_defeat() -> void:
	if finished:
		return
	_end_common()
	_lose("THẤT BẠI", "Golden Hero đã gục ngã...")


func _on_timeout() -> void:
	_end_common()
	hero.freeze_for_end()
	_lose("HẾT GIỜ!", "Boss vẫn còn đứng vững...")


func _lose(title: String, sub: String) -> void:
	VFXManager.slow_motion(0.4, 0.8)
	AudioManager.stop_music(0.5)
	AudioManager.play_sfx("game_over")
	hud.show_center(title, sub, 1.8, Color(1, 0.3, 0.25))
	await _wait(2.4)
	if not is_inside_tree():
		return
	var lines := [["Điểm", str(score)], ["Combo cao nhất", str(max_combo)],
		["HP boss còn lại", "%d%%" % int(boss.hp / boss.max_hp * 100.0)]]
	var retry := func():
		if GameManager.mode == GameManager.Mode.BOSS_RUSH:
			GameManager.start_boss_rush()
		else:
			SceneManager.goto("battle")
	_show_results(title, Color(1, 0.35, 0.3), "Mẹo: giữ ↓ để đỡ đòn, nhảy qua sóng xung kích!", lines,
		[["THỬ LẠI", retry], ["VỀ MENU", func(): SceneManager.goto("menu")]])


func _show_results(title: String, color: Color, sub: String, lines: Array, buttons: Array) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var panel := Control.new()
	panel.set_script(RESULTS_SCRIPT)
	layer.add_child(panel)
	panel.show_results(title, color, sub, lines, buttons)
