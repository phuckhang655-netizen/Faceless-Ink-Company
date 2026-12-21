extends SceneTree
## Kiểm tra việc 6.2 (màn chuẩn bị: cửa hàng + xếp đội hình), chạy: godot --headless --script res://scripts/tests/test_prep.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _cat: MaskCatalog


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_cat = MaskCatalog.load_from_file()
	_test_model()
	_test_screen()
	_test_resume_shop()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _model(ink: int = 1000, stage: int = 1) -> PrepModel:
	var run := RunState.new(_rules, 5)
	run.ink = ink
	run.stage = stage
	var shop := Shop.new(run, _db, 0)
	return PrepModel.new(run, _db, shop, SynergyTable.load_from_file())


func _test_model() -> void:
	var m := _model()
	_expect(not m.can_start(), "chưa có quân thì chưa bắt đầu được")
	var ink0 := m.run.ink
	var price := m.shop.price(0)
	_expect(m.buy(0) and m.run.ink == ink0 - price, "mua trừ đúng mực")
	_expect(m.field_units().size() == 1 and m.can_start(), "quân mới lên lưới ngay")
	_expect(not m.buy(0) and m.message.contains("hết"), "ô đã mua báo hết")
	for i in range(1, 5):
		m.buy(i)
	_expect(m.field_units().size() == m.run.field_slots() and m.bench_units().size() == m.run.roster.size() - m.run.field_slots(), "đủ ô ra trận thì quân sau xuống hàng chờ")
	var poor := _model(1)
	_expect(not poor.buy(0) and poor.message == "Không đủ mực.", "không đủ mực")
	# chọn, dời, đổi chỗ
	var u: BattleUnit = m.field_units()[0]
	m.tap_cell(m.run.layout.find(u))
	_expect(m.selected == u, "chạm quân để chọn")
	m.tap_cell(m.run.layout.find(u))
	_expect(m.selected == null, "chạm lần nữa để bỏ chọn")
	m.select(u)
	var free := -1
	for c in 12:
		if m.run.layout[c] == null:
			free = c
			break
	m.tap_cell(free)
	_expect(m.run.layout[free] == u, "chạm ô trống để dời quân đang chọn")
	m.tap_bench()
	_expect(not m.run.layout.has(u), "chạm hàng chờ để đưa xuống")
	var b: BattleUnit = m.bench_units()[0]
	m.toggle_selected()
	m.select(b)
	m.toggle_selected()
	_expect(m.message.contains("đủ") or m.run.layout.has(b), "lên lưới khi đã đủ: báo lý do hoặc lên được")
	var occupied: int = m.run.layout.find(m.field_units()[1])
	m.drop_on_cell(b, occupied)
	_expect(m.run.layout[occupied] == b, "kéo thả đổi chỗ")
	m.drop_on_bench(b)
	_expect(not m.run.layout.has(b), "kéo thả xuống hàng chờ")
	# bán
	m.select(b)
	var ink1 := m.run.ink
	var v := m.shop.sell_value(b)
	_expect(m.sell_selected() and m.run.ink == ink1 + v and not m.run.roster.has(b) and m.selected == null, "bán trả mực và bỏ khỏi đội hình")
	_expect(not m.sell_selected(), "chưa chọn thì không bán")
	m.auto_arrange()
	_expect(m.field_units().size() == m.run.field_slots(), "xếp tự động đủ quân")
	_expect(m.unit_text(m.field_units()[0]).contains("Vốn mực"), "có văn bản thông tin quân")


func _test_screen() -> void:
	var m := _model()
	var started := [false]
	var scr := PrepScreen.new()
	get_root().add_child(scr)
	scr.setup(m, func(): started[0] = true)
	_expect(scr.find_child("Cell_0", true, false) != null and scr.find_child("Cell_11", true, false) != null, "lưới đủ 12 ô")
	_expect(scr.find_child("Bench_4", true, false) != null and scr.find_child("Bench_5", true, false) == null, "hàng chờ 5 ô")
	_expect(scr.find_child("StartBattle", true, false).disabled, "chưa có quân: nút bắt đầu bị khóa")
	scr.find_child("Buy_0", true, false).pressed.emit()
	_expect(m.run.roster.size() == 1, "bấm Mua trên giao diện")
	_expect(not scr.find_child("StartBattle", true, false).disabled, "có quân: mở nút bắt đầu")
	var cell: UnitCell = null
	for c in 12:
		var n: UnitCell = scr.find_child("Cell_%d" % c, true, false)
		if n.unit != null:
			cell = n
	cell.tap()
	_expect(m.selected != null and scr.find_child("SellSelected", true, false) != null, "chạm ô hiện thông tin và nút Bán")
	scr.find_child("ToggleSelected", true, false).pressed.emit()
	_expect(m.bench_units().size() == 1, "nút Xuống hàng chờ")
	scr.find_child("StartBattle", true, false).pressed.emit()
	_expect(not started[0], "lưới trống thì Bắt đầu không chạy")
	scr.find_child("AutoArrange", true, false).pressed.emit()
	scr.find_child("StartBattle", true, false).pressed.emit()
	_expect(started[0], "bấm Bắt đầu trận gọi callback")
	# hiệp lực hiện trên giao diện
	var m2 := _model(5000, 5)
	var ke_toan := _db.get_unit("ke_toan_vien")
	for i in 2:
		m2.run.add_unit(BattleUnit.new(ke_toan, BattleUnit.Side.PLAYER))
	Formation.sync(m2.run)
	var lines := m2.synergy_lines()
	var found := false
	for l: Dictionary in lines:
		if str(l["text"]).begins_with("Kế toán 2") and l["active"]:
			found = true
	_expect(found, "2 Kế toán trên lưới kích hoạt hiệp lực")
	scr.queue_free()


func _test_resume_shop() -> void:
	var store := SaveManager.new("user://prep_run.json", "user://prep_res.json")
	store.clear_run()
	var f := GameFlow.new(_rules, _db, _cat, store)
	f.new_game("21")
	f.sign_contract(f.contract_offers()[0])
	f.enter_room()
	f.prep.buy(1)
	var offers_after: Array = f.shop.offers.duplicate()
	var ink_after := f.run.ink
	f.checkpoint()
	var g := GameFlow.new(_rules, _db, _cat, store)
	_expect(g.continue_game() and g.screen == GameFlow.Screen.PATH, "tiếp tục về đường đi")
	g.enter_room()
	_expect(g.shop.offers == offers_after and g.run.ink == ink_after, "vào lại phòng: ô đã mua vẫn hết hàng, không refresh")
	_expect(g.prep.field_units().size() == 1, "đội hình đã xếp được giữ")
	g.finish_room(true)
	_expect(g.shop == null and g.prep == null, "xong phòng dọn cửa hàng")
	store.clear_run()
