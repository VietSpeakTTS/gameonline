extends Node
## Persistent progress in user://save.json

const PATH := "user://save.json"
const DEFAULTS := {
	"unlocked": 1,
	"completed": [],
	"high_scores": {},
	"best_combo": 0,
	"difficulty": "normal",
	"boss_rush_unlocked": false,
	"boss_rush_best": 0,
	"story_cleared": false,
}

var data: Dictionary = {}


func _ready() -> void:
	load_data()


func load_data() -> void:
	data = DEFAULTS.duplicate(true)
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		data.merge(parsed, true)


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func reset() -> void:
	var diff: String = data.get("difficulty", "normal")
	data = DEFAULTS.duplicate(true)
	data.difficulty = diff
	save()


func is_unlocked(i: int) -> bool:
	return i < int(data.unlocked)


func complete_stage(i: int, _score: int) -> void:
	var completed: Array = data.completed
	if not completed.has(i):
		completed.append(i)
	data.unlocked = maxi(int(data.unlocked), mini(i + 2, 6))
	if i >= 5:
		data.story_cleared = true
		data.boss_rush_unlocked = true


func set_high_score(stage_id: String, score: int) -> bool:
	var hs: Dictionary = data.high_scores
	if score > int(hs.get(stage_id, 0)):
		hs[stage_id] = score
		return true
	return false


func set_best_combo(c: int) -> void:
	data.best_combo = maxi(int(data.best_combo), c)


func set_boss_rush_best(score: int) -> void:
	data.boss_rush_best = maxi(int(data.boss_rush_best), score)


func total_high_score() -> int:
	var t := 0
	for v in (data.high_scores as Dictionary).values():
		t += int(v)
	return t


func set_difficulty(d: String) -> void:
	data.difficulty = d
	save()
