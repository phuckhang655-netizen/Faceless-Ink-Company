extends SceneTree
## Kiểm tra kế hoạch ván có lối rẽ (5 đến 10 lớp mỗi ải), chạy không cần màn hình:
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
	for sd in range(1, 40):
		var plan := RunPlan.generate(rules, sd * 977)
		var seen: Dictionary = {}
		for st in range(1, 6):
			var total := RunPlan.layer_count(rules, sd * 977, st)
			var lo := int(rules.stage(st)["layers_min"])
			var hi := int(rules.stage(st)["layers_max"])
			_check(total >= 5 and total <= 10 and total >= lo and total <= hi, "ải %d có %d lớp trong [%d, %d] (hạt %d)" % [st, total, lo, hi, sd])
			for layer in range(1, total + 1):
				var opts := plan.options(st, layer)
				_check(opts.size() == RunPlan.node_count(rules, sd * 977, st, layer), "số lối rẽ khớp node_count")
				if layer == 1:
					_check(opts.size() == 1 and opts[0].type == RoomSpec.Type.BATTLE, "lớp 1 là một trận thường")
				elif layer == total:
					_check(opts.size() == 1 and opts[0].type == RoomSpec.Type.BOSS and is_equal_approx(opts[0].wage_mult, 2.0), "lớp cuối là boss lương x2")
				else:
					_check(opts.size() >= 2 and opts.size() <= 3, "lớp giữa có 2 hoặc 3 lối rẽ")
					var kinds: Dictionary = {}
					for o: RoomSpec in opts:
						kinds[o.type] = true
						_check(o.type != RoomSpec.Type.BOSS, "lớp giữa không có boss")
					_check(kinds.size() == opts.size(), "các lối rẽ khác loại nhau")
					if layer == total - 1:
						_check(kinds.has(RoomSpec.Type.REST), "lớp trước boss có phòng nghỉ")
				for o: RoomSpec in opts:
					_check(o.stage == st and o.room == layer and o.layers == total, "thông tin ải/lớp của phòng")
					_check(o.index == RunState.index_of(st, layer, o.choice), "mã phòng khớp index_of")
					_check(not seen.has(o.index), "mã phòng duy nhất")
					seen[o.index] = true
					_check(o.seed == RunState.mix_seed(sd * 977, o.index), "hạt giống phòng trùng RunState")
					_check(o.stage_name == String(rules.stage(st)["name"]), "tên ải")
					_check(o.type != RoomSpec.Type.ELITE or is_equal_approx(o.wage_mult, 1.5), "tinh nhuệ lương x1.5")
					_check(o.has_battle() == (o.type in [RoomSpec.Type.BATTLE, RoomSpec.Type.ELITE, RoomSpec.Type.BOSS]), "has_battle khớp loại phòng")
		_check(plan.rooms.size() == seen.size(), "mọi phòng đều tra được")
	var plan2 := RunPlan.generate(rules, 5)
	_check(plan2.get_room(-1) == null and plan2.get_room(100000) == null, "mã ngoài phạm vi trả về null")


func _test_determinism(rules: RunRules) -> void:
	var a := RunPlan.generate(rules, 4242)
	var b := RunPlan.generate(rules, 4242)
	var same := a.rooms.size() == b.rooms.size()
	if same:
		for i in a.rooms.size():
			if a.rooms[i].type != b.rooms[i].type or a.rooms[i].seed != b.rooms[i].seed:
				same = false
	_check(same, "cùng hạt giống ván thì kế hoạch giống hệt")
	var differ := false
	for s in range(1, 30):
		var c := RunPlan.generate(rules, s)
		if c.rooms.size() != a.rooms.size():
			differ = true
	_check(differ, "hạt giống khác cho kế hoạch khác (số phòng)")


func _test_distribution(rules: RunRules) -> void:
	# Các lớp giữa: mọi loại phòng trong room_weights đều xuất hiện, trận thường nhiều nhất.
	var counts: Dictionary = {}
	var layer_hist := {}
	for s in 300:
		var plan := RunPlan.generate(rules, s * 31 + 7)
		for r: RoomSpec in plan.rooms:
			if r.room > 1 and r.room < r.layers:
				counts[r.type] = int(counts.get(r.type, 0)) + 1
		for st in range(1, 6):
			var n := RunPlan.layer_count(rules, s * 31 + 7, st)
			layer_hist[n] = true
	for k: String in rules.room_weights:
		_check(counts.has(RoomSpec.TYPE_BY_NAME[k]), "loại phòng %s có xuất hiện" % k)
	_check(counts[RoomSpec.Type.BATTLE] > counts[RoomSpec.Type.WATER_MACHINE], "trận thường nhiều hơn máy nước")
	_check(layer_hist.size() >= 5, "số lớp đa dạng (được %d giá trị)" % layer_hist.size())


func _test_boss_data(rules: RunRules) -> void:
	var plan := RunPlan.generate(rules, 5)
	for st in range(1, 6):
		var boss := TestSpecs.boss(plan, st)
		_check(boss.boss_name == String(rules.stage(st)["boss"]), "tên boss ải %d" % st)
		_check(boss.boss_rule == String(rules.stage(st)["boss_rule"]) and boss.boss_rule != "", "luật boss ải %d" % st)
		_check(plan.get_room_at(st, 1).boss_name == "", "phòng thường không có tên boss (ải %d)" % st)
	_check(TestSpecs.boss(plan, 1).boss_name == "Quản đốc Xưởng", "boss ải 1 là Quản đốc Xưởng")
	_check(TestSpecs.boss(plan, 5).boss_name == "Chủ tịch", "boss ải 5 là Chủ tịch")
