class_name WorkshopScreen
extends RefCounted
## Màn Xưởng mặt nạ (mục 8 và 17 GDD): chế, sửa bản vẽ, gắn, gỡ, bỏ mặt nạ. Logic ở MaskWorkshop.

const RESULT_TEXT := {
	MaskWorkshop.Result.NO_BLUEPRINT: "Chưa có bản vẽ này.",
	MaskWorkshop.Result.INVENTORY_FULL: "Kho mặt nạ đã đầy.",
	MaskWorkshop.Result.NOT_ENOUGH_INK: "Không đủ mực.",
	MaskWorkshop.Result.INVALID: "Không thực hiện được.",
	MaskWorkshop.Result.ALREADY_MASKED: "Quân này đã đeo mặt nạ.",
	MaskWorkshop.Result.NOT_OWNED: "Không có quân này.",
	MaskWorkshop.Result.NO_MASK: "Không có mặt nạ.",
}

var run: RunState
var catalog: MaskCatalog
var db: UnitDatabase
var on_back: Callable
var root: Control
var selected_bp := ""        # bản vẽ đang chọn ở cột giữa
var mode := "main"           # main, attach (chọn quân để gắn), detach (chọn quân để gỡ)
var pending: Mask = null     # mặt nạ đang chờ gắn
var message := ""
var message_color := UiKit.COLOR_ACCENT
var on_changed: Callable = Callable()   # báo cho thanh trên cập nhật mực


static func build(p_root: Control, p_run: RunState, p_catalog: MaskCatalog, p_db: UnitDatabase, p_on_back: Callable, p_on_changed: Callable = Callable()) -> WorkshopScreen:
	var s := WorkshopScreen.new()
	s.root = p_root
	s.run = p_run
	s.catalog = p_catalog
	s.db = p_db
	s.on_back = p_on_back
	s.on_changed = p_on_changed
	s._build()
	return s


func mask_text(m: Mask) -> String:
	return "%s (%s): %s" % [catalog.display_name(m.id), m.quality_name(), str(catalog.masks.get(m.id, {}).get("mo_ta", ""))]


func _report(r: int, ok_text: String, color: Color = UiKit.COLOR_ACCENT) -> void:
	message_color = color if r == MaskWorkshop.Result.OK else UiKit.COLOR_BAD
	message = ok_text if r == MaskWorkshop.Result.OK else str(RESULT_TEXT.get(r, "Không thực hiện được."))
	_build()


func _icon(id: String, size: Vector2 = Vector2(64, 66)) -> Control:
	var tex := ArtLibrary.mask_texture(id)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = size if tex != null else Vector2.ZERO
	tr.mouse_filter = Control.MOUSE_FILTER_PASS
	return tr


func _small_button(text: String, name: String, w: float = 0.0) -> Button:
	var b := UiKit.button(text, Vector2(w, 52))
	b.name = name
	b.add_theme_font_size_override("font_size", 20)
	return b


## Một cột có tiêu đề và vùng cuộn riêng (ngưỡng kéo lớn để chạm nút không bị nhầm với vuốt).
func _column(title: String) -> VBoxContainer:
	var p := UiKit.panel(UiKit.COLOR_PANEL, 8)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var outer := UiKit.vbox(6)
	outer.add_child(UiKit.label(title, 22, UiKit.COLOR_ACCENT, false))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	SwipeScroll.attach(sc)
	outer.add_child(sc)
	var inner := UiKit.vbox(8)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(inner)
	p.add_child(outer)
	_body.add_child(p)
	return inner


var _body: HBoxContainer


func _build() -> void:
	if on_changed.is_valid():
		on_changed.call()
	UiKit.clear(root)
	var page := UiKit.vbox(8)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	var head := UiKit.hbox(16)
	head.add_child(UiKit.label("Xưởng mặt nạ", 34, UiKit.COLOR_ACCENT, false))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var back := UiKit.button("Đóng xưởng" if mode == "main" else "Hủy", Vector2(240, 56))
	back.name = "CloseWorkshop" if mode == "main" else "CancelMode"
	back.pressed.connect(on_back if mode == "main" else func():
		mode = "main"
		pending = null
		message = ""
		_build()
	)
	head.add_child(back)
	page.add_child(head)
	if message != "":
		page.add_child(UiKit.label(message, 20, message_color))
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_body)
	if mode == "main":
		_blueprint_column()
		_work_column()
		_mask_column()
	else:
		_pick_unit()


# ---------- Cột 1: kho bản vẽ ----------
func _blueprint_column() -> void:
	var col := _column("Kho bản vẽ")
	if run.blueprint_wear.is_empty():
		col.add_child(UiKit.label("Chưa có bản vẽ. Nhặt ở phần thưởng, sự kiện hoặc Chợ đen.", 16, Color(0.7, 0.7, 0.78)))
		return
	if not run.blueprint_wear.has(selected_bp):
		selected_bp = str(run.blueprint_wear.keys()[0])
	for id: String in run.blueprint_wear.keys():
		var p := UiKit.panel(UiKit.COLOR_ACCENT.darkened(0.55) if id == selected_bp else Color(0.1, 0.1, 0.14), 6)
		var row := UiKit.hbox(8)
		row.add_child(_icon(id, Vector2(48, 50)))
		var t := UiKit.label("%s\nMòn %d%%" % [catalog.display_name(id), int(run.blueprint_wear[id])], 17)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		var b := _small_button("Chọn", "SelectBp_" + id, 100)
		b.pressed.connect(func():
			selected_bp = id
			message = ""
			_build()
		)
		row.add_child(b)
		p.add_child(row)
		col.add_child(p)


# ---------- Cột 2: chế và sửa ----------
func _work_column() -> void:
	var col := _column("Chế và sửa")
	if selected_bp == "" or not run.blueprint_wear.has(selected_bp):
		col.add_child(UiKit.label("Chọn một bản vẽ ở cột bên trái.", 16, Color(0.7, 0.7, 0.78)))
	else:
		var id := selected_bp
		var wear: int = run.blueprint_wear[id]
		var ch := MaskWorkshop.quality_chances(run, wear)
		col.add_child(_icon(id, Vector2(0, 150)))
		col.add_child(UiKit.label(catalog.display_name(id), 22, Color.WHITE))
		col.add_child(UiKit.label(str(catalog.masks[id].get("mo_ta", "")), 16))
		col.add_child(UiKit.label("Độ mòn %d%%" % wear, 16))
		for q in 3:
			col.add_child(UiKit.label("%s %d%%" % [Mask.QUALITY_NAMES[q], int(ch[q])], 16, Mask.color_of(q), false))
		if MaskWorkshop.may_break(run, id):
			col.add_child(UiKit.label("Có thể làm hỏng bản vẽ!", 16, UiKit.COLOR_BAD))
		var craft := _small_button("Chế (%d mực)" % MaskWorkshop.craft_cost(run), "Craft_" + id)
		craft.pressed.connect(func(): _craft(id))
		col.add_child(craft)
		var rep := _small_button("Sửa 10%", "Repair_" + id)
		rep.disabled = wear < 10
		rep.pressed.connect(func(): _report(MaskWorkshop.repair(run, id, 10), "Đã sửa 10%."))
		col.add_child(rep)
	col.add_child(HSeparator.new())
	var det := _small_button("Gỡ mặt nạ khỏi quân", "DetachMode")
	det.pressed.connect(func():
		mode = "detach"
		message = "Chọn quân cần gỡ mặt nạ (tốn %d mực)." % int(run.rules.masks["swap_cost"])
		_build()
	)
	col.add_child(det)


func _craft(id: String) -> void:
	var r := MaskWorkshop.craft(run, id)
	if r == MaskWorkshop.Result.OK:
		Sfx.play("craft")
		var m: Mask = run.mask_inventory.back()
		_report(r, "Chế được: %s." % mask_text(m), m.quality_color())
	else:
		_report(r, "")


# ---------- Cột 3: kho mặt nạ ----------
func _mask_column() -> void:
	var col := _column("Kho mặt nạ (%d/%d)" % [run.mask_inventory.size(), int(run.rules.masks["inventory_max"])])
	if run.mask_inventory.is_empty():
		col.add_child(UiKit.label("Chưa có mặt nạ. Chế từ bản vẽ.", 16, Color(0.7, 0.7, 0.78)))
	for i in run.mask_inventory.size():
		var m: Mask = run.mask_inventory[i]
		var p := UiKit.panel(Color(0.1, 0.1, 0.14), 6)
		var v := UiKit.vbox(4)
		var row := UiKit.hbox(8)
		row.add_child(_icon(m.id, Vector2(48, 50)))
		var t := UiKit.label(mask_text(m), 16, m.quality_color())
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		v.add_child(row)
		var btns := UiKit.hbox(6)
		var attach := _small_button("Gắn", "AttachMask_%d" % i)
		attach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		attach.pressed.connect(func():
			pending = m
			mode = "attach"
			message = "Chạm vào quân để gắn: %s." % catalog.display_name(m.id)
			_build()
		)
		var drop := _small_button("Bỏ đi", "DiscardMask_%d" % i)
		drop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		drop.pressed.connect(func():
			MaskWorkshop.discard(run, m)
			_report(MaskWorkshop.Result.OK, "Đã bỏ mặt nạ.")
		)
		btns.add_child(attach)
		btns.add_child(drop)
		v.add_child(btns)
		p.add_child(v)
		col.add_child(p)


# ---------- Chọn quân trên lưới (gắn hoặc gỡ) ----------
func _pick_unit() -> void:
	Formation.sync(run)
	var left := UiKit.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(left)
	var grid := GridContainer.new()
	grid.columns = FormationGrid.ROWS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for col in FormationGrid.COLS:
		for row in range(FormationGrid.ROWS - 1, -1, -1):
			var cell := Formation.cell_index(row, col)
			grid.add_child(_unit_cell(run.layout[cell]))
	left.add_child(UiKit.label("Trên lưới", 18, UiKit.COLOR_ACCENT, false))
	left.add_child(grid)
	left.add_child(UiKit.label("Hàng chờ", 18, Color.WHITE, false))
	var bench := HBoxContainer.new()
	bench.add_theme_constant_override("separation", 6)
	var bu := Formation.bench_units(run)
	for i in run.rules.bench_size:
		bench.add_child(_unit_cell(bu[i] if i < bu.size() else null))
	left.add_child(bench)


func _unit_cell(u: BattleUnit) -> Control:
	var c := UnitCell.new()
	var highlight := u != null and ((mode == "attach" and u.mask == null) or (mode == "detach" and u.mask != null))
	c.setup(u, highlight, "")
	if u != null:
		var idx := run.roster.find(u)
		c.name = ("AttachUnit_%d" if mode == "attach" else "DetachUnit_%d") % idx
		c.on_tap = func(): _tap_unit(u)
	return c


func _tap_unit(u: BattleUnit) -> void:
	if mode == "attach":
		if u.mask != null:
			message = "%s đã đeo mặt nạ. Hãy gỡ mặt nạ cũ trước." % u.data.ten
			_build()
			return
		var m := pending
		var r := MaskWorkshop.attach(run, m, u)
		if r == MaskWorkshop.Result.OK:
			Sfx.play("attach")
		mode = "main"
		pending = null
		_report(r, "Đã gắn mặt nạ lên %s." % u.data.ten)
	else:
		if u.mask == null:
			message = "%s chưa đeo mặt nạ." % u.data.ten
			_build()
			return
		var r := MaskWorkshop.detach(run, u)
		mode = "main"
		_report(r, "Đã gỡ mặt nạ của %s về kho." % u.data.ten)
