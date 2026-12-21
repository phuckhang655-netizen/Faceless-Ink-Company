class_name PrepScreen
extends Control
## Màn chuẩn bị: lưới 4×3, hàng chờ, cửa hàng, thông tin quân, hiệp lực (mục 20 GDD).
## Lưới vẽ hàng sau bên trái, hàng trước bên phải (hướng về phía kẻ địch). Ô số = hàng * 3 + cột.

var model: PrepModel
var on_start: Callable = Callable()


func setup(p_model: PrepModel, p_on_start: Callable) -> void:
	model = p_model
	on_start = p_on_start
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	UiKit.clear(self)
	var run := model.run
	var main := UiKit.hbox(20)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(main)
	# ---- Cột trái: lưới và hàng chờ ----
	var left := UiKit.vbox(10)
	main.add_child(left)
	left.add_child(UiKit.label("Đội hình: %d/%d quân ra trận" % [model.field_units().size(), run.field_slots()], 24, UiKit.COLOR_ACCENT))
	left.add_child(UiKit.label("← hàng sau          hàng trước (đối đầu kẻ địch) →", 18, Color(0.7, 0.7, 0.78), false))
	var grid := GridContainer.new()
	grid.columns = FormationGrid.ROWS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for col in FormationGrid.COLS:
		for row in range(FormationGrid.ROWS - 1, -1, -1):
			var cell := Formation.cell_index(row, col)
			var c := UnitCell.new()
			var u: BattleUnit = run.layout[cell]
			c.setup(u, u != null and u == model.selected, "")
			c.name = "Cell_%d" % cell
			c.on_tap = func():
				model.tap_cell(cell)
				_build()
			c.on_drop = func(d: BattleUnit):
				model.drop_on_cell(d, cell)
				_build()
			grid.add_child(c)
	left.add_child(grid)
	left.add_child(UiKit.label("Hàng chờ (%d/%d)" % [model.bench_units().size(), run.rules.bench_size], 22))
	var bench := HBoxContainer.new()
	bench.add_theme_constant_override("separation", 8)
	var bench_units := model.bench_units()
	for i in run.rules.bench_size:
		var u: BattleUnit = bench_units[i] if i < bench_units.size() else null
		var c := UnitCell.new()
		c.setup(u, u != null and u == model.selected, "trống")
		c.name = "Bench_%d" % i
		c.on_tap = func():
			model.tap_bench(u)
			_build()
		c.on_drop = func(d: BattleUnit):
			model.drop_on_bench(d)
			_build()
		bench.add_child(c)
	left.add_child(bench)
	# ---- Cột phải: cửa hàng, thông tin, hiệp lực ----
	var outer := UiKit.vbox(10)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var right := UiKit.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(right)
	if model.message != "":
		right.add_child(UiKit.label(model.message, 20, UiKit.COLOR_ACCENT))
	if model.selected != null:
		var info := UiKit.panel()
		var iv := UiKit.vbox(8)
		iv.add_child(UiKit.label(model.unit_text(model.selected), 18))
		var row := UiKit.hbox(10)
		var move := UiKit.button("Xuống hàng chờ" if run.layout.has(model.selected) else "Lên lưới", Vector2(0, 56))
		move.name = "ToggleSelected"
		move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		move.pressed.connect(func():
			model.toggle_selected()
			_build()
		)
		var sell := UiKit.button("Bán", Vector2(0, 56))
		sell.name = "SellSelected"
		sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell.pressed.connect(func():
			model.sell_selected()
			_build()
		)
		row.add_child(move)
		row.add_child(sell)
		iv.add_child(row)
		info.add_child(iv)
		right.add_child(info)
	else:
		right.add_child(UiKit.label("Chạm một quân để xem thông tin. Kéo thả để đổi chỗ.", 18, Color(0.7, 0.7, 0.78)))
	right.add_child(UiKit.label("Cửa hàng", 24, UiKit.COLOR_ACCENT))
	for slot in model.shop.offers.size():
		right.add_child(_shop_row(slot))
	var syn := model.synergy_lines()
	if not syn.is_empty():
		right.add_child(UiKit.label("Hiệp lực", 22, UiKit.COLOR_ACCENT))
		for s: Dictionary in syn:
			right.add_child(UiKit.label(("✔ " if s["active"] else "… ") + str(s["text"]), 18, Color.WHITE if s["active"] else Color(0.7, 0.7, 0.78)))
	var actions := UiKit.hbox(10)
	var auto := UiKit.button("Xếp tự động", Vector2(0, 64))
	auto.name = "AutoArrange"
	auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto.pressed.connect(func():
		model.auto_arrange()
		_build()
	)
	var start := UiKit.button("Bắt đầu trận", Vector2(0, 64))
	start.name = "StartBattle"
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.disabled = not model.can_start()
	start.pressed.connect(func():
		if model.can_start() and on_start.is_valid():
			on_start.call()
	)
	actions.add_child(auto)
	actions.add_child(start)
	outer.add_child(actions)


func _shop_row(slot: int) -> Control:
	var id: String = str(model.shop.offers[slot])
	var p := UiKit.panel(UiKit.COLOR_PANEL, 10)
	var row := UiKit.hbox(10)
	if id == "":
		row.add_child(UiKit.label("(đã mua)", 20, Color(0.5, 0.5, 0.58), false))
	else:
		var d := model.db.get_unit(id)
		var txt := UiKit.label("%s\n%s, %s" % [d.ten, d.phong_ban, d.vai_tro], 20)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
		var price := model.shop.price(slot)
		var b := UiKit.button("Mua %d" % price, Vector2(150, 56))
		b.name = "Buy_%d" % slot
		b.disabled = price > model.run.ink
		b.pressed.connect(func():
			model.buy(slot)
			_build()
		)
		row.add_child(b)
	p.add_child(row)
	return p
