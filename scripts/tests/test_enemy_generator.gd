extends SceneTree
## Kiểm tra việc 2.9 (sinh quân địch theo ải), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_enemy_generator.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _config: BattleConfig


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	_test_counts()
	_test_power()
	_test_tiers()
	_test_determinism()
	_test_non_battle()
	_test_smoke_battles()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _release(units: Array) -> void:
	for u: BattleUnit in units:
		u.release_refs()


func _test_counts() -> void:
	var plan := RunPlan.generate(_rules, 3)
	var normal := [3, 4, 5, 6, 7]
	for st in range(1, 6):
		var n: BattleUnit = null
		var e := EnemyGenerator.generate(_rules, _db, plan.get_room_at(st, 1))
		_check(e.size() == normal[st - 1], "ải %d phòng thường: %d quân (được %d)" % [st, normal[st - 1], e.size()])
		var el := EnemyGenerator.generate(_rules, _db, TestSpecs.elite(plan, st, _rules))
		_check(el.size() == normal[st - 1] + 1, "ải %d tinh nhuệ thêm 1 quân" % st)
		var boss := EnemyGenerator.generate(_rules, _db, TestSpecs.boss(plan, st))
		_check(boss.size() == normal[st - 1] + 1, "ải %d boss: quân hộ tống thường + chính boss" % st)
		_check(boss[0].data.cap == 4 and boss[0].data.id == String(_rules.stage(st)["boss_unit"]), "ải %d: boss đứng đầu danh sách" % st)
		for u: BattleUnit in e + el + boss:
			_check(u.side == BattleUnit.Side.ENEMY and u.alive, "quân địch đúng phe và còn sống")
		_check(boss.size() <= 12, "không vượt 12 ô của lưới")
		_release(e + el + boss)


func _test_power() -> void:
	var plan := RunPlan.generate(_rules, 4)
	var power := [0.9, 1.1, 1.25, 1.3, 1.3]
	for st in range(1, 6):
		var enemies := EnemyGenerator.generate(_rules, _db, plan.get_room_at(st, 1))
		for u: BattleUnit in enemies:
			_check(absf(u.max_hp - u.data.mau * power[st - 1]) < 0.01, "ải %d: máu ×%.2f (%s)" % [st, power[st - 1], u.data.id])
			_check(absf(u.attack - u.data.sat_thuong * power[st - 1]) < 0.01, "ải %d: sát thương ×%.2f" % [st, power[st - 1]])
			_check(u.ink_value == u.data.gia, "vốn mực quân địch bằng giá gốc (không nhân hệ số)")
			_check(is_equal_approx(u.attack_speed, u.data.toc_danh) and is_equal_approx(u.armor, u.data.giap), "tốc đánh và giáp không đổi")
			_check(u.star == 1, "quân địch là ★1")
		_release(enemies)


func _test_tiers() -> void:
	# tỉ lệ từng cấp qua nhiều hạt giống phải xấp xỉ trọng số của ải
	var want := [[0.85, 0.15, 0.0], [0.50, 0.45, 0.05], [0.30, 0.58, 0.12], [0.15, 0.60, 0.25], [0.05, 0.55, 0.40]]
	for st in range(1, 6):
		var counts := [0, 0, 0]
		var total := 0
		for s in 200:
			var plan := RunPlan.generate(_rules, s * 7 + st)
			var enemies := EnemyGenerator.generate(_rules, _db, plan.get_room_at(st, 1))
			for u: BattleUnit in enemies:
				total += 1
				counts[u.data.cap - 1] += 1
			_release(enemies)
		for t in 3:
			var frac := float(counts[t]) / total
			_check(absf(frac - want[st - 1][t]) < 0.06, "ải %d: tỉ lệ cấp %d khoảng %.2f (được %.3f)" % [st, t + 1, want[st - 1][t], frac])
		if st == 1:
			_check(counts[2] == 0, "ải 1 không có quân cấp 3")
	# quân cấp 3 xuất hiện thật ở ải 5 và mang hệ số sức mạnh
	var plan5 := RunPlan.generate(_rules, 1)
	var found := false
	for s in 30:
		var e := EnemyGenerator.generate(_rules, _db, TestSpecs.boss(RunPlan.generate(_rules, s), 5))
		for u: BattleUnit in e:
			if u.data.cap == 3:
				found = true
				_check(absf(u.max_hp - u.data.mau * 1.3) < 0.01, "quân cấp 3 ở ải 5 nhân máu ×1.3")
				_check(u.ink_value == u.data.gia, "quân cấp 3 có vốn bằng giá gốc")
		_release(e)
	_check(found, "ải 5 có quân cấp 3")


func _test_determinism() -> void:
	var plan := RunPlan.generate(_rules, 9)
	var spec := TestSpecs.elite(plan, 3, _rules)
	var a := EnemyGenerator.generate(_rules, _db, spec)
	var b := EnemyGenerator.generate(_rules, _db, spec)
	var ids_a: Array = []
	var ids_b: Array = []
	for u: BattleUnit in a:
		ids_a.append(u.data.id)
	for u: BattleUnit in b:
		ids_b.append(u.data.id)
	_check(ids_a == ids_b, "cùng phòng thì cùng đội địch")
	var plan2 := RunPlan.generate(_rules, 10)
	var c := EnemyGenerator.generate(_rules, _db, TestSpecs.elite(plan2, 3, _rules))
	var ids_c: Array = []
	for u: BattleUnit in c:
		ids_c.append(u.data.id)
	var differ := ids_a != ids_c
	if not differ:
		for s in range(11, 20):
			var d := EnemyGenerator.generate(_rules, _db, RunPlan.generate(_rules, s).get_room_at(3, 2))
			var ids_d: Array = []
			for u: BattleUnit in d:
				ids_d.append(u.data.id)
			_release(d)
			if ids_d != ids_a:
				differ = true
	_check(differ, "ván khác thì đội địch khác")
	_release(a + b + c)


func _test_non_battle() -> void:
	var plan := RunPlan.generate(_rules, 5)
	var found := false
	for r: RoomSpec in plan.rooms:
		if not r.has_battle():
			found = true
			_check(EnemyGenerator.generate(_rules, _db, r).is_empty(), "phòng không có trận thì không sinh quân")
	_check(found, "kế hoạch có phòng không có trận để kiểm")


func _test_smoke_battles() -> void:
	# Đội mua bằng mực khởi đầu (khoảng 5 quân rẻ) đánh phòng 1 ải 1; chỉ kiểm trận chạy được và kết thúc.
	var finished := 0
	var wins := 0
	var n := 20
	for s in n:
		var run := RunState.new(_rules, s + 100)
		var plan := RunPlan.generate(_rules, s + 100)
		var shop := Shop.new(run, _db, 0)
		shop.offers = ["thu_ky_phap_che", "ke_toan_vien", "nhan_vien_marketing", "bao_ve_ca_dem", ""]
		for i in 4:
			shop.buy(i)
		var spec := plan.get_room_at(1, 1)
		var flow := RoomFlow.new(run, spec, _config)
		flow.set_field(run.roster)
		flow.start_battle(EnemyGenerator.generate(_rules, _db, spec))
		flow.run_battle_to_end()
		if flow.state == RoomFlow.State.SETTLEMENT:
			finished += 1
		if flow.player_won():
			wins += 1
		flow.release()
		run.release()
	_check(finished == n, "mọi trận thử đều kết thúc")
	print("  (tham khảo) đội 4 quân cấp 1 (110 mực) thắng phòng 1 ải 1: %d/%d" % [wins, n])
