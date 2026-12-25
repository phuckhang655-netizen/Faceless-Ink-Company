class_name PrepScreen
extends Control
## Màn chuẩn bị: lưới 4×3, hàng chờ, cửa hàng, thông tin quân, hiệp lực (mục 20 GDD).
## Lưới vẽ hàng sau bên trái, hàng trước bên phải (hướng về phía kẻ địch). Ô số = hàng * 3 + cột.

var model: PrepModel
var on_start: Callable = Callable()
var on_changed: Callable = Callable()   # gọi mỗi lần dựng lại (để thanh trên cập nhật mực)


func setup(p_model: PrepModel, p_on_start: Callable) -> void:
	model = p_model
	on_start = p_on_start
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	UiKit.clear(self)
	if on_changed.is_valid():
		on_changed.call()
	var run := model.run
	var page := UiKit.vbox(8)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page)
	var main := UiKit.hbox(16)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(main)
	# ---- Cột trái: lưới và hàng chờ ----
	var left := UiKit.vbox(6)
	main.add_child(left)
	left.add_child(UiKit.label("Đội hình %d/%d ra trận  (trái: hàng sau, phải: hàng trước)" % [model.field_units().size(), run.field_slots()], 18, UiKit.COLOR_ACCENT, false))
	var grid := GridContainer.new()
	grid.columns = FormationGrid.ROWS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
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
	left.add_child(UiKit.label("Hàng chờ %d/%d" % [model.bench_units().size(), run.rules.bench_size], 18, Color.WHITE, false))
	var bench := HBoxContainer.new()
	bench.add_theme_constant_override("separation", 6)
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
	# ---- Cột phải: thông tin quân, hiệp lực, nút hành động ----
	var outer := UiKit.vbox(8)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	SwipeScroll.attach(scroll)
	outer.add_child(scroll)
	var right := UiKit.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(right)
	if model.message != "":
		right.add_child(UiKit.label(model.message, 18, UiKit.COLOR_ACCENT))
	if model.selected != null:
		var info := UiKit.panel(UiKit.COLOR_PANEL, 10)
		var iv := UiKit.vbox(6)
		iv.add_child(UiKit.label(model.unit_text(model.selected), 16))
		var row := UiKit.hbox(8)
		var move := UiKit.button("Xuống hàng chờ" if run.layout.has(model.selected) else "Lên lưới", Vector2(0, 48))
		move.name = "ToggleSelected"
		move.add_theme_font_size_override("font_size", 20)
		move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		move.pressed.connect(func():
			model.toggle_selected()
			_build()
		)
		var sell := UiKit.button("Bán", Vector2(0, 48))
		sell.name = "SellSelected"
		sell.add_theme_font_size_override("font_size", 20)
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
		right.add_child(UiKit.label("Chạm một quân để xem thông tin. Kéo thả để đổi chỗ.", 16, Color(0.7, 0.7, 0.78)))
	var syn := model.synergy_lines()
	if not syn.is_empty():
		right.add_child(UiKit.label("Hiệp lực", 18, UiKit.COLOR_ACCENT, false))
		for s: Dictionary in syn:
			right.add_child(UiKit.label(("✔ " if s["active"] else "… ") + str(s["text"]), 16, Color.WHITE if s["active"] else Color(0.7, 0.7, 0.78)))
	var actions := UiKit.hbox(8)
	var auto := UiKit.button("Xếp tự động", Vector2(0, 56))
	auto.name = "AutoArrange"
	auto.add_theme_font_size_override("font_size", 22)
	auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto.pressed.connect(func():
		model.auto_arrange()
		_build()
	)
	var start := UiKit.primary(UiKit.button("Bắt đầu trận", Vector2(0, 56)))
	start.name = "StartBattle"
	start.add_theme_font_size_override("font_size", 22)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.disabled = not model.can_start()
	start.pressed.connect(func():
		if model.can_start() and on_start.is_valid():
			on_start.call()
	)
	actions.add_child(auto)
	actions.add_child(start)
	outer.add_child(actions)
	# ---- Dải cửa hàng ở dưới, đủ chỗ cho cả chỉ số ----
	page.add_child(UiKit.label("Cửa hàng", 18, UiKit.COLOR_ACCENT, false))
	var shop := UiKit.hbox(6)
	for slot in model.shop.offers.size():
		shop.add_child(_shop_card(slot))
	shop.add_child(_reroll_card())
	page.add_child(shop)


func _shop_card(slot: int) -> Control:
	var id: String = str(model.shop.offers[slot])
	var p := UiKit.panel(UiKit.COLOR_PANEL, 8)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 138)
	var col := UiKit.vbox(4)
	if id == "":
		col.add_child(UiKit.label("(đã mua)", 18, Color(0.5, 0.5, 0.58), false))
	else:
		var d := model.db.get_unit(id)
		col.add_child(UiKit.label(d.ten, 18, Color.WHITE, false))
		col.add_child(UiKit.label("%s, %s" % [d.phong_ban, d.vai_tro], 14, Color(0.7, 0.7, 0.78), false))
		col.add_child(UiKit.label("Máu %d  Dame %d\nTốc %.1f  Tầm %d  Giáp %d%%" % [roundi(d.mau), roundi(d.sat_thuong), d.toc_danh, d.tam_danh, roundi(d.giap * 100.0)], 14, Color.WHITE, false))
		var price := model.shop.price(slot)
		var b := UiKit.button("Mua %d" % price, Vector2(0, 44))
		b.add_theme_font_size_override("font_size", 20)
		b.name = "Buy_%d" % slot
		b.disabled = price > model.run.ink
		b.pressed.connect(func():
			model.buy(slot)
			_build()
		)
		col.add_child(b)
	p.add_child(col)
	return p


func _reroll_card() -> Control:
	var p := UiKit.panel(UiKit.COLOR_PANEL, 8)
	p.custom_minimum_size = Vector2(150, 150)
	var col := UiKit.vbox(6)
	col.add_child(UiKit.label("Hàng mới", 18, Color.WHITE, false))
	var cost := model.shop.reroll_cost()
	var b := UiKit.button("Làm mới\n%d mực" % cost, Vector2(0, 80))
	b.add_theme_font_size_override("font_size", 18)
	b.name = "Reroll"
	b.disabled = cost > model.run.ink
	b.pressed.connect(func():
		model.reroll()
		_build()
	)
	col.add_child(b)
	p.add_child(col)
	return p
