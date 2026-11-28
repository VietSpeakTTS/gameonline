extends Control
## Loading screen: threaded preload of the heavy textures, then main menu.

var _paths: Array[String] = []
var _bar: ColorRect
var _label: Label
var _done := false


func _ready() -> void:
	size = Vector2(1920, 1080)
	UIKit.rect(self, Vector2.ZERO, Vector2(1920, 1080), Color(0.03, 0.02, 0.08))
	UIKit.logo(self, 960, 250, 0.9)
	UIKit.rect(self, Vector2(560, 760), Vector2(800, 24), Color(0.15, 0.1, 0.25))
	_bar = UIKit.rect(self, Vector2(564, 764), Vector2(0, 16), UIKit.GOLD)
	_label = UIKit.label(self, "ĐANG TẢI...", Vector2(0, 800), 28, Color(0.8, 0.85, 1), 1920, HORIZONTAL_ALIGNMENT_CENTER)
	for sid in GameManager.STAGE_IDS:
		_paths.append("res://assets/backgrounds/%s.png" % sid)
	for b in GameManager.bosses:
		for pose in ["idle", "attack", "hurt", "special"]:
			_paths.append("res://assets/bosses/%s/%s.png" % [b, pose])
	_paths.append("res://assets/ui/title_art.png")
	_paths = _paths.filter(func(p): return ResourceLoader.exists(p))
	for p in _paths:
		ResourceLoader.load_threaded_request(p)


func _process(_delta: float) -> void:
	if _done:
		return
	var ready := 0
	for p in _paths:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			ready += 1
	var f := float(ready) / maxf(1.0, _paths.size())
	_bar.size.x = 792.0 * f
	_label.text = "ĐANG TẢI... %d%%" % int(f * 100)
	if ready >= _paths.size():
		_done = true
		for p in _paths:
			ResourceLoader.load_threaded_get(p)
		SceneManager.goto("menu")
