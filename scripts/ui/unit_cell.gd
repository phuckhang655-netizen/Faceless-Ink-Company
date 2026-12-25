class_name UnitCell
extends PanelContainer
## Một ô quân (trên lưới hoặc hàng chờ). Chạm để chọn, kéo thả để đổi chỗ. Quân null là ô trống.

const SIZE := Vector2(104, 76)

var unit: BattleUnit = null
var on_tap: Callable = Callable()          # func()
var on_drop: Callable = Callable()         # func(dropped: BattleUnit)
var _drag_started := false


func setup(p_unit: BattleUnit, selected: bool, caption: String = "") -> void:
	unit = p_unit
	custom_minimum_size = SIZE
	var sb := StyleBoxFlat.new()
	# Quân là thẻ giấy kem viền mực (tranh đen trắng nổi trên giấy); ô trống tối.
	sb.bg_color = Color(0.86, 0.82, 0.70) if unit != null else Color(0.10, 0.095, 0.09)
	if selected:
		sb.bg_color = UiKit.COLOR_ACCENT
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(3)
	sb.border_color = UiKit.COLOR_INK if unit != null else UiKit.COLOR_EDGE
	sb.set_border_width_all(3 if unit != null else 2)
	if unit != null:
		sb.shadow_color = Color(0, 0, 0, 0.9)
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(0, 4)
	add_theme_stylebox_override("panel", sb)
	var l := UiKit.label("", 15)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if unit == null:
		l.text = caption
		l.add_theme_color_override("font_color", Color(0.5, 0.47, 0.42))
	else:
		l.add_theme_color_override("font_color", UiKit.COLOR_INK)
		var stars := "★".repeat(unit.star)
		var mask := " [M]" if unit.mask != null else ""
		var hurt := " (thương)" if unit.injured else ""
		l.text = "%s\n%s%s%s" % [unit.data.ten, stars, mask, hurt]
		if ArtLibrary.unit_texture(unit.data.id) != null:
			l.text = "%s%s%s" % [unit.data.ten, mask, hurt]  # sao hiện phía trên nhân vật
	var art := ArtLibrary.unit_texture(unit.data.id) if unit != null else null
	if art != null:
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_theme_constant_override("separation", 0)
		var star_label := UiKit.label("★".repeat(unit.star), 13, Color(0.78, 0.56, 0.10), false)
		star_label.name = "Stars"
		star_label.add_theme_constant_override("outline_size", 4)
		star_label.add_theme_color_override("font_outline_color", UiKit.COLOR_INK)
		star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		star_label.mouse_filter = Control.MOUSE_FILTER_PASS
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_PASS
		star_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(star_label)
		var mask_tex: Texture2D = ArtLibrary.mask_texture(unit.mask.id) if unit.mask != null else null
		if mask_tex != null:
			var mi := TextureRect.new()
			mi.name = "MaskIcon"
			mi.texture = mask_tex
			mi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mi.custom_minimum_size = Vector2(20, 20)
			mi.mouse_filter = Control.MOUSE_FILTER_PASS
			var frame := PanelContainer.new()
			var fsb := StyleBoxFlat.new()
			fsb.bg_color = Color(0.04, 0.04, 0.04)
			fsb.border_color = unit.mask.quality_color()
			fsb.set_border_width_all(2)
			fsb.set_corner_radius_all(4)
			fsb.set_content_margin_all(1)
			frame.add_theme_stylebox_override("panel", fsb)
			frame.mouse_filter = Control.MOUSE_FILTER_PASS
			frame.add_child(mi)
			top.add_child(frame)
			l.text = l.text.replace(" [M]", "")
		box.add_child(top)
		# Tranh phủ cả ô; sao, mặt nạ và tên là lớp phủ ở trên.
		var tr := TextureRect.new()
		tr.texture = art
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_PASS
		var tr_wrap := MarginContainer.new()
		tr_wrap.add_theme_constant_override("margin_top", 8)
		tr_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
		tr_wrap.add_child(tr)
		add_child(tr_wrap)
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(spacer)
		l.size_flags_vertical = Control.SIZE_SHRINK_END
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
		l.text = l.text.replace("\n", " ")
		# Thu nhỏ chữ cho vừa bề ngang ô (tên dài không bị cắt).
		var fs := 14
		var font := ThemeDB.fallback_font
		while fs > 9 and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > SIZE.x - 14:
			fs -= 1
		l.add_theme_font_size_override("font_size", fs)
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_outline_color", Color(0.86, 0.82, 0.70) if not selected else UiKit.COLOR_ACCENT)
		clip_contents = true
		box.add_child(l)
		add_child(box)
	else:
		add_child(l)
	mouse_filter = Control.MOUSE_FILTER_STOP
	l.mouse_filter = Control.MOUSE_FILTER_PASS


func tap() -> void:
	if on_tap.is_valid():
		on_tap.call()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_started = false
		elif not _drag_started:
			tap()


func _get_drag_data(_at: Vector2) -> Variant:
	if unit == null:
		return null
	_drag_started = true
	var preview := UiKit.label(unit.data.ten, 22, UiKit.COLOR_ACCENT)
	set_drag_preview(preview)
	return {"unit": unit}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and data.has("unit")


func _drop_data(_at: Vector2, data: Variant) -> void:
	if on_drop.is_valid():
		on_drop.call(data["unit"])
