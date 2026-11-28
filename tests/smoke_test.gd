extends SceneTree
## NOTE: no class_name references here – the test is compiled before autoloads exist.
## Automated smoke test. Run:
##   Godot_console --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd
## Exit code = number of failures.

var fails := 0
var passes := 0
var gm: Node
var save: Node


func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("PASS  ", msg)
	else:
		fails += 1
		print("FAIL  ", msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func wait_fighting(max_frames := 900) -> bool:
	var prev = gm.battle
	for i in max_frames:
		await physics_frame
		var b = gm.battle
		if b and is_instance_valid(b) and b != prev and b.fighting:
			return true
	return false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	gm = root.get_node("GameManager")
	save = root.get_node("SaveManager")
	var sm = root.get_node("SceneManager")
	gm.test_mode = true
	save.reset()
	await frames(2)
	Engine.max_fps = 0

	# --- resources & configs
	for p in ["res://scenes/core/boot.tscn", "res://scenes/core/battle.tscn", "res://scenes/ui/main_menu.tscn",
			"res://scenes/ui/stage_select.tscn", "res://scenes/ui/settings_screen.tscn", "res://scenes/ui/how_to_play.tscn",
			"res://scenes/ui/records.tscn", "res://scenes/ui/credits.tscn", "res://scenes/ui/ending.tscn"]:
		check(load(p) != null, "scene loads: " + p)
	check(gm.bosses.size() >= 6 and gm.stages.size() == 6 and gm.skills.size() == 8, "configs loaded (6 bosses, 6 stages, 8 skills)")
	check(gm.weapons.size() == 6 and gm.items.size() == 6, "6 weapons + 6 items configured")
	for sid in gm.STAGE_IDS:
		check(ResourceLoader.exists("res://assets/backgrounds/%s.png" % sid), "background " + sid)
		var bid: String = gm.stages[sid].boss
		for pose in ["idle", "attack", "hurt", "special"]:
			check(ResourceLoader.exists("res://assets/bosses/%s/%s.png" % [bid, pose]), "boss sprite %s/%s" % [bid, pose])
	var missing := 0
	var anims: Dictionary = load("res://scripts/player/hero.gd").ANIMS
	for anim in anims:
		for f in anims[anim][0]:
			if not ResourceLoader.exists("res://assets/characters/hero/%s.png" % f):
				missing += 1
	check(missing == 0, "all hero frames present")
	for n in ["beam", "ultimate", "boss_roar", "punch", "ui_confirm"]:
		check(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % n), "sfx " + n)
	for n in ["music_menu", "music_halong"]:
		check(ResourceLoader.exists("res://assets/music/%s.wav" % n), "music " + n)
	check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("UI") >= 0, "audio buses created")

	# --- menu
	sm.goto("menu", 0.01)
	await frames(30)
	check(current_scene != null and current_scene.name == "MainMenu", "main menu opens")

	# --- story battle 1
	gm.start_story(0)
	check(await wait_fighting(), "battle 1 starts (intro finished)")
	var b = gm.battle
	var hero: Node = b.hero
	var boss: Node = b.boss
	check(boss.boss_id == "spider_king", "boss 1 is Spider King")
	var x0: float = hero.global_position.x
	Input.action_press("move_right")
	await frames(30)
	Input.action_release("move_right")
	check(hero.global_position.x > x0 + 50.0, "hero skates right")
	# melee hits the boss
	boss.freeze(true)
	hero.global_position.x = boss.global_position.x - 260.0
	hero.facing = 1
	await frames(5)
	var hp0: float = boss.hp
	for i in 4:
		Input.action_press("attack")
		await frames(2)
		Input.action_release("attack")
		await frames(16)
	check(boss.hp < hp0, "melee combo damages boss (%.0f -> %.0f)" % [hp0, boss.hp])
	check(b.max_combo >= 2, "combo counted (%d)" % b.max_combo)
	# energy ball
	hero.energy = 100.0
	hp0 = boss.hp
	hero.global_position.x = boss.global_position.x - 700.0
	await frames(3)
	Input.action_press("special")
	await frames(3)
	Input.action_release("special")
	await frames(60)
	check(boss.hp < hp0, "energy ball hits boss")
	# every skill can be cast without crashing
	for id in ["dragon_beam", "fire_dragon", "solar_bomb", "thunder_storm", "ground_shockwave", "golden_awakening"]:
		hero.energy = 100.0
		hero.cooldowns.clear()
		hero._set_state(1)
		check(hero._cast(id), "cast " + id)
		await frames(110)
	# ultimate cinematic
	hero.ultimate = 100.0
	boss.hp = boss.max_hp
	boss._set_state(1)
	hero._set_state(1)
	hp0 = boss.hp
	check(hero._cast("ultimate"), "ultimate starts")
	await frames(220)
	check(hero.state != 8, "ultimate finished")
	check(boss.hp < hp0, "ultimate damages boss")
	check(not b.enemies_frozen, "enemies unfrozen after ultimate")
	# weapons & items
	hero.pickup_weapon("plasma_cannon")
	check(hero.weapon_id == "plasma_cannon" and hero.ammo == 10, "weapon pickup")
	hero.apply_item("shield")
	check(hero.shield_hp > 0.0, "shield item")
	# boss AI runs and attacks
	boss.freeze(false)
	hero.hp = hero.max_hp
	await frames(600)
	check(true, "boss AI ran 10s without crash (state %d)" % boss.state)
	# pause
	b.open_pause()
	check(paused, "pause menu pauses game")
	b._paused_menu._resume()
	await frames(2)
	check(not paused, "resume unpauses")
	# win
	boss.hp = 5.0
	boss._set_state(1)
	boss.take_hit({"damage": 50.0, "dir": 1}, hero)
	await frames(240)
	check(b.finished and int(save.data.unlocked) >= 2, "boss defeated -> stage 2 unlocked")
	check(gm.last_result.has("score") and int(gm.last_result.score) > 0, "result score computed")
	# next stage
	gm.next_story_stage()
	check(await wait_fighting(), "stage 2 starts")
	check(gm.battle.boss.boss_id == "iron_crab", "stage 2 boss is Iron Crab")
	# defeat
	b = gm.battle
	b.hero.hp = 1.0
	b.hero.take_hit({"damage": 99999.0, "knockdown": true}, b.boss)
	await frames(240)
	check(b.finished, "hero can lose (defeat screen)")
	# restart
	sm.goto("battle", 0.01)
	check(await wait_fighting(), "restart after defeat works")

	# --- every boss runs its AI and phases
	for i in 6:
		gm.start_story(i)
		if not await wait_fighting():
			check(false, "stage %d starts" % (i + 1))
			continue
		b = gm.battle
		b.hero.practice = true
		var seen := {}
		for k in 900:
			await physics_frame
			seen[b.boss.state] = true
		check(seen.has(3) and seen.has(4), "%s uses telegraphed attacks" % b.boss.boss_id)
		b.boss._set_state(1)
		b.boss.hp = b.boss.max_hp * 0.2
		b.boss._check_thresholds()
		await frames(200)
		check(b.boss.enraged or b.boss.phase > 1, "%s enrages / changes phase" % b.boss.boss_id)
		if b.boss.boss_id == "monster_emperor":
			check(b.boss.phase >= 2, "emperor phase transition")

	# --- modes
	gm.start_boss_rush()
	check(await wait_fighting(), "boss rush starts")
	gm.start_practice(2)
	check(await wait_fighting() and gm.battle.hero.practice, "practice mode starts")

	# --- settings & save persistence
	var stm = root.get_node("SettingsManager")
	stm.set_value("vol_music", 0.42)
	var txt := FileAccess.open("user://settings.json", FileAccess.READ).get_as_text()
	check(txt.find("0.42") >= 0, "settings saved to disk")
	save.load_data()
	check(int(save.data.unlocked) >= 2, "save/load keeps progress")

	# --- secrets
	check(_scan_for_secret("res://") == 0, "no API key in project resources")

	for scr in ["res://scenes/ui/stage_select.tscn", "res://scenes/ui/records.tscn", "res://scenes/ui/how_to_play.tscn", "res://scenes/ui/settings_screen.tscn", "res://scenes/ui/ending.tscn"]:
		sm.goto(scr, 0.01)
		await frames(20)
		check(current_scene != null and current_scene.scene_file_path == scr, "opens " + scr)

	print("\n===== SMOKE TEST: %d passed, %d failed =====" % [passes, fails])
	quit(fails)


func _scan_for_secret(path: String) -> int:
	var found := 0
	var d := DirAccess.open(path)
	if d == null:
		return 0
	for f in d.get_files():
		if f.get_extension() in ["gd", "json", "tscn", "tres", "cfg", "godot", "md", "txt", "env"]:
			var t := FileAccess.get_file_as_string(path.path_join(f))
			if t.find("sk-" + "proj") >= 0:
				print("  secret-like string in ", path.path_join(f))
				found += 1
	for sub in d.get_directories():
		if not sub.begins_with("."):
			found += _scan_for_secret(path.path_join(sub))
	return found
