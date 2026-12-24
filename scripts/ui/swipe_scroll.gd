class_name SwipeScroll
extends Node
## Vuốt dọc để cuộn ScrollContainer, kể cả khi ngón tay bắt đầu trên nút/khung (các control này
## nuốt sự kiện chạm nên ScrollContainer mặc định không nhận được).
## Chuột (máy tính) vẫn dùng con lăn như thường.

const START_DIST := 14.0
var sc: ScrollContainer
var _touch_id := -1
var _acc := 0.0
var _active := false


static func attach(scroll: ScrollContainer) -> void:
	scroll.scroll_deadzone = 100000   # tắt cơ chế kéo mặc định, dùng cơ chế riêng bên dưới
	var s := SwipeScroll.new()
	s.sc = scroll
	scroll.add_child(s)


func _input(event: InputEvent) -> void:
	if sc == null or not sc.is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var p := sc.get_global_transform().affine_inverse() * t.position
			if Rect2(Vector2.ZERO, sc.size).has_point(p) and _touch_id == -1:
				_touch_id = t.index
				_acc = 0.0
				_active = false
		elif t.index == _touch_id:
			_touch_id = -1
			if _active:
				get_viewport().set_input_as_handled()
			_active = false
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _touch_id:
			return
		if not _active:
			_acc += d.relative.y
			if absf(_acc) < START_DIST:
				return
			_active = true
			sc.scroll_vertical -= int(_acc)
			get_viewport().set_input_as_handled()
			return
		sc.scroll_vertical -= int(d.relative.y)
		get_viewport().set_input_as_handled()
