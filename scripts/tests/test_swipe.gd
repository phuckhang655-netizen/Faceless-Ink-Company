extends SceneTree
## Vuốt dọc phải cuộn được ScrollContainer, kể cả khi bắt đầu trên Button/Panel.

var errs := 0
var checks := 0

func ok(c: bool, m: String) -> void:
	checks += 1
	if not c:
		errs += 1
		print("LỖI: ", m)

func _init() -> void:
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().size = Vector2i(1280, 720)
	var sc := ScrollContainer.new()
	sc.size = Vector2(400, 300)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	get_root().add_child(sc)
	SwipeScroll.attach(sc)
	var box := VBoxContainer.new()
	sc.add_child(box)
	for i in 20:
		var b := Button.new()
		b.custom_minimum_size = Vector2(380, 80)
		box.add_child(b)
	await process_frame
	await process_frame
	ok(sc.get_v_scroll_bar().max_value > 300, "nội dung phải dài hơn khung")
	var tf: Transform2D = get_root().get_final_transform()
	for start_y in [40.0, 130.0, 250.0]:
		sc.scroll_vertical = 0
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.position = tf * Vector2(200, start_y)
		t.pressed = true
		Input.parse_input_event(t)
		await process_frame
		var y: float = start_y
		for i in 10:
			var d := InputEventScreenDrag.new()
			d.index = 0
			d.relative = tf.basis_xform(Vector2(0, -15))
			y -= 15
			d.position = tf * Vector2(200, y)
			Input.parse_input_event(d)
			await process_frame
		var r := InputEventScreenTouch.new()
		r.index = 0
		r.position = tf * Vector2(200, y)
		r.pressed = false
		Input.parse_input_event(r)
		await process_frame
		ok(sc.scroll_vertical > 80, "vuốt từ y=%s phải cuộn (được %s)" % [start_y, sc.scroll_vertical])
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [checks, errs])
	quit(errs)
