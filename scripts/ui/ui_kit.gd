class_name UIKit
extends RefCounted
## Shared UI theme (Vietnamese fonts, arcade buttons/panels) and small builders.

const BODY_FONT := "res://assets/fonts/BeVietnamPro-Bold.ttf"
const TITLE_FONT := "res://assets/fonts/Bungee-Regular.ttf"
const GOLD := Color(1.0, 0.82, 0.25)
const INK := Color(0.05, 0.03, 0.1)


## Arrow glyphs (← ↑ → ↓) are missing from both fonts; the web build has no
## system font fallback, so attach one explicitly.
const SYMBOL_FONT := "res://assets/fonts/NotoSansMath-Regular.ttf"


static func _with_fallback(path: String) -> Font:
	var f: Font = load(path)
	if f.fallbacks.is_empty():
		f.fallbacks = [load(SYMBOL_FONT)]
	return f


static func body_font() -> Font:
	return _with_fallback(BODY_FONT)


static func title_font() -> Font:
	return _with_fallback(TITLE_FONT)


static func _box(bg: Color, border: Color, bw := 4, radius := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 6
	return sb


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 30
	t.set_color("font_color", "Label", Color.WHITE)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 8)
	t.set_stylebox("normal", "Button", _box(Color(0.1, 0.07, 0.2, 0.85), Color(0.35, 0.3, 0.55)))
	t.set_stylebox("hover", "Button", _box(Color(0.25, 0.15, 0.4, 0.95), GOLD))
	t.set_stylebox("focus", "Button", _box(Color(0.3, 0.18, 0.05, 0.95), GOLD, 6))
	t.set_stylebox("pressed", "Button", _box(Color(0.5, 0.35, 0.05, 1.0), Color.WHITE, 6))
	t.set_stylebox("disabled", "Button", _box(Color(0.1, 0.1, 0.12, 0.6), Color(0.25, 0.25, 0.3)))
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.55))
	t.set_color("font_outline_color", "Button", INK)
	t.set_constant("outline_size", "Button", 6)
	t.set_font_size("font_size", "Button", 32)
	t.set_stylebox("panel", "Panel", _box(Color(0.06, 0.04, 0.14, 0.88), Color(0.45, 0.35, 0.7), 4, 16))
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.06, 0.04, 0.14, 0.88), Color(0.45, 0.35, 0.7), 4, 16))
	for c in ["OptionButton", "CheckButton"]:
		t.set_stylebox("normal", c, _box(Color(0.1, 0.07, 0.2, 0.85), Color(0.35, 0.3, 0.55), 3, 8))
		t.set_stylebox("hover", c, _box(Color(0.25, 0.15, 0.4, 0.95), GOLD, 3, 8))
		t.set_stylebox("focus", c, _box(Color(0.3, 0.18, 0.05, 0.95), GOLD, 4, 8))
		t.set_stylebox("pressed", c, _box(Color(0.3, 0.18, 0.05, 0.95), GOLD, 4, 8))
		t.set_font_size("font_size", c, 26)
	var grab := _box(GOLD, Color.WHITE, 2, 12)
	grab.content_margin_left = 12
	grab.content_margin_right = 12
	t.set_stylebox("slider", "HSlider", _box(Color(0.15, 0.12, 0.25), Color(0.4, 0.35, 0.6), 2, 6))
	t.set_stylebox("grabber_area", "HSlider", _box(Color(0.9, 0.6, 0.15), Color(0.9, 0.6, 0.15), 0, 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(GOLD, GOLD, 0, 6))
	t.set_font_size("font_size", "PopupMenu", 26)
	return t


static func label(parent: Node, text: String, pos: Vector2, size := 30, color := Color.WHITE,
		width := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if title:
		l.add_theme_font_override("font", title_font())
		l.add_theme_constant_override("outline_size", maxi(8, size / 5))
	if width > 0.0:
		l.size = Vector2(width, 0)
		l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func rect(parent: Node, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


static func button(parent: Node, text: String, pos: Vector2, size: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.pressed.connect(func():
		AudioManager.play_ui("ui_confirm")
		cb.call())
	b.focus_entered.connect(func(): AudioManager.play_ui("ui_move"))
	parent.add_child(b)
	return b


static func background(parent: Control, path: String, dim := 0.35) -> void:
	if ResourceLoader.exists(path):
		var t := TextureRect.new()
		t.texture = load(path)
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.position = Vector2.ZERO
		t.size = Vector2(1920, 1080)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(t)
	else:
		rect(parent, Vector2.ZERO, Vector2(1920, 1080), Color(0.08, 0.05, 0.15))
	if dim > 0.0:
		rect(parent, Vector2.ZERO, Vector2(1920, 1080), Color(0, 0, 0, dim))


## Vertical keyboard/gamepad navigable menu. Returns the buttons.
static func menu(parent: Node, items: Array, pos: Vector2, size := Vector2(520, 72), gap := 18.0) -> Array[Button]:
	var out: Array[Button] = []
	for i in items.size():
		var it: Array = items[i]
		var b := button(parent, str(it[0]), pos + Vector2(0, i * (size.y + gap)), size, it[1])
		if it.size() > 2:
			b.disabled = not bool(it[2])
		out.append(b)
	for i in out.size():
		out[i].focus_neighbor_top = out[(i - 1 + out.size()) % out.size()].get_path()
		out[i].focus_neighbor_bottom = out[(i + 1) % out.size()].get_path()
	for b in out:
		if not b.disabled:
			b.grab_focus.call_deferred()
			break
	return out


static func logo(parent: Node, center_x: float, y: float, scale_k := 1.0) -> void:
	label(parent, "SIÊU NHÂN TÓC VÀNG", Vector2(center_x - 900, y), int(96 * scale_k), GOLD, 1800, HORIZONTAL_ALIGNMENT_CENTER, true)
	label(parent, "ĐẠI CHIẾN QUÁI VẬT", Vector2(center_x - 900, y + 120 * scale_k), int(58 * scale_k), Color(1, 0.45, 0.3), 1800, HORIZONTAL_ALIGNMENT_CENTER, true)
	label(parent, "GOLDEN HERO · MONSTER WAR", Vector2(center_x - 900, y + 200 * scale_k), int(30 * scale_k), Color(0.7, 0.9, 1), 1800, HORIZONTAL_ALIGNMENT_CENTER)
