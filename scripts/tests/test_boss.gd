extends SceneTree
## Kiểm tra việc 2.10 (5 boss và luật boss), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_boss.gd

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
	_plan = RunPlan.generate(_rules, 404)
	_test_data()
	_test_boss_rooms()
	_test_hook_setup()
	_test_ink_splash()
	_test_ultimate_lock()
	_test_masks_off()
	_test_tax()
	_test_summon()
	_test_smoke_all_bosses()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func _release(units: Array) -> void:
	for u: BattleUnit in units:
		u.release_refs()


func _player(id: String) -> BattleUnit:
	var u := BattleUnit.new(_db.get_unit(id), BattleUnit.Side.PLAYER)
	u.trait_id = UnitTrait.NONE   # bản tính có test riêng
	return u


func _tough(u: BattleUnit) -> BattleUnit:
	u.max_hp = 1.0e7
	u.hp = u.max_hp
	return u


func _test_data() -> void:
	var bosses := ["quan_doc_xuong", "thu_thu", "tong_bien_tap", "giam_doc_tai_chinh", "chu_tich"]
	for i in 5:
		var d := _db.get_unit(bosses[i])
		_check(d != null and d.cap == 4, "%s có và là cấp 4" % bosses[i])
		_check(String(_rules.stage(i + 1)["boss_unit"]) == bosses[i], "ải %d dùng boss %s" % [i + 1, bosses[i]])
		_check(not _db.units.has(bosses[i]) and not _db.ids().has(bosses[i]), "%s không nằm trong danh sách quân thường" % bosses[i])
		_check(AbilityRegistry.has_ability(bosses[i]) == false, "%s không có chiêu cuối (dùng luật boss)" % bosses[i])
	_check(_db.get_unit("nhan_vien_vo_dien") != null and _db.get_unit("nhan_vien_vo_dien").cap == 0, "có quân triệu hồi Nhân viên Vô diện")
	_check(_db.units.size() == 12, "kho quân thường vẫn là 12")
	_check(_db.purchasable().size() == 8, "cửa hàng vẫn chỉ 8 quân")
	_check(_db.has_unit("chu_tich") and not _db.units.has("chu_tich"), "has_unit thấy cả quân đặc biệt")


func _test_boss_rooms() -> void:
	var power := [0.9, 1.1, 1.25, 1.3, 1.3]
	for st in range(1, 6):
		var e := EnemyGenerator.generate(_rules, _db, TestSpecs.boss(_plan, st))
		var boss: BattleUnit = BossRules.find_boss(e)
		_check(boss != null and boss == e[0], "ải %d: tìm thấy boss, đứng đầu danh sách" % st)
		_check(absf(boss.max_hp - boss.data.mau * power[st - 1]) < 0.01, "ải %d: boss nhân hệ số sức mạnh ×%.2f" % [st, power[st - 1]])
		var escorts := 0
		for u: BattleUnit in e:
			if u.data.cap < 4:
				escorts += 1
		_check(escorts == _rules.field_slots(st) - 1, "ải %d: %d quân hộ tống" % [st, _rules.field_slots(st) - 1])
		# xếp lưới: boss ở hàng trước nếu tầm gần
		FormationGrid.auto_layout(e, BattleUnit.Side.ENEMY)
		_check(boss.grid_row >= 0, "boss được xếp vào lưới")
		_release(e)
	var normal := EnemyGenerator.generate(_rules, _db, _plan.get_room_at(1, 1))
	_check(BossRules.find_boss(normal) == null, "phòng thường không có boss")
	_release(normal)


func _test_hook_setup() -> void:
	var expect := [1, 1, 1, 0, 1]  # số hook mỗi ải (ải 4 là thuế, xử lý ở RoomFlow)
	for st in range(1, 6):
		var spec := TestSpecs.boss(_plan, st)
		var e := EnemyGenerator.generate(_rules, _db, spec)
		var hooks := BossRules.make_hooks(_rules, spec, _db, e)
		_check(hooks.size() == expect[st - 1], "ải %d có %d hook (được %d)" % [st, expect[st - 1], hooks.size()])
		_release(e)
	var e5 := EnemyGenerator.generate(_rules, _db, TestSpecs.boss(_plan, 5))
	_check(BossRules.make_hooks(_rules, TestSpecs.boss(_plan, 5), null, e5).is_empty(), "không có kho quân thì bỏ qua triệu hồi")
	_release(e5)
	_check(BossRules.make_hooks(_rules, _plan.get_room_at(1, 1), _db, []).is_empty(), "phòng thường không có hook")
	_check(BossRules.make_hooks(_rules, TestSpecs.elite(_plan, 1, _rules), _db, []).is_empty(), "phòng tinh nhuệ không có hook")
	_check(_near(BossRules.tax_ratio(_rules, TestSpecs.boss(_plan, 4)), 0.05), "thuế 5%% ở boss ải 4")
	_check(BossRules.tax_ratio(_rules, TestSpecs.boss(_plan, 1)) == 0.0 and BossRules.tax_ratio(_rules, _plan.get_room_at(4, 1)) == 0.0, "không thuế ở boss khác và phòng thường")


func _arena(player_ids: Array, rows: Array) -> Array:
	# Dựng trận: người chơi bất tử xếp tay vào các hàng cho trước, địch là 1 quân bất tử.
	var p: Array = []
	for i in player_ids.size():
		var u := _tough(_player(player_ids[i]))
		p.append(u)
	var e: Array = [_tough(BattleUnit.new(_db.get_unit("ke_toan_vien"), BattleUnit.Side.ENEMY))]
	var grid := FormationGrid.new(BattleUnit.Side.PLAYER)
	for i in p.size():
		grid.place(p[i], rows[i], i % 3)
	grid.place_units_on_ground()
	FormationGrid.auto_layout(e, BattleUnit.Side.ENEMY)
	return [p, e]


func _test_ink_splash() -> void:
	var team := _arena(["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem"], [0, 0, 1, 2])
	var p: Array = team[0]
	var e: Array = team[1]
	var hook := BossRules.InkSplash.new(5)
	var runner := BattleRunner.new(BattleContext.new(_config, 1), p, e)
	runner.hooks = [hook]
	runner.start()
	while runner.ctx.time < 7.85:
		runner.step(0.1)
	_check(hook.splashes.is_empty(), "trước giây 8 chưa có mực văng")
	while runner.ctx.time < 8.15:
		runner.step(0.1)
	_check(hook.splashes.size() == 1, "đến giây 8 có đúng 1 lần mực văng")
	var row: int = hook.splashes[0][1]
	_check(row in [0, 1, 2], "chọn một hàng đang có quân (được hàng %d)" % row)
	for u: BattleUnit in p:
		var hit := u.grid_row == row
		_check(u.has_effect("boss_muc_danh") == hit and u.has_effect("boss_muc_di_chuyen") == hit, "%s (hàng %d) %s bị mực văng" % [u.data.id, u.grid_row, "phải" if hit else "không"])
		if hit:
			_check(_near(u.attack_speed_scale, 0.8) and _near(u.move_speed_scale, 0.8), "chậm 20%% cả tốc đánh lẫn di chuyển")
	while runner.ctx.time < 12.3:
		runner.step(0.1)
	for u: BattleUnit in p:
		_check(_near(u.attack_speed_scale, 1.0) and _near(u.move_speed_scale, 1.0), "sau 4 giây mực khô, tốc độ trở lại")
	while runner.ctx.time < 16.15:
		runner.step(0.1)
	_check(hook.splashes.size() == 2 and _near(hook.splashes[1][0], hook.splashes[1][0]) and hook.splashes[1][0] > 15.9, "giây 16 có lần văng thứ hai")
	# hạt giống như nhau thì cùng dãy hàng
	var again := _arena(["ke_toan_vien", "luat_su", "thu_quy", "bao_ve_ca_dem"], [0, 0, 1, 2])
	var hook2 := BossRules.InkSplash.new(5)
	var r2 := BattleRunner.new(BattleContext.new(_config, 1), again[0], again[1])
	r2.hooks = [hook2]
	r2.start()
	while r2.ctx.time < 16.15:
		r2.step(0.1)
	_check(hook2.splashes.size() == 2 and hook2.splashes[0][1] == hook.splashes[0][1] and hook2.splashes[1][1] == hook.splashes[1][1], "cùng hạt giống cùng dãy hàng bị văng")
	# quân chết thì hàng của nó không được chọn
	var team3 := _arena(["ke_toan_vien", "luat_su"], [0, 3])
	var h3 := BossRules.InkSplash.new(9)
	var r3 := BattleRunner.new(BattleContext.new(_config, 1), team3[0], team3[1])
	r3.hooks = [h3]
	r3.start()
	team3[0][1].hp = 0.0
	while r3.ctx.time < 8.15:
		r3.step(0.1)
	_check(h3.splashes.size() == 1 and h3.splashes[0][1] == 0, "chỉ còn quân hàng 0 sống thì văng hàng 0")
	for u in p + e + again[0] + again[1] + team3[0] + team3[1]:
		u.release_refs()


func _test_ultimate_lock() -> void:
	var ctx := BattleContext.new(_config, 1)
	var u := _player("ke_toan_vien")
	var foe := BattleUnit.new(_db.get_unit("luat_su"), BattleUnit.Side.ENEMY)
	u.position = Vector2(-0.3, 0)
	foe.position = Vector2(0.3, 0)
	ctx.add_unit(u)
	ctx.add_unit(foe)
	var lock := BossRules.UltimateLock.new()
	var runner := BattleRunner.new(ctx, [u], [foe])
	runner.hooks = [lock]
	runner.start()
	_check(ctx.ultimates_locked(u) and not ctx.ultimates_locked(foe), "người chơi bị khóa chiêu cuối, địch không")
	u.energy = 100.0
	u.target = foe
	u.attack_cooldown = 0.0
	var r := BattleCombat.tick_attack(u, 0.1, 1.0, ctx)
	_check(r != null and not r.is_ability, "đầy năng lượng nhưng đang khóa: chỉ đánh thường")
	_check(u.energy >= 100.0 - 0.001 or u.energy == 100.0, "năng lượng vẫn đầy, chờ hết khóa")
	ctx.time = 5.9
	_check(ctx.ultimates_locked(u), "giây 5.9 vẫn khóa")
	ctx.time = 6.0
	_check(not ctx.ultimates_locked(u), "giây 6 hết khóa")
	u.energy = 100.0
	u.attack_cooldown = 0.0
	var r2 := BattleCombat.tick_attack(u, 0.1, 1.0, ctx)
	_check(r2 != null and r2.is_ability, "hết khóa thì thi triển được chiêu cuối")
	_release([u, foe])
	ctx.release()


func _test_masks_off() -> void:
	var team := _arena(["ke_toan_vien"], [0])
	var ctx := BattleContext.new(_config, 1)
	_check(not ctx.masks_disabled, "mặc định mặt nạ hoạt động")
	var runner := BattleRunner.new(ctx, team[0], team[1])
	runner.hooks = [BossRules.MasksOff.new()]
	runner.start()
	_check(ctx.masks_disabled, "luật Tổng biên tập tắt mặt nạ")
	_release(team[0] + team[1])


func _boss_flow(stage: int, run: RunState, player_units: Array) -> RoomFlow:
	for u: BattleUnit in player_units:
		run.add_unit(u)
	var spec := TestSpecs.boss(_plan, stage)
	var flow := RoomFlow.new(run, spec, _config)
	flow.unit_db = _db
	flow.set_field(player_units)
	flow.start_battle(EnemyGenerator.generate(_rules, _db, spec))
	return flow


func _test_tax() -> void:
	# thắng: hoàn thuế
	var run := RunState.new(_rules, 1)
	run.add_ink(850)  # 1000
	var strong := _player("luat_su")
	strong.max_hp = 1.0e7
	strong.attack = 1.0e5
	var flow := _boss_flow(4, run, [strong])
	_check(flow.tax_paid == 50 and run.ink == 950, "vào boss ải 4 bị thu thuế 5%% (50 trên 1000)")
	flow.run_battle_to_end()
	_check(flow.player_won(), "đội siêu mạnh thắng boss")
	flow.settle()
	_check(flow.tax_refunded == 50, "thắng thì hoàn thuế")
	_check(run.ink == 1000 + 640 + flow.report.recovery, "ví = 1000 + lương boss ải 4 (320×2) + thu hồi, thuế đã hoàn")
	flow.release()
	run.release()
	# thua: mất thuế
	var run2 := RunState.new(_rules, 2)
	run2.add_ink(850)
	var weak := _player("thu_ky_phap_che")
	weak.max_hp = 1.0
	var f2 := _boss_flow(4, run2, [weak])
	_check(f2.tax_paid == 50, "thu thuế như nhau khi vào")
	f2.run_battle_to_end()
	f2.settle()
	_check(not f2.player_won() and f2.tax_refunded == 0, "thua thì không hoàn thuế")
	_check(run2.ink == 950 - f2.penalty.ink_lost, "ví sau thua = 950 trừ phần mất mực do thua")
	f2.release()
	run2.release()
	# boss khác không thu thuế
	var run3 := RunState.new(_rules, 3)
	var f3 := _boss_flow(1, run3, [_tough(_player("luat_su"))])
	_check(f3.tax_paid == 0 and run3.ink == 150, "boss ải 1 không thu thuế")
	f3.run_battle_to_end()
	f3.settle()
	f3.release()
	run3.release()


func _test_summon() -> void:
	var spec := TestSpecs.boss(_plan, 5)
	var e := EnemyGenerator.generate(_rules, _db, spec)
	var boss := BossRules.find_boss(e)
	var p: Array = [_tough(_player("ke_toan_vien"))]
	FormationGrid.auto_layout(p, BattleUnit.Side.PLAYER)
	FormationGrid.auto_layout(e, BattleUnit.Side.ENEMY)
	var hooks := BossRules.make_hooks(_rules, spec, _db, e)
	var runner := BattleRunner.new(BattleContext.new(_config, 1), p, e)
	runner.hooks = hooks
	runner.start()
	var count_before := runner.ctx.units.size()
	runner.step(0.1)
	var summon: BossRules.Summon = hooks[0]
	_check(not summon.summoned and runner.ctx.units.size() == count_before, "máu boss còn đầy thì chưa triệu hồi")
	boss.hp = boss.max_hp * 0.51
	runner.step(0.1)
	_check(not summon.summoned, "còn 51%% máu thì chưa triệu hồi")
	boss.hp = boss.max_hp * 0.49
	runner.step(0.1)
	_check(summon.summoned and summon.summons.size() == 3, "dưới 50%% máu triệu hồi 3 Nhân viên Vô diện")
	_check(runner.ctx.units.size() == count_before + 3, "quân triệu hồi vào trận")
	for u: BattleUnit in summon.summons:
		_check(u.side == BattleUnit.Side.ENEMY and u.alive and u.data.id == "nhan_vien_vo_dien", "quân triệu hồi đúng phe và loại")
		_check(absf(u.max_hp - 250.0 * 1.3) < 0.01 and _near(u.hp, u.max_hp), "quân triệu hồi nhân hệ số ải 5, đầy máu")
		_check(u.ink_value == 0, "quân triệu hồi không cho mực thu hồi")
		_check(runner.ctx.units.has(u), "có trong danh sách quân của trận")
	runner.step(0.1)
	_check(runner.ctx.units.size() == count_before + 3, "chỉ triệu hồi một lần")
	# kết quả trận gồm cả quân triệu hồi, và không cộng vào thu hồi
	boss.hp = 1.0
	p[0].attack = 1.0e6
	var res := runner.run_to_end()
	var total := res.enemy_dead.size() + res.enemy_survivors.size()
	_check(total == count_before - p.size() + 3, "kết quả trận tính cả quân triệu hồi (%d)" % total)
	var run := RunState.new(_rules, 1)
	var rep := RoomEconomy.settle(run, spec, res)
	var expect_value := 0
	for u: BattleUnit in res.enemy_dead:
		expect_value += u.data.gia if u.data.cap < 4 and u.data.cap > 0 else (200 if u.data.cap == 4 else 0)
	_check(rep.enemy_dead_value == expect_value, "giá trị thu hồi không tính quân triệu hồi (%d)" % rep.enemy_dead_value)
	_release(p + e + summon.summons)
	# boss chết trước khi triệu hồi: không triệu hồi
	var e2 := EnemyGenerator.generate(_rules, _db, spec)
	var boss2 := BossRules.find_boss(e2)
	var s2 := BossRules.Summon.new(boss2, _db.get_unit("nhan_vien_vo_dien"), 1.5)
	boss2.hp = 0.0
	var p2: Array = [_tough(_player("ke_toan_vien"))]
	var r2 := BattleRunner.new(BattleContext.new(_config, 1), p2, e2)
	s2.on_step(r2, 0.1)
	_check(not s2.summoned, "boss đã chết thì không triệu hồi")
	_release(p2 + e2)


func _test_smoke_all_bosses() -> void:
	# Đội 4 quân cấp 2 đánh từng boss: trận phải chạy xong, luật không làm hỏng trận.
	for st in range(1, 6):
		var run := RunState.new(_rules, 70 + st)
		var flow := _boss_flow(st, run, [_player("thu_quy"), _player("bao_ve_tuan_tra"), _player("chuyen_vien_truyen_thong"), _player("luat_su")])
		flow.synergy_table = null
		flow.run_battle_to_end()
		_check(flow.state == RoomFlow.State.SETTLEMENT, "ải %d: trận boss kết thúc" % st)
		_check(flow.result.duration <= 60.5, "ải %d: trong giới hạn thời gian" % st)
		flow.settle()
		flow.release()
		run.release()
