extends SceneTree
## Visual check: captures menu + battle screenshots into the folder given as user arg.
##   Godot --path . -s res://tests/screenshot.gd -- <out_dir> [stage_index]
var out := ""
func _initialize(): _run.call_deferred()
func fr(n):
	for i in n: await process_frame
func shot(name):
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("saved ", name)
func _run():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var stage := int(args[1]) if args.size() > 1 else 0
	var gm = root.get_node("GameManager"); var sm = root.get_node("SceneManager")
	root.get_window().size = Vector2i(1920, 1080)
	if stage == 0:
		sm.goto("menu", 0.01); await fr(90); await shot("menu")
		sm.goto("stage_select", 0.01); await fr(60); await shot("stage_select")
	gm.start_story(stage)
	await fr(60); await shot("intro_%d" % stage)
	for i in 600:
		await process_frame
		if gm.battle and gm.battle.fighting: break
	var b = gm.battle; var hero = b.hero
	hero.energy = 100.0
	await fr(60)
	hero.global_position.x = b.boss.global_position.x - 650
	await fr(5)
	hero._cast("dragon_beam"); await fr(30); await shot("beam_%d" % stage)
	await fr(90)
	hero.ultimate = 100.0; hero._set_state(1); hero._cast("ultimate")
	await fr(50); await shot("ult_charge_%d" % stage)
	await fr(40); await shot("ult_fire_%d" % stage)
	await fr(150)
	b.boss.freeze(false)
	for i in 400:
		await process_frame
		if b.boss.state == 3 and i > 60: break
	await shot("boss_telegraph_%d" % stage)
	quit()
