extends SceneTree
## Kiểm tra việc 2.8 (hiệp lực phòng ban), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_synergy.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _config: BattleConfig
var _table: SynergyTable
var _plan: RunPlan


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	_table = SynergyTable.load_from_file()
	_plan = RunPlan.generate(_rules, 66)
	_test_table()
	_test_counts()
	_test_apply_each()
	_test_revert()
	_test_slow_ability()
	_test_flow()
	_test_boss_disable()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.0005


func _team(ids: Array, side: int = BattleUnit.Side.PLAYER) -> Array:
	var out: Array = []
	for id: String in ids:
		var nu := BattleUnit.new(_db.get_unit(id), side)
		nu.trait_id = UnitTrait.NONE   # bản tính có test riêng
		out.append(nu)
	return out


func _test_table() -> void:
	_check(_table.by_department.size() == 4, "bảng có 4 phòng ban")
	_check(_table.tier_for("Kế toán", 1).is_empty(), "1 quân chưa đạt mốc")
	_check(not _table.tier_for("Kế toán", 2).is_empty(), "2 quân đạt mốc")
	_check(not _table.tier_for("Kế toán", 6).is_empty(), "nhiều hơn 2 vẫn giữ mốc 2")
	_check(_table.tier_for("Không có", 5).is_empty(), "phòng ban lạ không có thưởng")
	var custom := SynergyTable.new()
	custom.by_department["X"] = [{"count": 2, "a": 1}, {"count": 4, "a": 2}]
	_check(int(custom.tier_for("X", 3)["a"]) == 1 and int(custom.tier_for("X", 4)["a"]) == 2, "bảng nhiều mốc lấy mốc cao nhất đạt được")


func _test_counts() -> void:
	var team := _team(["ke_toan_vien", "thu_quy", "luat_su", "nhan_vien_marketing"])
	var c := Synergy.count_by_department(team)
	_check(c["Kế toán"] == 2 and c["Pháp chế"] == 1 and c["Marketing"] == 1, "đếm theo phòng ban")
	team[0].hp = 0.0
	_check(Synergy.count_by_department(team)["Kế toán"] == 1, "quân chết không được đếm")
	_check(Synergy.active_for(team, _table).is_empty(), "mỗi phòng ban chỉ còn 1 quân: không có hiệp lực")
	var t2 := _team(["ke_toan_vien", "thu_quy", "bao_ve_ca_dem", "bao_ve_tuan_tra"])
	var act := Synergy.active_for(t2, _table)
	_check(act.size() == 2, "Kế toán và Bảo vệ kích hoạt")
	for u: BattleUnit in t2:
		u.release_refs()


func _test_apply_each() -> void:
	var team := _team(["ke_toan_vien", "thu_quy", "nhan_vien_marketing", "chuyen_vien_truyen_thong", "bao_ve_ca_dem", "bao_ve_tuan_tra", "thu_ky_phap_che", "luat_su"])
	for u: BattleUnit in team:
		u.begin_battle()
	Synergy.apply(team, _table)
	_check(_near(team[0].max_hp, 395.0 * 1.25) and _near(team[0].hp, team[0].max_hp), "Kế toán viên +25% máu, đầy máu")
	_check(_near(team[1].max_hp, 540.0 * 1.25), "Thủ quỹ +25% máu")
	_check(_near(team[2].attack_speed, 1.1 * 1.2) and _near(team[3].attack_speed, 1.0 * 1.2), "Marketing +20% tốc đánh")
	_check(_near(team[4].armor, 0.20 * 1.2) and _near(team[5].armor, 0.10 * 1.2), "Bảo vệ +20% giáp")
	_check(team[4].shield_charges == 1 and team[5].shield_charges == 1, "Bảo vệ có 1 khiên")
	_check(_near(team[6].ultimate_slow_bonus, 0.15) and _near(team[7].ultimate_slow_bonus, 0.15), "Pháp chế chậm thêm 15%")
	_check(_near(team[0].attack_speed, 0.8) and _near(team[2].max_hp, 295.0), "phòng ban khác không bị ảnh hưởng chéo")
	# khiên thật sự chặn đòn đầu
	var dealt: float = team[4].take_damage(100.0)
	_check(dealt == 0.0 and team[4].shield_charges == 0, "khiên chặn đòn đầu tiên")
	for u: BattleUnit in team:
		u.release_refs()


func _test_revert() -> void:
	var team := _team(["ke_toan_vien", "thu_quy", "bao_ve_ca_dem", "bao_ve_tuan_tra", "thu_ky_phap_che", "luat_su"])
	for u: BattleUnit in team:
		u.begin_battle()
	var undo := Synergy.apply(team, _table)
	team[0].hp = 100.0
	Synergy.revert(undo)
	_check(_near(team[0].max_hp, 395.0) and _near(team[1].max_hp, 540.0), "hoàn tác máu tối đa")
	_check(_near(team[0].hp, 100.0), "máu hiện tại giữ nguyên nếu chưa vượt tối đa")
	_check(_near(team[2].armor, 0.20) and _near(team[4].ultimate_slow_bonus, 0.0), "hoàn tác giáp và bonus làm chậm")
	team[1].hp = 600.0
	var undo2 := Synergy.apply(team, _table)
	Synergy.revert(undo2)
	_check(_near(team[1].max_hp, 540.0) and _near(team[1].hp, 540.0), "máu vượt tối đa bị cắt về tối đa gốc")
	for u: BattleUnit in team:
		u.release_refs()


func _test_slow_ability() -> void:
	var ctx := BattleContext.new(_config, 1)
	var lawyer := BattleUnit.new(_db.get_unit("luat_su"), BattleUnit.Side.PLAYER)
	lawyer.trait_id = UnitTrait.NONE
	var enemy := BattleUnit.new(_db.get_unit("bao_ve_ca_dem"), BattleUnit.Side.ENEMY)
	ctx.add_unit(lawyer)
	ctx.add_unit(enemy)
	lawyer.ultimate_slow_bonus = 0.15
	AbilityLibrary.dieu_khoan_phu(lawyer, ctx)
	_check(_near(enemy.move_speed_scale, 0.55) and _near(enemy.attack_speed_scale, 0.55), "Điều khoản phụ có hiệp lực làm chậm 45% (hệ số 0.55)")
	enemy.clear_effects()
	lawyer.ultimate_slow_bonus = 0.0
	AbilityLibrary.dieu_khoan_phu(lawyer, ctx)
	_check(_near(enemy.move_speed_scale, 0.7), "không có hiệp lực vẫn chậm 30%")
	lawyer.release_refs()
	enemy.release_refs()
	ctx.release()


func _make_run(ids: Array) -> RunState:
	var run := RunState.new(_rules, 66)
	for u: BattleUnit in _team(ids):
		run.add_unit(u)
	return run


func _enemies(ids: Array) -> Array:
	return _team(ids, BattleUnit.Side.ENEMY)


func _test_flow() -> void:
	var run := _make_run(["ke_toan_vien", "thu_quy", "bao_ve_ca_dem", "nhan_vien_marketing"])
	var flow := RoomFlow.new(run, _plan.get_room(0), _config)
	flow.synergy_table = _table
	flow.set_field(run.roster)
	flow.start_battle(_enemies(["thu_ky_phap_che", "luat_su", "nhan_vien_marketing"]))
	_check(not flow.synergies_disabled(), "phòng thường không tắt hiệp lực")
	var deps: Array = []
	for syn: Dictionary in flow.active_synergies:
		deps.append(syn["department"])
	_check(deps.size() == 2 and deps.has("Kế toán") and deps.has("Pháp chế"), "Kế toán (đội mình) và Pháp chế (đội địch có Thư ký + Luật sư) kích hoạt, Marketing/Bảo vệ lẻ thì không")
	_check(_near(run.roster[0].max_hp, 395.0 * 1.25), "trong trận quân Kế toán có máu tăng")
	flow.run_battle_to_end()
	_check(_near(run.roster[0].max_hp, 395.0) and _near(run.roster[1].max_hp, 540.0), "hết trận máu tối đa trở lại như cũ")
	flow.release()
	run.release()
	# không có bảng thì không có hiệp lực
	var run2 := _make_run(["ke_toan_vien", "thu_quy"])
	var f2 := RoomFlow.new(run2, _plan.get_room(0), _config)
	f2.set_field(run2.roster)
	f2.start_battle(_enemies(["luat_su"]))
	_check(f2.active_synergies.is_empty() and _near(run2.roster[0].max_hp, 395.0), "không gán bảng thì không áp hiệp lực")
	f2.run_battle_to_end()
	f2.release()
	run2.release()


func _test_boss_disable() -> void:
	var run := _make_run(["ke_toan_vien", "thu_quy"])
	var boss5 := TestSpecs.boss(_plan, 5)
	var f := RoomFlow.new(run, boss5, _config)
	f.synergy_table = _table
	_check(f.synergies_disabled(), "boss ải 5 (Chủ tịch) vô hiệu hóa hiệp lực")
	f.set_field(run.roster)
	f.start_battle(_enemies(["luat_su"]))
	_check(f.active_synergies.is_empty() and _near(run.roster[0].max_hp, 395.0), "trong trận Chủ tịch không có hiệp lực")
	f.run_battle_to_end()
	f.release()
	var f1 := RoomFlow.new(run, TestSpecs.boss(_plan, 1), _config)
	_check(not f1.synergies_disabled(), "boss ải 1 không tắt hiệp lực")
	run.release()
