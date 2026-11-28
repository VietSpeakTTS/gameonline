extends Node
## Builds the input map (keyboard + gamepad), supports remapping (saved to
## user://controls.json), F11 fullscreen and an input buffer for attacks.

const PATH := "user://controls.json"
const ACTIONS := {
	"move_left": {"label": "Sang trái", "keys": [KEY_LEFT, KEY_A], "joy": [JOY_BUTTON_DPAD_LEFT], "axis": [JOY_AXIS_LEFT_X, -1.0]},
	"move_right": {"label": "Sang phải", "keys": [KEY_RIGHT, KEY_D], "joy": [JOY_BUTTON_DPAD_RIGHT], "axis": [JOY_AXIS_LEFT_X, 1.0]},
	"jump": {"label": "Nhảy", "keys": [KEY_UP, KEY_W], "joy": [JOY_BUTTON_DPAD_UP], "axis": [JOY_AXIS_LEFT_Y, -1.0]},
	"crouch": {"label": "Cúi / Phòng thủ", "keys": [KEY_DOWN, KEY_S], "joy": [JOY_BUTTON_DPAD_DOWN], "axis": [JOY_AXIS_LEFT_Y, 1.0]},
	"attack": {"label": "Đấm / Đá / Bắn", "keys": [KEY_SPACE, KEY_J], "joy": [JOY_BUTTON_A], "axis": []},
	"special": {"label": "Chưởng năng lượng", "keys": [KEY_X, KEY_K], "joy": [JOY_BUTTON_B], "axis": []},
	"pause": {"label": "Tạm dừng", "keys": [KEY_ESCAPE, KEY_P], "joy": [JOY_BUTTON_START], "axis": []},
}
const REMAPPABLE: Array[String] = ["move_left", "move_right", "jump", "crouch", "attack", "special", "pause"]

var remap: Dictionary = {}  # action -> physical keycode (primary key override)
var _last_press: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.open(PATH, FileAccess.READ).get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			remap = parsed
	rebuild()
	if not InputMap.has_action("fullscreen"):
		InputMap.add_action("fullscreen")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F11
		InputMap.action_add_event("fullscreen", ev)


func rebuild() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.35)
		var def: Dictionary = ACTIONS[action]
		var keys: Array = def["keys"].duplicate()
		if remap.has(action):
			var k := int(remap[action])
			keys.erase(k)
			keys[0] = k
		for k in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = int(k)
			InputMap.action_add_event(action, ev)
		for b in def["joy"]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = int(b)
			InputMap.action_add_event(action, jb)
		var ax: Array = def["axis"]
		if ax.size() == 2:
			var jm := InputEventJoypadMotion.new()
			jm.axis = int(ax[0])
			jm.axis_value = float(ax[1])
			InputMap.action_add_event(action, jm)


func set_key(action: String, keycode: int) -> void:
	# Remove this key from any other action's primary slot to avoid conflicts.
	for other in remap.keys():
		if other != action and int(remap[other]) == keycode:
			remap.erase(other)
	remap[action] = keycode
	rebuild()
	save()


func reset_defaults() -> void:
	remap.clear()
	rebuild()
	save()


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(remap))


func primary_key(action: String) -> int:
	if remap.has(action):
		return int(remap[action])
	return int(ACTIONS[action]["keys"][0])


func key_label(action: String) -> String:
	return OS.get_keycode_string(primary_key(action))


func _physics_process(_delta: float) -> void:
	for a in ["attack", "special"]:
		if Input.is_action_just_pressed(a):
			_last_press[a] = Engine.get_physics_frames()


## True if `action` was pressed within the last `frames` physics frames.
func buffered(action: String, frames := 8) -> bool:
	return Engine.get_physics_frames() - int(_last_press.get(action, -1000)) <= frames


func consume(action: String) -> void:
	_last_press[action] = -1000


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		SettingsManager.toggle_fullscreen()
		get_viewport().set_input_as_handled()
