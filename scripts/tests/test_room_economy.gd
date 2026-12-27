extends SceneTree
## Kiểm tra việc 2.4 (kinh tế phòng: lương, thu hồi, quân chết mất vốn), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_room_economy.gd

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
	_plan = RunPlan.generate(_rules, 777)
	_test_ink_value()
	_test_wage_by_room()
	_test_recovery()
	_test_loss()
	_test_dead_units_lose_capital()
	_test_override_ratio()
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
	var u := BattleUnit.new(_db.get_unit(id), side)
	u.trait_id = UnitTrait.NONE   # bản tính có test riêng
	return u


func _result(winner: int, enemy_dead: Array, player_dead: Array) -> BattleRunner.BattleResult:
	var r := BattleRunner.BattleResult.new()
	r.winner = winner
	r.enemy_dead = enemy_dead
	r.player_dead = player_dead
	return r


func _test_ink_value() -> void:
	for id: String in _db.ids():
		_check(_unit(id, BattleUnit.Side.PLAYER).ink_value == _db.get_unit(id).gia, "%s: vốn mực mặc định bằng giá gốc" % id)


func _test_wage_by_room() -> void:
	var wins := _result(BattleUnit.Side.PLAYER, [], [])
	var expect := {
		# [ải, phòng] -> lương
		Vector2i(1, 1): 100, Vector2i(1, 2): 150, Vector2i(1, 5): 200,
		Vector2i(2, 1): 150, Vector2i(2, 2): 225, Vector2i(2, 5): 300,
		Vector2i(3, 2): 345, Vector2i(4, 1): 320, Vector2i(5, 1): 450,
		Vector2i(5, 2): 675, Vector2i(5, 5): 900,
	}
	for key: Vector2i in expect:
		var run := RunState.new(_rules, 1)
		var spec := TestSpecs.boss(_plan, key.x) if key.y == 5 else (TestSpecs.elite(_plan, key.x, _rules) if key.y == 2 else _plan.get_room_at(key.x, key.y))
		var rep := RoomEconomy.settle(run, spec, wins)
		_check(rep.won and rep.wage == expect[key], "lương ải %d phòng %d = %d (được %d)" % [key.x, key.y, expect[key], rep.wage])
		_check(run.ink == 150 + expect[key], "ví tăng đúng bằng lương (ải %d phòng %d)" % [key.x, key.y])
		_check(rep.ink_before == 150 and rep.ink_after == run.ink, "báo cáo ghi mực trước và sau")
		_check(rep.recovery == 0 and rep.enemy_dead_value == 0, "không có quân địch chết thì không thu hồi")


func _test_recovery() -> void:
	var run := RunState.new(_rules, 5)
	var spec := _plan.get_room_at(2, 1)
	var dead: Array = [_unit("luat_su", BattleUnit.Side.ENEMY), _unit("nhan_vien_marketing", BattleUnit.Side.ENEMY), _unit("ke_toan_vien", BattleUnit.Side.ENEMY)]
	var total := 80 + 30 + 25
	var rep := RoomEconomy.settle(run, spec, _result(BattleUnit.Side.PLAYER, dead, []))
	_check(rep.enemy_dead_value == total, "tổng vốn quân địch chết = %d" % total)
	_check(rep.recovery_ratio >= 0.15 and rep.recovery_ratio <= 0.25, "tỉ lệ thu hồi trong 15%% đến 25%% (được %.3f)" % rep.recovery_ratio)
	_check(rep.recovery == roundi(total * rep.recovery_ratio), "thu hồi = làm tròn(vốn × tỉ lệ)")
	_check(rep.recovery >= 20 and rep.recovery <= 34, "thu hồi nằm trong 20 đến 34 (được %d)" % rep.recovery)
	_check(run.ink == 150 + 150 + rep.recovery, "ví = ban đầu + lương + thu hồi")
	_check(rep.income() == 150 + rep.recovery, "income = lương + thu hồi")
	# cùng phòng, cùng hạt giống thì cùng tỉ lệ; không phụ thuộc lịch sử
	var run2 := RunState.new(_rules, 5)
	run2.add_ink(999)
	run2.lose_hp(40)
	var rep2 := RoomEconomy.settle(run2, spec, _result(BattleUnit.Side.PLAYER, dead, []))
	_check(is_equal_approx(rep.recovery_ratio, rep2.recovery_ratio), "tỉ lệ thu hồi không đổi dù ví và máu khác nhau")
	# phòng khác thì tỉ lệ khác (đa số trường hợp)
	var ratios: Dictionary = {}
	for i in _plan.rooms.size():
		var rr := RunState.new(_rules, 5)
		var rp := RoomEconomy.settle(rr, _plan.rooms[i], _result(BattleUnit.Side.PLAYER, dead, []))
		ratios[snappedf(rp.recovery_ratio, 0.0001)] = true
		_check(rp.recovery_ratio >= 0.15 and rp.recovery_ratio <= 0.25, "tỉ lệ phòng %d trong khoảng" % i)
	_check(ratios.size() >= 20, "mọi phòng của kế hoạch cho nhiều tỉ lệ thu hồi khác nhau (được %d)" % ratios.size())
	# thống kê: trung bình quanh 20%
	var sum := 0.0
	var n := 400
	for s in n:
		var rr := RunState.new(_rules, s * 17 + 3)
		sum += RoomEconomy.settle(rr, _plan.get_room(0), _result(BattleUnit.Side.PLAYER, dead, [])).recovery_ratio
	_check(absf(sum / n - 0.20) < 0.01, "tỉ lệ thu hồi trung bình khoảng 20%% (được %.3f)" % (sum / n))


func _test_loss() -> void:
	var run := RunState.new(_rules, 3)
	var spec := _plan.get_room_at(1, 1)
	var enemies_dead: Array = [_unit("luat_su", BattleUnit.Side.ENEMY)]
	var rep := RoomEconomy.settle(run, spec, _result(BattleUnit.Side.ENEMY, enemies_dead, []))
	_check(not rep.won, "thua thì won = false")
	_check(rep.wage == 0 and rep.recovery == 0 and rep.recovery_ratio == 0.0, "thua thì không lương, không thu hồi")
	_check(run.ink == 150 and rep.ink_after == 150, "thua thì ví không đổi (phạt thuộc việc 2.5)")
	var draw := RoomEconomy.settle(run, spec, _result(BattleRunner.DRAW, enemies_dead, []))
	_check(not draw.won and draw.wage == 0 and run.ink == 150, "hòa tính là không thắng")


func _test_dead_units_lose_capital() -> void:
	var run := RunState.new(_rules, 9)
	var a := _unit("luat_su", BattleUnit.Side.PLAYER)
	var b := _unit("ke_toan_vien", BattleUnit.Side.PLAYER)
	var c := _unit("thu_quy", BattleUnit.Side.PLAYER)
	for u in [a, b, c]:
		run.add_unit(u)
	var spec := _plan.get_room_at(1, 1)
	var rep := RoomEconomy.settle(run, spec, _result(BattleUnit.Side.PLAYER, [], [a, c]))
	_check(run.roster == [b], "quân chết bị loại khỏi đội hình, quân sống ở lại")
	_check(rep.lost_unit_ids == ["luat_su", "thu_quy"], "báo cáo ghi id quân đã mất")
	_check(rep.lost_value == 80 + 55, "giá trị đã mất = 135")
	_check(run.ink == 150 + 100, "quân chết không bị trừ thêm vào ví (chỉ nhận lương)")
	# quân đã bị loại từ trước thì không tính hai lần
	var rep2 := RoomEconomy.settle(run, spec, _result(BattleUnit.Side.PLAYER, [], [a]))
	_check(rep2.lost_unit_ids.is_empty() and rep2.lost_value == 0, "quân không còn trong đội hình thì không mất vốn lần nữa")
	# ink_value tùy chỉnh được tính
	var d := _unit("bao_ve_ca_dem", BattleUnit.Side.PLAYER)
	d.ink_value = 100
	run.add_unit(d)
	var rep3 := RoomEconomy.settle(run, spec, _result(BattleUnit.Side.ENEMY, [], [d]))
	_check(rep3.lost_value == 100, "mất vốn theo ink_value, không theo giá gốc")
	# thua vẫn mất quân chết
	var e := _unit("thu_ky_phap_che", BattleUnit.Side.PLAYER)
	run.add_unit(e)
	var ink := run.ink
	RoomEconomy.settle(run, spec, _result(BattleUnit.Side.ENEMY, [], [e]))
	_check(not run.roster.has(e) and run.ink == ink, "thua vẫn mất quân chết, ví giữ nguyên")
	run.release()


func _test_override_ratio() -> void:
	var run := RunState.new(_rules, 2)
	var dead: Array = [_unit("luat_su", BattleUnit.Side.ENEMY), _unit("thu_quy", BattleUnit.Side.ENEMY)]  # 135
	var rep := RoomEconomy.settle(run, _plan.get_room_at(1, 1), _result(BattleUnit.Side.PLAYER, dead, []), 0.45)
	_check(is_equal_approx(rep.recovery_ratio, 0.45), "ép tỉ lệ 45%% (ống tiêm)")
	_check(rep.recovery == roundi(135 * 0.45), "thu hồi 45%% của 135 = %d" % roundi(135 * 0.45))
	var run2 := RunState.new(_rules, 2)
	var rep2 := RoomEconomy.settle(run2, _plan.get_room_at(1, 1), _result(BattleUnit.Side.PLAYER, dead, []), 0.0)
	_check(rep2.recovery == 0 and rep2.recovery_ratio == 0.0, "ép tỉ lệ 0 thì không thu hồi")
	var rep3 := RoomEconomy.settle(RunState.new(_rules, 2), _plan.get_room_at(1, 1), _result(BattleUnit.Side.ENEMY, dead, []), 0.45)
	_check(rep3.recovery == 0, "thua thì dù ép tỉ lệ cũng không thu hồi")


func _test_through_flow() -> void:
	var run := RunState.new(_rules, 777)
	for id in ["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem"]:
		run.add_unit(_unit(id, BattleUnit.Side.PLAYER))
	var flow := RoomFlow.new(run, _plan.get_room(0), _config)
	flow.set_field(run.roster)
	flow.start_battle([_unit("thu_ky_phap_che", BattleUnit.Side.ENEMY), _unit("nhan_vien_marketing", BattleUnit.Side.ENEMY)])
	flow.run_battle_to_end()
	_check(flow.report == null, "chưa tổng kết thì chưa có báo cáo")
	var roster_before := run.roster.size()
	_check(flow.settle(), "tổng kết")
	_check(flow.report != null and flow.report.won == flow.player_won(), "báo cáo khớp kết quả trận")
	var ink_after := run.ink
	_check(not flow.settle(), "tổng kết lần hai bị từ chối")
	_check(run.ink == ink_after, "tổng kết hai lần không cộng tiền hai lần")
	_check(run.roster.size() == roster_before - flow.report.lost_unit_ids.size(), "đội hình giảm đúng số quân chết")
	if flow.player_won():
		_check(flow.report.wage == 100, "thắng phòng 1 ải 1 nhận 100")
		_check(flow.report.enemy_dead_value == 20 + 30, "vốn quân địch chết = 50 (hai quân đều chết)")
		_check(run.ink == 150 + 100 + flow.report.recovery, "ví đúng sau trận thắng")
	flow.release()
	run.release()
	# thua có chủ đích: quân yếu đánh quân mạnh
	var run2 := RunState.new(_rules, 778)
	run2.add_unit(_unit("thu_ky_phap_che", BattleUnit.Side.PLAYER))
	var flow2 := RoomFlow.new(run2, _plan.get_room(0), _config)
	flow2.set_field(run2.roster)
	flow2.start_battle([_unit("luat_su", BattleUnit.Side.ENEMY), _unit("bao_ve_tuan_tra", BattleUnit.Side.ENEMY), _unit("thu_quy", BattleUnit.Side.ENEMY)])
	flow2.run_battle_to_end()
	flow2.settle()
	_check(not flow2.player_won(), "một thư ký thua ba quân cấp 2")
	_check(flow2.report.wage == 0 and flow2.report.recovery == 0 and run2.ink == 150 - flow2.penalty.ink_lost, "thua thì không lương; ví chỉ giảm do hình phạt mất mực (việc 2.5)")
	_check(run2.roster.is_empty() and flow2.report.lost_value == 20, "thư ký chết mất vốn 20")
	flow2.release()
	run2.release()
