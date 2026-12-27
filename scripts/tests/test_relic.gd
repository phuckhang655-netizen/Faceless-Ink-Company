extends SceneTree
## Kiểm tra di vật, chạy: godot --headless --script res://scripts/tests/test_relic.gd

var _failures := 0
var _checks := 0


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	# phần thưởng
	var relic_boss := 0
	var relic_elite := 0
	for seed in 40:
		var run := RunState.new(rules, seed)
		var plan := RunPlan.generate(rules, seed)
		for st in [2, 4]:
			var r := RoomRewards.generate(run, cat, db, TestSpecs.boss(plan, st))
			_expect(r.kind == RoomRewards.Kind.RELIC and r.options.size() == 3, "boss ải %d cho di vật" % st)
		for st in [1, 3]:
			_expect(RoomRewards.generate(run, cat, db, TestSpecs.boss(plan, st)).kind != RoomRewards.Kind.RELIC, "boss ải %d không cho di vật" % st)
		var e := RoomRewards.generate(run, cat, db, TestSpecs.elite(plan, 1, rules))
		if e.kind == RoomRewards.Kind.RELIC:
			relic_elite += 1
	_expect(relic_elite > 3 and relic_elite < 20, "tinh nhuệ cho di vật khoảng 25%% (%d/40)" % relic_elite)
	var run := RunState.new(rules, 5)
	var plan := RunPlan.generate(rules, 5)
	var rw := RoomRewards.generate(run, cat, db, TestSpecs.boss(plan, 2))
	_expect(RoomRewards.claim(run, cat, db, rw, "khong_co") == RoomRewards.Result.INVALID, "di vật lạ bị từ chối")
	var pick: String = rw.options[0]
	_expect(RoomRewards.claim(run, cat, db, rw, pick) == RoomRewards.Result.OK and run.relics == [pick], "nhận di vật")
	# lưu/đọc
	var back := SaveData.from_dict(JSON.parse_string(JSON.stringify(SaveData.to_dict(run))), rules, db)
	_expect(back != null and back.relics == [pick], "di vật qua lưu/đọc")
	# kinh tế
	var r2 := RunState.new(rules, 6)
	_expect(is_equal_approx(Relic.wage_factor(r2), 1.0) and Relic.recovery_bonus(r2) == 0.0, "chưa có di vật thì không đổi")
	r2.relics = ["but_may_vang", "may_tinh_tien"]
	_expect(is_equal_approx(Relic.wage_factor(r2), 1.15) and is_equal_approx(Relic.recovery_bonus(r2), 0.05), "lương và thu hồi")
	# chiến đấu: cộng rồi hoàn lại đúng
	var r3 := RunState.new(rules, 7)
	r3.relics = Relic.ids()
	var u := BattleUnit.new(db.by_tier(2)[0], BattleUnit.Side.PLAYER)
	var e2 := BattleUnit.new(db.by_tier(2)[1], BattleUnit.Side.ENEMY)
	var a0 := u.attack
	var s0 := u.attack_speed
	var h0 := u.max_hp
	var g0 := u.armor
	var ctx := BattleContext.new(BattleConfig.new())
	var runner := BattleRunner.new(ctx, [u], [e2])
	var fx := RelicEffects.new(r3)
	fx.on_start(runner)
	_expect(is_equal_approx(u.attack, a0 * 1.1) and is_equal_approx(u.attack_speed, s0 * 1.1) and is_equal_approx(u.max_hp, h0 * 1.1), "chỉ số tăng")
	_expect(u.armor > g0 and e2.attack == db.by_tier(2)[1].sat_thuong, "giáp tăng, địch không đổi")
	fx.revert()
	_expect(is_equal_approx(u.attack, a0) and is_equal_approx(u.attack_speed, s0) and is_equal_approx(u.max_hp, h0) and is_equal_approx(u.armor, g0), "hoàn lại đúng")
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
