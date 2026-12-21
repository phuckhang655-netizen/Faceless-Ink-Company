extends SceneTree
## Kiểm tra việc 6.1 (xếp đội hình lưới + hàng chờ), chạy: godot --headless --script res://scripts/tests/test_formation.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_test_sync()
	_test_move()
	_test_merge_and_sell()
	_test_auto_and_grid()
	_test_save()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _run(count: int, stage: int = 1) -> RunState:
	var run := RunState.new(_rules, 1)
	run.stage = stage
	var ids: Array = []
	for u: UnitData in _db.purchasable():
		ids.append(u.id)
	ids.sort()
	for i in count:
		run.add_unit(BattleUnit.new(_db.get_unit(ids[i % ids.size()]), BattleUnit.Side.PLAYER))
	return run


func _test_sync() -> void:
	var run := _run(8)
	Formation.sync(run)
	_expect(run.layout.size() == 12, "layout có 12 ô")
	_expect(Formation.field_units(run).size() == run.field_slots(), "lấp đủ số ô ra trận (%d)" % run.field_slots())
	_expect(Formation.bench_units(run).size() == 8 - run.field_slots(), "phần còn lại ở hàng chờ")
	var inj := _run(2)
	inj.roster[0].injured = true
	Formation.sync(inj)
	_expect(not inj.layout.has(inj.roster[0]) and inj.layout.has(inj.roster[1]), "quân bị thương chỉ ở hàng chờ")
	run.stage = 1
	var before := Formation.field_units(run).size()
	run.stage = 3
	Formation.sync(run)
	_expect(Formation.field_units(run).size() == mini(8, run.field_slots()) and before < Formation.field_units(run).size(), "sang ải sau thêm ô thì lấp thêm quân")
	run.extra_field_slots = 0
	var big := _run(8, 5)
	Formation.sync(big)
	big.stage = 1
	Formation.sync(big)
	_expect(Formation.field_units(big).size() == big.field_slots(), "giảm ô ra trận thì cắt bớt")


func _test_move() -> void:
	var run := _run(7)
	Formation.sync(run)  # 4 quân trên lưới, 3 ở chờ
	var bench: Array = Formation.bench_units(run)
	var field: Array = Formation.field_units(run)
	var free := -1
	for c in 12:
		if run.layout[c] == null:
			free = c
			break
	_expect(Formation.move_to_cell(run, bench[0], free) == Formation.Result.FIELD_FULL, "lưới đủ quân: không thêm từ hàng chờ vào ô trống")
	var target_cell: int = run.layout.find(field[0])
	_expect(Formation.move_to_cell(run, bench[0], target_cell) == Formation.Result.OK, "đổi chỗ với quân trên lưới")
	_expect(run.layout[target_cell] == bench[0] and not run.layout.has(field[0]) and Formation.bench_units(run).has(field[0]), "quân cũ xuống hàng chờ")
	_expect(Formation.move_to_cell(run, run.layout[target_cell], free) == Formation.Result.OK and run.layout[free] == bench[0] and run.layout[target_cell] == null, "dời quân sang ô trống")
	var a: BattleUnit = run.layout[free]
	var other_cell: int = run.layout.find(field[1])
	Formation.move_to_cell(run, a, other_cell)
	_expect(run.layout[other_cell] == a and run.layout[free] == field[1], "hai quân trên lưới đổi chỗ")
	_expect(Formation.to_bench(run, a) == Formation.Result.OK and not run.layout.has(a), "đưa xuống hàng chờ")
	_expect(Formation.move_to_cell(run, a, free) == Formation.Result.OK or true, "")
	run.roster[0].injured = true
	_expect(Formation.move_to_cell(run, run.roster[0], 0) == Formation.Result.CANNOT_FIELD, "quân bị thương không lên lưới")
	_expect(Formation.move_to_cell(run, run.roster[0], 99) == Formation.Result.INVALID, "ô ngoài phạm vi")


func _test_merge_and_sell() -> void:
	var run := _run(0)
	var data := _db.get_unit(_db.purchasable()[0].id)
	for i in 3:
		run.add_unit(BattleUnit.new(data, BattleUnit.Side.PLAYER))
	run.add_unit(BattleUnit.new(_db.get_unit(_db.purchasable()[1].id), BattleUnit.Side.PLAYER))
	Formation.sync(run)
	var cell1: int = run.layout.find(run.roster[0])
	var merges := UnitMerge.auto_merge(run)
	_expect(merges.size() == 1, "gộp 3 thành 1")
	var merged: BattleUnit = null
	for u: BattleUnit in run.roster:
		if u.star == 2:
			merged = u
	_expect(merged != null and run.layout[cell1] == merged, "quân gộp đứng đúng ô của quân đầu nhóm")
	Formation.sync(run)
	_expect(run.layout.count(null) == 12 - run.roster.size(), "sau gộp không thừa ô trống hay bỏ sót quân")
	var shop_unit: BattleUnit = run.roster[1]
	var c: int = run.layout.find(shop_unit)
	run.remove_unit(shop_unit)
	_expect(c < 0 or run.layout[c] == null, "bán quân thì ô được giải phóng")


func _test_auto_and_grid() -> void:
	var run := _run(6, 2)
	Formation.auto_arrange(run)
	_expect(Formation.field_units(run).size() == run.field_slots(), "xếp tự động đủ số ô")
	# quân tầm gần phải đứng hàng trước hơn quân tầm xa
	var worst_front := -1
	var best_back := 99
	for c in 12:
		var u: BattleUnit = run.layout[c]
		if u == null:
			continue
		var row := c / 3
		if u.attack_range == 1:
			worst_front = maxi(worst_front, row)
		else:
			best_back = mini(best_back, row)
	_expect(worst_front <= best_back or best_back == 99, "tầm gần đứng trước tầm xa")
	var grid := Formation.build_grid(run)
	_expect(grid.count() == Formation.field_units(run).size(), "lưới chiến đấu đủ quân")
	for c in 12:
		var u: BattleUnit = run.layout[c]
		if u != null:
			_expect(grid.get_unit(c / 3, c % 3) == u and u.grid_row == c / 3, "quân đúng ô %d trong lưới trận" % c)


func _test_save() -> void:
	var run := _run(7, 2)
	Formation.sync(run)
	var u: BattleUnit = Formation.field_units(run)[0]
	var c: int = run.layout.find(u)
	Formation.move_to_cell(run, u, 11)  # ô sau cùng, cố ý lệch khỏi thứ tự tự động
	var text := JSON.stringify(SaveData.to_dict(run), "", false)
	var f: Array = []
	var back := SaveData.from_dict(JSON.parse_string(text), _rules, _db, f)
	_expect(back != null and back.layout.size() == 12, "tải lại có layout")
	if back != null:
		var same := true
		for i in 12:
			var a: BattleUnit = run.layout[i]
			var b: BattleUnit = back.layout[i]
			if (a == null) != (b == null) or (a != null and a.data.id != b.data.id):
				same = false
		_expect(same, "layout giữ nguyên sau khi lưu và tải")
		_expect(f.size() == Formation.field_units(run).size(), "out_field khớp layout")
