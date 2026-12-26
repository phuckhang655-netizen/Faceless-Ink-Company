extends SceneTree
## Kiểm tra việc 2.3 (máy trạng thái phòng), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_room_flow.gd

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
	_plan = RunPlan.generate(_rules, 2024)
	_test_set_field()
	_test_state_order()
	_test_non_battle_room()
	_test_invalid_start()
	_test_settle_once()
	_test_deterministic()
	_test_heal_between_rooms()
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


func _run_with(ids: Array) -> RunState:
	var run := RunState.new(_rules, 2024)
	for id: String in ids:
		run.add_unit(_unit(id, BattleUnit.Side.PLAYER))
	return run


func _enemies(ids: Array) -> Array:
	var out: Array = []
	for id: String in ids:
		out.append(_unit(id, BattleUnit.Side.ENEMY))
	return out


func _test_set_field() -> void:
	var run := _run_with(["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem", "thu_ky_phap_che"])
	var flow := RoomFlow.new(run, _plan.get_room(0), _config)
	_check(flow.state == RoomFlow.State.PREPARE, "mới vào phòng ở bước chuẩn bị")
	_check(not flow.set_field(run.roster), "ải 1 chỉ có 4 ô, chọn 5 quân bị từ chối")
	_check(flow.set_field(run.roster.slice(0, 4)), "chọn đúng 4 quân thì được")
	_check(flow.field.size() == 4, "ghi nhận 4 quân ra trận")
	_check(not flow.set_field([run.roster[0], run.roster[0]]), "không cho chọn trùng quân")
	_check(flow.field.size() == 4, "chọn sai không làm đổi đội đã chọn")
	var stranger := _unit("luat_su", BattleUnit.Side.PLAYER)
	_check(not flow.set_field([stranger]), "quân ngoài đội hình bị từ chối")
	var dead := _unit("thu_quy", BattleUnit.Side.PLAYER)
	run.add_unit(dead)
	dead.hp = 0.0
	_check(not flow.set_field([dead]), "quân đã chết bị từ chối")
	_check(not flow.set_field([null]), "null bị từ chối")
	_check(flow.set_field([]), "chọn rỗng hợp lệ ở bước chuẩn bị")
	run.extra_field_slots = 1
	_check(flow.set_field(run.roster.slice(0, 5)), "hợp đồng thêm ô thì chọn được 5 quân")
	run.release()


func _test_state_order() -> void:
	var run := _run_with(["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem"])
	var spec := _plan.get_room(0)
	var flow := RoomFlow.new(run, spec, _config)
	_check(flow.set_field(run.roster), "chọn quân ra trận")
	_check(flow.start_battle(_enemies(["thu_ky_phap_che", "ke_toan_vien"])), "bắt đầu trận")
	_check(flow.state == RoomFlow.State.BATTLE, "đang ở bước trận")
	_check(not flow.set_field(run.roster), "đang đánh không đổi đội được")
	_check(not flow.start_battle(_enemies(["luat_su"])), "đang đánh không bắt đầu lại được")
	_check(not flow.settle(), "chưa đánh xong thì không tổng kết được")
	var steps := 0
	while flow.update(BattleRunner.DEFAULT_STEP):
		steps += 1
		_check(flow.state == RoomFlow.State.BATTLE, "trong lúc đánh vẫn ở bước trận")
		if steps > 2000:
			break
	_check(steps < 2000, "trận kết thúc trong thời hạn")
	_check(flow.state == RoomFlow.State.SETTLEMENT, "đánh xong chuyển sang tổng kết")
	_check(flow.result != null and flow.result == flow.runner.result, "có kết quả trận")
	_check(not flow.update(), "tổng kết rồi thì update không chạy nữa")
	_check(flow.settle() and flow.state == RoomFlow.State.DONE and flow.is_done(), "tổng kết xong là hoàn tất")
	flow.release()
	run.release()


func _test_non_battle_room() -> void:
	var run := _run_with(["ke_toan_vien"])
	var spec := TestSpecs.boss(_plan, 1)
	var other: RoomSpec = null
	for r: RoomSpec in _plan.rooms:
		if not r.has_battle():
			other = r
			break
	_check(other != null, "kế hoạch có ít nhất một phòng không có trận")
	var flow := RoomFlow.new(run, other, _config)
	_check(not flow.start_battle(_enemies(["luat_su"])), "phòng không có trận không bắt đầu trận được")
	_check(flow.complete_non_battle() and flow.is_done(), "phòng không có trận hoàn tất ngay")
	_check(not flow.complete_non_battle(), "không hoàn tất hai lần")
	var flow2 := RoomFlow.new(run, spec, _config)
	_check(not flow2.complete_non_battle(), "phòng có trận không được bỏ qua bằng complete_non_battle")
	run.release()


func _test_invalid_start() -> void:
	var run := _run_with(["ke_toan_vien", "luat_su"])
	var spec := _plan.get_room(0)
	var flow := RoomFlow.new(run, spec, _config)
	_check(not flow.start_battle(_enemies(["luat_su"])), "chưa chọn quân thì không bắt đầu được")
	flow.set_field(run.roster)
	_check(not flow.start_battle([]), "không có quân địch thì không bắt đầu được")
	var wrong_side: Array = [_unit("luat_su", BattleUnit.Side.PLAYER)]
	_check(not flow.start_battle(wrong_side), "quân địch sai phe bị từ chối")
	var dead_enemy := _unit("luat_su", BattleUnit.Side.ENEMY)
	dead_enemy.hp = 0.0
	_check(not flow.start_battle([dead_enemy]), "quân địch đã chết bị từ chối")
	_check(not flow.start_battle([null]), "null bị từ chối")
	_check(flow.state == RoomFlow.State.PREPARE, "bắt đầu hỏng thì vẫn ở bước chuẩn bị")
	_check(flow.start_battle(_enemies(["luat_su"])), "đủ điều kiện thì bắt đầu được")
	flow.run_battle_to_end()
	flow.release()
	run.release()


func _test_settle_once() -> void:
	var run := _run_with(["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem"])
	var flow := RoomFlow.new(run, _plan.get_room(0), _config)
	flow.set_field(run.roster)
	flow.start_battle(_enemies(["thu_ky_phap_che"]))
	_check(flow.run_battle_to_end(), "run_battle_to_end báo đã xong")
	_check(flow.state == RoomFlow.State.SETTLEMENT, "sau khi chạy hết trận ở bước tổng kết")
	_check(flow.player_won(), "4 quân thắng 1 thư ký")
	_check(flow.settle(), "tổng kết lần đầu thành công")
	_check(not flow.settle(), "tổng kết lần hai không làm gì")
	_check(flow.state == RoomFlow.State.DONE, "vẫn ở trạng thái xong")
	flow.release()
	run.release()


func _test_deterministic() -> void:
	var outcomes: Array = []
	for i in 2:
		var run := _run_with(["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem"])
		var flow := RoomFlow.new(run, TestSpecs.elite(_plan, 1, _rules), _config)
		flow.set_field(run.roster)
		flow.start_battle(_enemies(["bao_ve_tuan_tra", "nhan_vien_marketing", "chuyen_vien_truyen_thong"]))
		flow.run_battle_to_end()
		outcomes.append([flow.result.winner, flow.result.duration, flow.result.player_hp_left, flow.result.enemy_hp_left])
		flow.release()
		run.release()
	_check(outcomes[0] == outcomes[1], "cùng phòng, cùng đội thì kết quả giống hệt")
	# hạt giống phòng khác thì trận có thể khác nhưng vẫn hợp lệ
	var run := _run_with(["ke_toan_vien", "luat_su"])
	var flow := RoomFlow.new(run, TestSpecs.elite(_plan, 2, _rules), _config)
	flow.set_field(run.roster)
	flow.start_battle(_enemies(["thu_quy"]))
	flow.run_battle_to_end()
	_check(flow.result.winner in [BattleUnit.Side.PLAYER, BattleUnit.Side.ENEMY, BattleRunner.DRAW], "kết quả hợp lệ ở phòng khác")
	flow.release()
	run.release()


func _test_heal_between_rooms() -> void:
	var run := _run_with(["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem"])
	var f1 := RoomFlow.new(run, _plan.get_room(0), _config)
	f1.set_field(run.roster)
	f1.start_battle(_enemies(["thu_ky_phap_che", "ke_toan_vien", "nhan_vien_marketing"]))
	f1.run_battle_to_end()
	f1.settle()
	f1.release()
	var hurt := false
	for u: BattleUnit in run.roster:
		if u.alive and u.hp < u.max_hp:
			hurt = true
	_check(hurt or f1.result.player_dead.size() > 0, "sau trận 1 có quân bị thương hoặc chết")
	var survivors: Array = []
	for u: BattleUnit in run.roster:
		if u.alive:
			survivors.append(u)
	run.advance_room()
	var f2 := RoomFlow.new(run, TestSpecs.elite(_plan, 1, _rules), _config)
	_check(f2.set_field(survivors), "quân sống sót chọn ra trận phòng sau")
	f2.start_battle(_enemies(["thu_ky_phap_che"]))
	var all_full := true
	for u: BattleUnit in survivors:
		if absf(u.hp - u.max_hp) > 0.001:
			all_full = false
	_check(all_full, "vào phòng mới quân sống sót được hồi đầy máu")
	f2.run_battle_to_end()
	f2.release()
	run.release()
