class_name UiKit
extends RefCounted
## Dựng nhanh các thành phần giao diện thống nhất (chữ to, vùng chạm lớn cho điện thoại).

const BUTTON_MIN := Vector2(280, 72)   # lớn hơn 48 dp
const FONT := 30
const FONT_BIG := 56
const FONT_SMALL := 24
const COLOR_BG := Color(0.07, 0.065, 0.06)
const COLOR_PANEL := Color(0.13, 0.12, 0.11)
const COLOR_ACCENT := Color(0.83, 0.69, 0.34)
const COLOR_BAD := Color(0.95, 0.40, 0.35)
const COLOR_INK := Color(0.04, 0.04, 0.04)
const COLOR_PAPER := Color(0.93, 0.89, 0.78)
const COLOR_EDGE := Color(0.42, 0.39, 0.33)
const DISPLAY_FONT_PATH := "res://assets/fonts/Anton-Regular.ttf"

static var _display_font: Font = null


## Font poster đậm (Anton) cho tiêu đề, nút và số. null nếu chưa nhập file font (rơi về font mặc định).
static func display_font() -> Font:
	if _display_font == null and ResourceLoader.exists(DISPLAY_FONT_PATH):
		_display_font = load(DISPLAY_FONT_PATH) as Font
	return _display_font


static func button(text: String, min_size: Vector2 = BUTTON_MIN) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", FONT)
	b.focus_mode = Control.FOCUS_NONE
	style_button(b)
	return b


## Nút chính (hành động quan trọng nhất của màn): nền vàng.
static func primary(b: Button) -> Button:
	_apply_button_look(b, COLOR_ACCENT, Color(0.90, 0.77, 0.44), Color(0.64, 0.50, 0.20))
	return b


## Áp kiểu nút chung (giấy, viền mực dày, đổ bóng cứng) cho một Button bất kỳ.
static func style_button(b: Button) -> void:
	b.pressed.connect(func(): Sfx.play("click", 40))
	_apply_button_look(b, COLOR_PAPER, Color(1.0, 0.97, 0.88), Color(0.74, 0.69, 0.55))


static func _apply_button_look(b: Button, normal: Color, hover: Color, pressed: Color) -> void:
	b.add_theme_stylebox_override("normal", _button_style(normal, 6))
	b.add_theme_stylebox_override("hover", _button_style(hover, 6))
	b.add_theme_stylebox_override("pressed", _button_style(pressed, 1))
	b.add_theme_stylebox_override("disabled", _button_style(Color(0.20, 0.19, 0.17), 0, Color(0.35, 0.33, 0.29)))
	b.add_theme_color_override("font_color", COLOR_INK)
	b.add_theme_color_override("font_hover_color", COLOR_INK)
	b.add_theme_color_override("font_pressed_color", COLOR_INK)
	b.add_theme_color_override("font_focus_color", COLOR_INK)
	b.add_theme_color_override("font_disabled_color", Color(0.48, 0.45, 0.40))
	var f := display_font()
	if f != null:
		b.add_theme_font_override("font", f)


static func _button_style(color: Color, shadow: int, border: Color = COLOR_INK) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.shadow_color = COLOR_INK
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0, shadow)
	if shadow > 0:
		sb.shadow_size = 1
	# Nút bị nhấn lún xuống: bóng ngắn lại, nội dung dời xuống.
	sb.content_margin_top = 10 + (6 - shadow if shadow > 0 else 0)
	return sb


static func label(text: String, size: int = FONT, color: Color = Color.WHITE, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	# Tiêu đề lớn dùng font poster có viền mực.
	if size >= 40:
		var f := display_font()
		if f != null:
			l.add_theme_font_override("font", f)
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", COLOR_INK)
	elif color == COLOR_ACCENT and size >= 18:
		var hf := display_font()
		if hf != null:
			l.add_theme_font_override("font", hf)
	# Nhãn nằm trong container không có bề rộng cố định (thanh trên, hàng ngang co lại) phải tắt wrap, nếu không chữ xuống dòng từng ký tự.
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	return l


static func panel(color: Color = COLOR_PANEL, margin: int = 20) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(margin)
	sb.border_color = COLOR_EDGE
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.85)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(0, 5)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func vbox(sep: int = 16) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 16) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func center(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(child)
	return c


## Xóa mọi con của container (queue_free) để dựng lại màn.
static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
