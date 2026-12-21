class_name UiKit
extends RefCounted
## Dựng nhanh các thành phần giao diện thống nhất (chữ to, vùng chạm lớn cho điện thoại).

const BUTTON_MIN := Vector2(280, 72)   # lớn hơn 48 dp
const FONT := 30
const FONT_BIG := 56
const FONT_SMALL := 24
const COLOR_BG := Color(0.09, 0.09, 0.12)
const COLOR_PANEL := Color(0.16, 0.16, 0.21)
const COLOR_ACCENT := Color(0.95, 0.78, 0.30)
const COLOR_BAD := Color(0.95, 0.40, 0.35)


static func button(text: String, min_size: Vector2 = BUTTON_MIN) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", FONT)
	b.focus_mode = Control.FOCUS_NONE
	style_button(b)
	return b


## Áp kiểu nút chung (nền, viền, bo góc) cho một Button bất kỳ.
static func style_button(b: Button) -> void:
	b.pressed.connect(func(): Sfx.play("click", 40))
	b.add_theme_stylebox_override("normal", _button_style(Color(0.27, 0.27, 0.38)))
	b.add_theme_stylebox_override("hover", _button_style(Color(0.34, 0.34, 0.48)))
	b.add_theme_stylebox_override("pressed", _button_style(Color(0.45, 0.36, 0.12)))
	b.add_theme_stylebox_override("disabled", _button_style(Color(0.15, 0.15, 0.19)))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.5))


static func _button_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	sb.border_color = Color(0.45, 0.45, 0.58)
	sb.set_border_width_all(2)
	return sb


static func label(text: String, size: int = FONT, color: Color = Color.WHITE, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	# Nhãn nằm trong container không có bề rộng cố định (thanh trên, hàng ngang co lại) phải tắt wrap, nếu không chữ xuống dòng từng ký tự.
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	return l


static func panel(color: Color = COLOR_PANEL, margin: int = 20) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(margin)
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
