extends Node
## Global game data & run state: loads JSON configs, current mode/stage, difficulty.

const GROUND_Y := 940.0
const ARENA_LEFT := 90.0
const ARENA_RIGHT := 1830.0
const PX := 3.0
const STAGE_IDS: Array[String] = ["hanoi", "haiphong", "danang", "hoian", "saigon", "halong"]

enum Mode { STORY, BOSS_RUSH, PRACTICE }

var hero_cfg: Dictionary = {}
var skills: Dictionary = {}
var weapons: Dictionary = {}
var items: Dictionary = {}
var bosses: Dictionary = {}
var stages: Dictionary = {}
var difficulty_cfg: Dictionary = {}

var mode: int = Mode.STORY
var stage_index := 0
var run_score := 0
var run_hp_ratio := 1.0
var battle: Node = null
var last_result: Dictionary = {}
## Automated tests set this to skip intros/cinematic waits.
var test_mode := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hero_cfg = load_json("res://resources/characters/hero.json")
	skills = load_json("res://resources/skills/skills.json")
	var w := load_json("res://resources/weapons/weapons.json")
	weapons = w.get("weapons", {})
	items = w.get("items", {})
	bosses = load_json("res://resources/bosses/bosses.json")
	stages = load_json("res://resources/stages/stages.json")
	difficulty_cfg = load_json("res://resources/bosses/difficulty.json")
	get_tree().root.theme = UIKit.build_theme()


func load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing config: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Bad JSON: %s" % path)
		return {}
	return parsed


func diff() -> Dictionary:
	return difficulty_cfg.get(SaveManager.data.get("difficulty", "normal"), difficulty_cfg.get("normal", {}))


func stage_id(i: int) -> String:
	return STAGE_IDS[clampi(i, 0, STAGE_IDS.size() - 1)]


func stage_cfg(i: int) -> Dictionary:
	return stages.get(stage_id(i), {})


func boss_cfg(i: int) -> Dictionary:
	return bosses.get(str(stage_cfg(i).get("boss", "spider_king")), {})


# --- run control --------------------------------------------------------------

func start_story(i: int) -> void:
	mode = Mode.STORY
	stage_index = i
	run_score = 0
	run_hp_ratio = 1.0
	SceneManager.goto("battle")


func start_practice(i: int) -> void:
	mode = Mode.PRACTICE
	stage_index = i
	run_score = 0
	run_hp_ratio = 1.0
	SceneManager.goto("battle")


func start_boss_rush() -> void:
	mode = Mode.BOSS_RUSH
	stage_index = 0
	run_score = 0
	run_hp_ratio = 1.0
	SceneManager.goto("battle")


func mode_name() -> String:
	match mode:
		Mode.BOSS_RUSH:
			return "BOSS RUSH"
		Mode.PRACTICE:
			return "LUYỆN TẬP"
	return "CỐT TRUYỆN"


## Called by battle when the boss is defeated. Saves progress, returns result dict.
func on_stage_won(result: Dictionary) -> Dictionary:
	last_result = result
	var sid := stage_id(stage_index)
	if mode == Mode.STORY:
		SaveManager.complete_stage(stage_index, int(result.score))
		SaveManager.set_high_score(sid, int(result.score))
	elif mode == Mode.BOSS_RUSH:
		run_score += int(result.score)
	SaveManager.set_best_combo(int(result.max_combo))
	SaveManager.save()
	return result


func next_story_stage() -> void:
	if stage_index >= STAGE_IDS.size() - 1:
		SceneManager.goto("ending")
	else:
		start_story(stage_index + 1)


func next_boss_rush() -> bool:
	## Returns false when the rush is finished.
	if stage_index >= STAGE_IDS.size() - 1:
		SaveManager.set_boss_rush_best(run_score)
		SaveManager.save()
		return false
	stage_index += 1
	SceneManager.goto("battle")
	return true
