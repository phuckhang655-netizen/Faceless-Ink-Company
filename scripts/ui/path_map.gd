class_name PathMap
extends Control
## Sơ đồ phân nhánh của một ải: mỗi lớp một cột, mỗi lối rẽ một nút, nối bằng đường kẻ (kiểu bản đồ roguelike).
## Lớp đã qua: nút đã chọn sáng, nút bỏ lỡ mờ. Lớp hiện tại: nút bấm được nếu còn phải chọn. Lớp sau: thấy loại phòng nhưng mờ.
## Nút của lớp hiện tại đặt tên Pick_<lối>.

const NODE_H := 58.0
const MAP_H := 235.0
const PAD := 8.0

var _flow: GameFlow
var _layers: int = 1
var _pos: Dictionary = {}   # "lớp:lối" -> Vector2 (tâm nút)
var _counts: Array = []


static func type_color(t: int) -> Color:
	match t:
		RoomSpec.Type.ELITE:
			return Color(0.62, 0.28, 0.22)
		RoomSpec.Type.BOSS:
			return Color(0.75, 0.15, 0.15)
		RoomSpec.Type.BATTLE:
			return Color(0.55, 0.52, 0.46)
	return Color(0.32, 0.50, 0.40)


static func short_label(t: int) -> String:
	match t:
		RoomSpec.Type.BATTLE:
			return "Trận"
		RoomSpec.Type.ELITE:
			return "Tinh nhuệ"
		RoomSpec.Type.BOSS:
			return "BOSS"
		RoomSpec.Type.WATER_MACHINE:
			return "Máy nước"
		RoomSpec.Type.EVENT:
			return "Sự kiện"
		RoomSpec.Type.SPECIAL_SHOP:
			return "Chợ đen"
		RoomSpec.Type.REST:
			return "Nghỉ"
	return "?"


func setup(flow: GameFlow, width: float) -> void:
	_flow = flow
	var run := flow.run
	_layers = int(flow.path_progress()["total"])
	custom_minimum_size = Vector2(width, MAP_H)
	size = custom_minimum_size
	var col_w := width / float(_layers)
	var node_w := minf(col_w - 14.0, 118.0)
	for layer in range(1, _layers + 1):
		var opts := flow.plan.options(run.stage, layer)
		_counts.append(opts.size())
		for spec: RoomSpec in opts:
			var cx := col_w * (layer - 0.5)
			var cy := PAD + (MAP_H - 2.0 * PAD) * (spec.choice + 1.0) / float(opts.size() + 1) if opts.size() > 1 else MAP_H * 0.5
			# với 2 lối: dùng hàng trên và dưới; với 3 lối: trên, giữa, dưới
			if opts.size() == 2:
				cy = MAP_H * (0.3 if spec.choice == 0 else 0.7)
			elif opts.size() == 3:
				cy = MAP_H * (0.17 + 0.33 * spec.choice)
			_pos["%d:%d" % [layer, spec.choice]] = Vector2(cx, cy)
			add_child(_make_node(spec, layer, Vector2(cx, cy), node_w))
	queue_redraw()


func _picked(layer: int) -> int:
	var run := _flow.run
	if layer == run.room:
		return -1 if run.choice_pending else run.choice
	if layer < run.room:
		return int(run.picks[layer - 1]) if layer - 1 < run.picks.size() else -1
	return -1


func _make_node(spec: RoomSpec, layer: int, center: Vector2, w: float) -> Button:
	var run := _flow.run
	var b := Button.new()
	b.text = short_label(spec.type)
	if layer == run.room and _counts[layer - 1] > 1:
		b.text = "%d. %s" % [spec.choice + 1, b.text]   # khớp với dòng mô tả Lối 1, 2, 3 bên dưới
	b.custom_minimum_size = Vector2(w, NODE_H)
	b.size = Vector2(w, NODE_H)
	b.position = center - b.size * 0.5
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 19)
	var f := UiKit.display_font()
	if f != null:
		b.add_theme_font_override("font", f)
	var base := type_color(spec.type)
	var is_past := layer < run.room
	var is_now := layer == run.room
	var taken := _picked(layer) == spec.choice
	var fill := base
	var border := UiKit.COLOR_EDGE
	var text := UiKit.COLOR_INK
	if is_past and not taken:
		fill = base.darkened(0.65)
		text = Color(0.5, 0.48, 0.44)
	elif is_past and taken:
		border = UiKit.COLOR_ACCENT
	elif is_now and taken:
		border = UiKit.COLOR_ACCENT
		fill = base.lightened(0.15)
	elif is_now and run.choice_pending:
		border = UiKit.COLOR_ACCENT
	elif is_now:
		fill = base.darkened(0.55)   # đã chọn lối khác
		text = Color(0.6, 0.58, 0.52)
	else:
		fill = base.darkened(0.45)
		text = Color(0.8, 0.78, 0.72)
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(4 if ((is_now and (taken or run.choice_pending)) or (is_past and taken)) else 2)
	sb.border_color = border
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, text)
	if is_now and run.choice_pending:
		b.name = "Pick_%d" % spec.choice
		var c := spec.choice
		b.pressed.connect(func(): _flow.choose_room(c))
	else:
		b.name = "Node_%d_%d" % [layer, spec.choice]
		b.disabled = true
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _draw() -> void:
	if _flow == null:
		return
	var run := _flow.run
	for layer in range(1, _layers):
		for a in _counts[layer - 1]:
			for bn in _counts[layer]:
				var p1: Vector2 = _pos["%d:%d" % [layer, a]]
				var p2: Vector2 = _pos["%d:%d" % [layer + 1, bn]]
				var on_path: bool = false
				if layer + 1 <= run.room and _picked(layer) == a:
					var nxt := _picked(layer + 1)
					on_path = nxt == bn or nxt == -1 and layer + 1 == run.room
				var col := Color(0.35, 0.33, 0.30, 0.55)
				var wd := 2.0
				if on_path:
					col = UiKit.COLOR_ACCENT
					wd = 5.0
				elif layer >= run.room:
					col = Color(0.55, 0.52, 0.46, 0.6)
				draw_line(p1, p2, col, wd, true)
