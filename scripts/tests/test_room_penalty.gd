extends SceneTree
## Kiểm tra việc 2.5 (thua trận mất máu và mực), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_room_penalty.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _config: BattleConfig
var _plan: RunPlan


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	_plan = RunPlan.generate(_rules, 31)
	_test_hp_loss()
	_test_win_no_penalty()
	_test_ink_loss_rules()
	_test_determinism()
	_test_run_over()
	_test_through_flow()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _unit(id: String, side: int) -> BattleUnit:
	return BattleUnit.new(_db.get_unit(id), side)


func _result(winner: int, enemy_survivors: int) -> BattleRunner.BattleResult:
	var r := BattleRunner.BattleResult.new()
	r.winner = winner
	for i in enemy_survivors:
		r.enemy_survivors.append(_unit("luat_su", BattleUnit.Side.ENEMY))
	return r


func _test_hp_loss() -> void:
	var base := [8, 10, 12, 15, 18]
	for st in range(1, 6):
		for survivors in [0, 1, 3, 4]:
			var run := RunState.new(_rules, 1)
			var rep := RoomPenalty.apply(run, _plan.get_room_at(st, 1), _result(BattleUnit.Side.ENEMY, survivors))
			var expect: int = base[st - 1] + 2 * survivors
			_check(rep.applied and rep.hp_lost == expect, "ải %d, %d địch sống: mất %d máu (được %d)" % [st, survivors, expect, rep.hp_lost])
			_check(run.hp == 100 - expect and rep.hp_before == 100 and rep.hp_after == run.hp, "máu còn lại ải %d, %d địch sống" % [st, survivors])
			_check(RoomPenalty.hp_loss_amount(_rules, st, survivors) == expect, "hp_loss_amount khớp (ải %d)" % st)
	var run2 := RunState.new(_rules, 1)
	var draw := RoomPenalty.apply(run2, _plan.get_room_at(1, 1), _result(BattleRunner.DRAW, 2))
	_check(draw.applied and draw.hp_lost == 12, "hòa cũng bị phạt như thua (8 + 2×2)")


func _test_win_no_penalty() -> void:
	var run := RunState.new(_rules, 1)
	var rep := RoomPenalty.apply(run, _plan.get_room_at(3, 2), _result(BattleUnit.Side.PLAYER, 0))
	_check(not rep.applied and rep.hp_lost == 0 and rep.ink_lost == 0 and not rep.ink_loss_triggered, "thắng thì không phạt")
	_check(run.hp == 100 and run.ink == 150, "thắng thì máu và ví giữ nguyên")


func _test_ink_loss_rules() -> void:
	var chance := [0.20, 0.30, 0.40, 0.50, 0.60]
	var cap := [0.15, 0.20, 0.25, 0.30, 0.30]
	for st in range(1, 6):
		var n := 3000
		var hits := 0
		var ratio_sum := 0.0
		var ok_bounds := true
		var ok_amount := true
		for s in n:
			var run := RunState.new(_rules, s * 13 + st)
			run.add_ink(850)  # ví 1000
			var rep := RoomPenalty.apply(run, _plan.get_room_at(st, 1), _result(BattleUnit.Side.ENEMY, 1))
			if rep.ink_loss_triggered:
				hits += 1
				ratio_sum += rep.ink_loss_ratio
				if rep.ink_loss_ratio < cap[st - 1] * 0.5 - 0.0001 or rep.ink_loss_ratio > cap[st - 1] + 0.0001:
					ok_bounds = false
				if rep.ink_lost != roundi(1000 * rep.ink_loss_ratio) or run.ink != 1000 - rep.ink_lost:
					ok_amount = false
			else:
				if rep.ink_lost != 0 or run.ink != 1000 or rep.ink_loss_ratio != 0.0:
					ok_amount = false
		_check(absf(float(hits) / n - chance[st - 1]) < 0.03, "ải %d: xác suất mất mực khoảng %.0f%% (được %.3f)" % [st, chance[st - 1] * 100.0, float(hits) / n])
		_check(ok_bounds, "ải %d: tỉ lệ mất nằm trong [%.3f, %.2f]" % [st, cap[st - 1] * 0.5, cap[st - 1]])
		_check(ok_amount, "ải %d: số mực mất khớp tỉ lệ và ví trừ đúng" % st)
		if hits > 0:
			var mean := ratio_sum / hits
			var expect_mean: float = cap[st - 1] * 0.75
			_check(absf(mean - expect_mean) < 0.01, "ải %d: tỉ lệ mất trung bình khoảng %.3f (được %.3f)" % [st, expect_mean, mean])
	# ví rỗng thì không mất gì dù trúng xác suất
	var found := false
	for s in 200:
		var run := RunState.new(_rules, s)
		run.spend_ink(150)
		var rep := RoomPenalty.apply(run, _plan.get_room_at(5, 1), _result(BattleUnit.Side.ENEMY, 0))
		if rep.ink_loss_triggered:
			found = true
			_check(rep.ink_lost == 0 and run.ink == 0, "ví rỗng thì không mất thêm")
	_check(found, "có trường hợp trúng xác suất để kiểm ví rỗng")
	# ví nhỏ: không âm
	var tiny := RunState.new(_rules, 4)
	tiny.spend_ink(149)
	for s in 100:
		var run := RunState.new(_rules, s)
		run.spend_ink(149)
		RoomPenalty.apply(run, _plan.get_room_at(5, 1), _result(BattleUnit.Side.ENEMY, 0))
		_check(run.ink >= 0 and run.ink <= 1, "ví nhỏ không bao giờ âm")


func _test_determinism() -> void:
	var a := RunState.new(_rules, 55)
	var b := RunState.new(_rules, 55)
	b.add_ink(400)
	b.lose_hp(30)
	var spec := _plan.get_room_at(2, 1)
	var ra := RoomPenalty.apply(a, spec, _result(BattleUnit.Side.ENEMY, 2))
	var rb := RoomPenalty.apply(b, spec, _result(BattleUnit.Side.ENEMY, 2))
	_check(ra.ink_loss_triggered == rb.ink_loss_triggered, "cùng phòng thì trúng hay không giống nhau dù trạng thái khác")
	_check(is_equal_approx(ra.ink_loss_ratio, rb.ink_loss_ratio), "cùng phòng thì tỉ lệ mất giống nhau")
	var rc := RoomPenalty.apply(RunState.new(_rules, 55), spec, _result(BattleUnit.Side.ENEMY, 2))
	_check(rc.hp_lost == ra.hp_lost and rc.ink_lost == ra.ink_lost, "chạy lại cho kết quả giống hệt")


func _test_run_over() -> void:
	var run := RunState.new(_rules, 6)
	run.lose_hp(95)
	var rep := RoomPenalty.apply(run, _plan.get_room_at(5, 5), _result(BattleUnit.Side.ENEMY, 4))
	_check(rep.hp_lost == 5 and run.hp == 0, "máu không âm: chỉ mất phần còn lại (5)")
	_check(rep.run_over and not run.alive, "hết máu được báo run_over")
	var run2 := RunState.new(_rules, 6)
	var rep2 := RoomPenalty.apply(run2, _plan.get_room_at(1, 1), _result(BattleUnit.Side.ENEMY, 0))
	_check(not rep2.run_over and run2.alive, "còn máu thì chưa hết ván")


func _test_through_flow() -> void:
	var run := RunState.new(_rules, 90)
	run.add_unit(_unit("thu_ky_phap_che", BattleUnit.Side.PLAYER))
	var flow := RoomFlow.new(run, _plan.get_room(0), _config)
	flow.set_field(run.roster)
	flow.start_battle([_unit("luat_su", BattleUnit.Side.ENEMY), _unit("bao_ve_tuan_tra", BattleUnit.Side.ENEMY), _unit("thu_quy", BattleUnit.Side.ENEMY)])
	flow.run_battle_to_end()
	_check(flow.penalty == null, "chưa tổng kết thì chưa có hình phạt")
	_check(flow.settle(), "tổng kết")
	_check(not flow.player_won(), "một thư ký thua ba quân cấp 2")
	_check(flow.penalty != null and flow.penalty.applied, "thua thì có báo cáo hình phạt")
	var expect_hp := 8 + 2 * flow.result.enemy_survivors.size()
	_check(flow.penalty.hp_lost == expect_hp and run.hp == 100 - expect_hp, "máu mất qua flow = %d" % expect_hp)
	_check(run.ink == 150 - flow.penalty.ink_lost, "ví đúng sau hình phạt")
	var hp := run.hp
	var ink := run.ink
	_check(not flow.settle(), "tổng kết lần hai bị từ chối")
	_check(run.hp == hp and run.ink == ink, "tổng kết hai lần không phạt hai lần")
	flow.release()
	run.release()
	# thắng không có hình phạt
	var run2 := RunState.new(_rules, 91)
	for id in ["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem"]:
		run2.add_unit(_unit(id, BattleUnit.Side.PLAYER))
	var f2 := RoomFlow.new(run2, _plan.get_room(0), _config)
	f2.set_field(run2.roster)
	f2.start_battle([_unit("thu_ky_phap_che", BattleUnit.Side.ENEMY)])
	f2.run_battle_to_end()
	f2.settle()
	_check(f2.player_won() and f2.penalty == null and run2.hp == 100, "thắng thì không có hình phạt, máu đủ")
	f2.release()
	run2.release()
