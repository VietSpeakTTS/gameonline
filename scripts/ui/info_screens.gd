extends Control
## Text screens: HƯỚNG DẪN, KỶ LỤC, CREDITS, ENDING, SETTINGS (standalone),
## selected by the `screen` metadata on the scene root.

const SETTINGS := preload("res://scripts/ui/settings_menu.gd")

var screen := "how_to"
var _scroll: Control
var _speed := 0.0


func _ready() -> void:
	size = Vector2(1920, 1080)
	screen = str(get_meta("screen", "how_to"))
	match screen:
		"how_to":
			_how_to()
		"records":
			_records()
		"credits":
			_credits()
		"ending":
			_ending()
		"settings":
			UIKit.background(self, "res://assets/ui/title_art.png", 0.5)
			var s := Control.new()
			s.set_script(SETTINGS)
			s.closed.connect(func(): SceneManager.goto("menu"))
			add_child(s)


func _how_to() -> void:
	UIKit.background(self, "res://assets/ui/title_art.png", 0.7)
	UIKit.label(self, "HƯỚNG DẪN", Vector2(0, 30), 64, UIKit.GOLD, 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	var l := UIKit.label(self, "", Vector2(110, 130), 28)
	l.size = Vector2(840, 860)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.text = """ĐIỀU KHIỂN
←  →   Trượt patin trái / phải
↑      Nhảy
↓      Cúi người & PHÒNG THỦ (đỡ đòn phía trước)
SPACE  Đấm → Đấm → Đá → Đá xoáy (combo 4 đòn)
       ↓+SPACE: đá thấp · trên không: phi cước
       Khi cầm súng: giữ SPACE để bắn
X      Chưởng năng lượng
ESC    Tạm dừng · F11 toàn màn hình

MẸO
• Boss luôn báo trước đòn đánh: dấu  !  và vùng đỏ trên mặt đất.
• Sau mỗi đòn lớn boss sẽ hở sườn – hãy phản công!
• Đánh liên tục làm boss CHOÁNG (nhận thêm 50% sát thương).
• Sóng xung kích sát đất có thể NHẢY qua.
• Nhặt vũ khí và vật phẩm rơi trên đường."""
	var r := UIKit.label(self, "", Vector2(990, 130), 28)
	r.size = Vector2(840, 860)
	r.autowrap_mode = TextServer.AUTOWRAP_WORD
	var t := "TUYỆT CHIÊU (tốn NĂNG LƯỢNG)\n"
	for id in Hero.SKILL_ORDER:
		var s: Dictionary = GameManager.skills[id]
		var cost := "ULTIMATE đầy" if id == "ultimate" else "%d NL" % int(s.get("energy", 0))
		t += "%-10s  %s  (%s)\n" % [str(s.input), str(s.name_vi), cost]
	t += "\nVŨ KHÍ: Blaster · Laser · Súng điện (gây choáng)\nSúng băng (làm chậm) · Pháo Plasma · Pháo Hoàng Kim\n\nVẬT PHẨM: Hồi máu · Năng lượng · Tăng tốc\nKhiên · Sức mạnh · Điểm thưởng"
	r.text = t
	UIKit.menu(self, [["QUAY LẠI", func(): SceneManager.goto("menu")]], Vector2(760, 990), Vector2(400, 64))


func _records() -> void:
	UIKit.background(self, "res://assets/ui/victory_art.png", 0.6)
	UIKit.label(self, "KỶ LỤC", Vector2(0, 30), 64, UIKit.GOLD, 1920, HORIZONTAL_ALIGNMENT_CENTER, true)
	var p := Panel.new()
	p.position = Vector2(460, 140)
	p.size = Vector2(1000, 800)
	add_child(p)
	var y := 170.0
	for i in 6:
		var sid := GameManager.stage_id(i)
		var scfg: Dictionary = GameManager.stages[sid]
		var done: bool = SaveManager.data.completed.has(i)
		UIKit.label(self, "%d. %s" % [i + 1, str(scfg.name_vi)], Vector2(520, y), 30, Color.WHITE if SaveManager.is_unlocked(i) else Color(0.5, 0.5, 0.55))
		UIKit.label(self, ("✔ " if done else "") + str(int(SaveManager.data.high_scores.get(sid, 0))), Vector2(1100, y), 30, UIKit.GOLD, 300, HORIZONTAL_ALIGNMENT_RIGHT, true)
		y += 70.0
	y += 20.0
	for pair in [["Tổng điểm cốt truyện", str(SaveManager.total_high_score())], ["Combo cao nhất", str(int(SaveManager.data.best_combo))],
			["Boss Rush", str(int(SaveManager.data.boss_rush_best)) if SaveManager.data.boss_rush_unlocked else "Chưa mở"],
			["Độ khó hiện tại", str(GameManager.diff().name)]]:
		UIKit.label(self, str(pair[0]), Vector2(520, y), 30, Color(0.7, 0.9, 1))
		UIKit.label(self, str(pair[1]), Vector2(1100, y), 30, UIKit.GOLD, 300, HORIZONTAL_ALIGNMENT_RIGHT, true)
		y += 64.0
	UIKit.menu(self, [["QUAY LẠI", func(): SceneManager.goto("menu")]], Vector2(760, 970), Vector2(400, 64))


func _scroll_text(text: String, bg: String) -> void:
	UIKit.background(self, bg, 0.45)
	_scroll = Control.new()
	_scroll.position = Vector2(0, 1100)
	add_child(_scroll)
	var l := UIKit.label(_scroll, text, Vector2(260, 0), 36, Color.WHITE, 1400, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_speed = 70.0
	UIKit.label(self, "ENTER / ESC: bỏ qua", Vector2(0, 1030), 22, Color(0.8, 0.8, 0.9), 1880, HORIZONTAL_ALIGNMENT_RIGHT)


func _ending() -> void:
	AudioManager.play_music("music_ending")
	AudioManager.stop_ambience()
	SaveManager.data.story_cleared = true
	SaveManager.data.boss_rush_unlocked = true
	SaveManager.save()
	_scroll_text("""ĐẠI CHIẾN ĐÃ KẾT THÚC

Hoàng Đế Quái Vật gục ngã giữa Vịnh Hạ Long.
Mây giông tan dần, mặt trời ló rạng trên những dãy núi đá vôi.

Từ phố cổ Hà Nội đến cảng Hải Phòng,
từ cầu Rồng Đà Nẵng đến đèn lồng Hội An,
từ Sài Gòn rực rỡ đến vịnh biển kỳ quan –
người dân lại xuống phố, tiếng xe máy lại rộn ràng.

SIÊU NHÂN TÓC VÀNG trượt patin về phía bình minh.
Thế giới đã bình yên… cho đến lần sau!

TỔNG ĐIỂM CỐT TRUYỆN: %d
COMBO CAO NHẤT: %d

ĐÃ MỞ KHÓA: BOSS RUSH

CẢM ƠN BẠN ĐÃ CHƠI!""" % [SaveManager.total_high_score(), int(SaveManager.data.best_combo)], "res://assets/ui/ending_art.png")


func _credits() -> void:
	AudioManager.play_music("music_ending")
	_scroll_text("""GOLDEN HERO – MONSTER WAR
SIÊU NHÂN TÓC VÀNG – ĐẠI CHIẾN QUÁI VẬT
Phiên bản 1.0

THIẾT KẾ & LẬP TRÌNH
Đội phát triển Interstellar
với Claude Code (Anthropic)

ENGINE
Godot Engine 4 – giấy phép MIT

ĐỒ HỌA
Tạo bằng OpenAI Images API, xử lý pixel-art bằng Python/Pillow
Hiệu ứng: shader & hạt thủ tục trong Godot

ÂM THANH & NHẠC
Tổng hợp chiptune nguyên bản bằng Python

FONT CHỮ
Bungee – David Jonathan Ross (SIL Open Font License)
Be Vietnam Pro – Lâm Bảo & cộng sự (SIL Open Font License)

Mọi nhân vật, quái vật và địa danh trong game
được thể hiện theo phong cách giả tưởng vui nhộn.

CẢM ƠN BẠN ĐÃ CHƠI!""", "res://assets/ui/victory_art.png")


func _process(delta: float) -> void:
	if _scroll:
		_scroll.position.y -= _speed * delta
		if _scroll.position.y < -1700.0:
			_finish()


func _unhandled_input(event: InputEvent) -> void:
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if _scroll and (click or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		_finish()
	elif screen in ["how_to", "records"] and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		SceneManager.goto("menu")


func _finish() -> void:
	_scroll = null
	SceneManager.goto("credits" if screen == "ending" else "menu")
