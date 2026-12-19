extends SceneTree
## Kiểm tra việc 2.2 (sinh 25 phòng), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_run_plan.gd

var _failures := 0
var _checks := 0


func _init() -> void:
	var rules := RunRules.load_from_file()
	_test_structure(rules)
	_test_determinism(rules)
	_test_distribution(rules)
	_test_boss_data(rules)
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _test_structure(rules: RunRules) -> void:
	var plan := RunPlan.generate(rules, 99)
	_check(plan.rooms.size() == 25, "có 25 phòng")
	for i in 25:
		var r: RoomSpec = plan.get_room(i)
		_check(r.index == i, "chỉ số phòng %d" % i)
		_check(r.stage == i / 5 + 1 and r.room == i % 5 + 1, "ải và phòng của chỉ số %d" % i)
		_check(r.stage_name == String(rules.stage(r.stage)["name"]), "tên ải của phòng %d" % i)
		_check(r.seed == RunState.mix_seed(99, i), "hạt giống phòng %d trùng RunState" % i)
		match r.room:
			1:
				_check(r.type == RoomSpec.Type.BATTLE and is_equal_approx(r.wage_mult, 1.0), "phòng 1 là trận thường (chỉ số %d)" % i)
			2:
				_check(r.type == RoomSpec.Type.ELITE and is_equal_approx(r.wage_mult, 1.5), "phòng 2 là tinh nhuệ lương ×1.5 (chỉ số %d)" % i)
			3:
				_check(r.type in [RoomSpec.Type.WATER_MACHINE, RoomSpec.Type.EVENT, RoomSpec.Type.SPECIAL_SHOP], "phòng 3 thuộc 3 loại đặc biệt (chỉ số %d)" % i)
				_check(not r.has_battle(), "phòng 3 không có trận (chỉ số %d)" % i)
			4:
				_check(r.type in [RoomSpec.Type.BATTLE, RoomSpec.Type.REST], "phòng 4 là trận thường hoặc phòng nghỉ (chỉ số %d)" % i)
				_check(is_equal_approx(r.wage_mult, 1.0), "phòng 4 lương ×1 (chỉ số %d)" % i)
			5:
				_check(r.type == RoomSpec.Type.BOSS and is_equal_approx(r.wage_mult, 2.0), "phòng 5 là boss lương ×2 (chỉ số %d)" % i)
		_check(r.has_battle() == (r.type in [RoomSpec.Type.BATTLE, RoomSpec.Type.ELITE, RoomSpec.Type.BOSS]), "has_battle khớp loại phòng %d" % i)
		_check(r.label() != "", "phòng %d có nhãn" % i)
	_check(plan.get_room(-1) == null and plan.get_room(25) == null, "chỉ số ngoài phạm vi trả về null")
	_check(plan.get_room_at(3, 2) == plan.get_room(11), "get_room_at(ải 3, phòng 2) là chỉ số 11")


func _test_determinism(rules: RunRules) -> void:
	var a := RunPlan.generate(rules, 4242)
	var b := RunPlan.generate(rules, 4242)
	var same := true
	for i in 25:
		if a.rooms[i].type != b.rooms[i].type or a.rooms[i].seed != b.rooms[i].seed:
			same = false
	_check(same, "cùng hạt giống ván thì kế hoạch giống hệt")
	var differ := false
	for s in range(1, 30):
		var c := RunPlan.generate(rules, s)
		for i in 25:
			if c.rooms[i].type != a.rooms[i].type:
				differ = true
	_check(differ, "hạt giống khác cho kế hoạch khác")


func _test_distribution(rules: RunRules) -> void:
	# Lấy nhiều hạt giống, đếm loại phòng 3 và phòng 4 rồi so với trọng số.
	var n := 2000
	var c3 := {RoomSpec.Type.WATER_MACHINE: 0, RoomSpec.Type.EVENT: 0, RoomSpec.Type.SPECIAL_SHOP: 0}
	var c4 := {RoomSpec.Type.BATTLE: 0, RoomSpec.Type.REST: 0}
	for s in n:
		var plan := RunPlan.generate(rules, s * 31 + 7)
		for st in range(1, 6):
			c3[plan.get_room_at(st, 3).type] += 1
			c4[plan.get_room_at(st, 4).type] += 1
	var total := float(n * 5)
	_check(absf(c3[RoomSpec.Type.WATER_MACHINE] / total - 0.35) < 0.02, "máy nước khoảng 35%% (được %.3f)" % (c3[RoomSpec.Type.WATER_MACHINE] / total))
	_check(absf(c3[RoomSpec.Type.EVENT] / total - 0.40) < 0.02, "sự kiện khoảng 40%% (được %.3f)" % (c3[RoomSpec.Type.EVENT] / total))
	_check(absf(c3[RoomSpec.Type.SPECIAL_SHOP] / total - 0.25) < 0.02, "cửa hàng đặc biệt khoảng 25%% (được %.3f)" % (c3[RoomSpec.Type.SPECIAL_SHOP] / total))
	_check(absf(c4[RoomSpec.Type.BATTLE] / total - 0.50) < 0.02, "trận thường ở phòng 4 khoảng 50%% (được %.3f)" % (c4[RoomSpec.Type.BATTLE] / total))
	_check(absf(c4[RoomSpec.Type.REST] / total - 0.50) < 0.02, "phòng nghỉ khoảng 50%% (được %.3f)" % (c4[RoomSpec.Type.REST] / total))


func _test_boss_data(rules: RunRules) -> void:
	var plan := RunPlan.generate(rules, 5)
	for st in range(1, 6):
		var boss := plan.get_room_at(st, 5)
		_check(boss.boss_name == String(rules.stage(st)["boss"]), "tên boss ải %d" % st)
		_check(boss.boss_rule == String(rules.stage(st)["boss_rule"]) and boss.boss_rule != "", "luật boss ải %d" % st)
		_check(plan.get_room_at(st, 1).boss_name == "", "phòng thường không có tên boss (ải %d)" % st)
	_check(plan.get_room_at(1, 5).boss_name == "Quản đốc Xưởng", "boss ải 1 là Quản đốc Xưởng")
	_check(plan.get_room_at(5, 5).boss_name == "Chủ tịch", "boss ải 5 là Chủ tịch")
