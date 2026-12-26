extends SceneTree
## Kiểm tra việc 3.1 đến 3.3 (ống tiêm, máy nước, phòng nghỉ), chạy:
##   godot --headless --script res://scripts/tests/test_health_rooms.gd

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
	_test_rules_loaded()
	_test_grant()
	_test_use()
	_test_use_rejects()
	_test_kill()
	_test_drops()
	_test_water()
	_test_rest()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _won_flow(run: RunState, spec: RoomSpec) -> RoomFlow:
	# thắng chắc: quân mạnh đánh một địch yếu
	var strong: BattleUnit = BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 5.0)
	run.add_unit(strong)
	var flow := RoomFlow.new(run, spec, _config)
	flow.set_field([strong])
	var foe: BattleUnit = BattleUnit.new(_db.get_unit("thu_ky_phap_che"), BattleUnit.Side.ENEMY)
	flow.start_battle([foe])
	flow.run_battle_to_end()
	return flow


func _spec_of(type: int) -> RoomSpec:
	for r: RoomSpec in _plan.rooms:
		if r.type == type:
			return r
	return null


func _test_rules_loaded() -> void:
	_check(is_equal_approx(float(_rules.syringe["recovery"]), 0.45), "luật ống tiêm: thu hồi 45%")
	_check(int(_rules.water_machine["max_hp_per_visit"]) == 25, "luật máy nước: tối đa 25 máu")
	_check(int(_rules.rest_room["hp_floor"]) == 10, "luật phòng nghỉ: sàn 10 máu")


func _test_grant() -> void:
	var run := RunState.new(_rules, 1)
	_check(run.grant_syringe() and run.syringes == 1, "nhận ống đầu tiên")
	var ink := run.ink
	_check(not run.grant_syringe() and run.syringes == 1 and run.ink == ink + 40, "ống thứ 2 trong ải đổi thành 40 mực")
	run.stage = 2
	run.room = RunPlan.layer_count(_rules, run.run_seed, run.stage)
	run.advance_room()  # sang ải 3 để reset bộ đếm
	_check(run.grant_syringe() and run.syringes == 2, "sang ải mới nhận được ống lần nữa")
	run.advance_room()
	run.room = RunPlan.layer_count(_rules, run.run_seed, run.stage)
	run.advance_room()
	ink = run.ink
	_check(not run.grant_syringe() and run.syringes == 2 and run.ink == ink + 40, "giữ tối đa 2, ống vượt đổi mực")


func _test_use() -> void:
	var spec := _spec_of(RoomSpec.Type.BATTLE)
	var run := RunState.new(_rules, 5)
	run.grant_syringe()
	var flow := _won_flow(run, spec)
	_check(flow.player_won(), "thiết lập: thắng trận")
	var ink0 := run.ink
	var hp0 := run.hp
	var rep_ok := Syringe.use(flow)
	_check(rep_ok == Syringe.Result.OK, "dùng ống thành công")
	_check(run.syringes == 0, "ống bị trừ")
	_check(flow.syringe_hp_lost >= 5 and flow.syringe_hp_lost <= 15 and run.hp == hp0 - flow.syringe_hp_lost, "mất 5 đến 15 máu")
	_check(is_equal_approx(flow.report.recovery_ratio, 0.45), "thu hồi đúng 45%%")
	_check(flow.state == RoomFlow.State.DONE and run.ink == ink0 + flow.report.income(), "đã tổng kết và cộng mực")
	_check(Syringe.use(flow) == Syringe.Result.WRONG_STATE, "không dùng lại sau khi tổng kết")
	flow.release()
	run.release()
	# tất định
	var run2 := RunState.new(_rules, 5)
	run2.grant_syringe()
	var f2 := _won_flow(run2, spec)
	Syringe.use(f2)
	_check(f2.syringe_hp_lost == flow.syringe_hp_lost, "cùng hạt giống ra cùng mức mất máu")
	f2.release()
	run2.release()


func _test_use_rejects() -> void:
	var spec := _spec_of(RoomSpec.Type.BATTLE)
	var run := RunState.new(_rules, 6)
	var flow := _won_flow(run, spec)
	_check(Syringe.use(flow) == Syringe.Result.NO_SYRINGE, "không có ống thì từ chối")
	run.grant_syringe()
	run.syringe_banned = true
	_check(Syringe.use(flow) == Syringe.Result.BANNED, "Thỏa thuận bảo mật cấm dùng ống")
	_check(run.syringes == 1 and flow.state == RoomFlow.State.SETTLEMENT, "bị từ chối thì không mất ống, chưa tổng kết")
	flow.release()
	run.release()
	# thua thì không dùng được
	var run2 := RunState.new(_rules, 7)
	run2.grant_syringe()
	var weak := BattleUnit.new(_db.get_unit("thu_ky_phap_che"), BattleUnit.Side.PLAYER, 0.1)
	run2.add_unit(weak)
	var f2 := RoomFlow.new(run2, spec, _config)
	f2.set_field([weak])
	f2.start_battle([BattleUnit.new(_db.get_unit("luat_su"), BattleUnit.Side.ENEMY, 3.0)])
	f2.run_battle_to_end()
	_check(not f2.player_won(), "thiết lập: thua trận")
	_check(Syringe.use(f2) == Syringe.Result.NOT_WON, "thua trận thì không dùng ống")
	f2.release()
	run2.release()


func _test_kill() -> void:
	var run := RunState.new(_rules, 8)
	var r := Syringe.hp_loss_range(run)
	_check(r.x == 5 and r.y == 15, "khoảng mất máu 5 đến 15 với máu tối đa 100")
	run.hp = 16
	_check(not Syringe.may_kill(run), "16 máu thì không thể chết")
	run.hp = 15
	_check(Syringe.may_kill(run), "15 máu thì có thể chết")
	var spec := _spec_of(RoomSpec.Type.BATTLE)
	run.grant_syringe()
	var flow := _won_flow(run, spec)
	run.hp = 3
	_check(Syringe.use(flow) == Syringe.Result.OK and not run.alive, "dùng ống khi máu thấp có thể tự làm chết")
	flow.release()
	run.release()


func _test_drops() -> void:
	var drops := {RoomSpec.Type.ELITE: 0, RoomSpec.Type.BOSS: 0, RoomSpec.Type.BATTLE: 0}
	var n := 400
	for type in drops:
		var spec := RoomSpec.new()
		spec.type = type
		for i in n:
			var run := RunState.new(_rules, i + 1)
			spec.index = 3
			if Syringe.roll_drop(run, spec):
				drops[type] += 1
	_check(drops[RoomSpec.Type.BATTLE] == 0, "trận thường không rơi ống")
	_check(absf(float(drops[RoomSpec.Type.ELITE]) / n - 0.4) < 0.07, "Elite rơi khoảng 40%%")
	_check(absf(float(drops[RoomSpec.Type.BOSS]) / n - 0.5) < 0.07, "Boss rơi khoảng 50%%")
	# nhận qua RoomFlow.settle
	var found := false
	for s in 40:
		var run := RunState.new(_rules, 100 + s)
		var elite := _spec_of(RoomSpec.Type.ELITE)
		var flow := _won_flow(run, elite)
		flow.settle()
		if flow.syringe_dropped:
			found = true
			_check(run.syringes == 1, "rơi ống thì kho có 1 ống")
		flow.release()
		run.release()
		if found:
			break
	_check(found, "qua RoomFlow.settle có lần rơi ống ở phòng Elite")


func _test_water() -> void:
	var run := RunState.new(_rules, 9)
	var m := WaterMachine.new(run, 2)
	_check(m.price >= 8 and m.price <= 10, "giá máy nước 8 đến 10")
	_check(WaterMachine.new(run, 2).price == m.price, "giá cố định theo phòng")
	_check(m.buy(5) == WaterMachine.Result.FULL_HP, "đầy máu thì không mua")
	run.hp = 40
	run.ink = 1000
	_check(m.max_purchasable() == 25, "mua tối đa 25 máu")
	_check(m.buy(30) == WaterMachine.Result.LIMIT_REACHED and run.hp == 40, "vượt 25 bị từ chối")
	_check(m.buy(10) == WaterMachine.Result.OK and run.hp == 50 and run.ink == 1000 - 10 * m.price, "mua 10 máu đúng giá")
	_check(m.buy(16) == WaterMachine.Result.LIMIT_REACHED, "tổng vượt 25 bị từ chối")
	_check(m.buy(15) == WaterMachine.Result.OK and run.hp == 65, "mua nốt 15 máu")
	_check(m.buy(1) == WaterMachine.Result.LIMIT_REACHED, "hết hạn mức lần ghé")
	var run2 := RunState.new(_rules, 9)
	run2.hp = 40
	run2.ink = 20
	var m2 := WaterMachine.new(run2, 2)
	_check(m2.buy(5) == WaterMachine.Result.NOT_ENOUGH_INK and run2.hp == 40 and run2.ink == 20, "thiếu mực thì từ chối, không đổi gì")
	run2.hp = 95
	run2.ink = 1000
	_check(m2.buy(10) == WaterMachine.Result.INVALID, "không mua vượt máu tối đa")
	_check(m2.buy(0) == WaterMachine.Result.INVALID, "mua 0 là sai")


func _test_rest() -> void:
	var run := RunState.new(_rules, 10)
	var r := RestRoom.new(run, 3)
	_check(r.rate >= 1 and r.rate <= 5, "tỉ giá 1 đến 5")
	_check(RestRoom.new(run, 3).rate == r.rate, "tỉ giá cố định theo phòng")
	var ink0 := run.ink
	_check(r.sell(20) == RestRoom.Result.OK and run.hp == 80 and run.ink == ink0 + 20 * r.rate, "bán 20 máu đúng tỉ giá")
	_check(r.sell(1) == RestRoom.Result.LIMIT_REACHED, "hết hạn mức 20 máu")
	var run2 := RunState.new(_rules, 10)
	run2.hp = 25
	var r2 := RestRoom.new(run2, 3)
	_check(r2.max_sellable() == 15, "máu 25 thì bán tối đa 15 (giữ sàn 10)")
	_check(r2.sell(16) == RestRoom.Result.TOO_LOW and run2.hp == 25, "bán làm máu xuống dưới 10 bị từ chối")
	_check(r2.sell(15) == RestRoom.Result.OK and run2.hp == 10, "bán xuống đúng 10 máu")
	_check(r2.sell(1) == RestRoom.Result.TOO_LOW, "còn 10 máu thì không bán nữa")
	_check(r2.sell(0) == RestRoom.Result.INVALID, "bán 0 là sai")
	run.release()
	run2.release()
