extends SceneTree
## Kiểm tra bản tính thất đại tội, chạy: godot --headless --script res://scripts/tests/test_unit_trait.gd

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
	_expect(UnitTrait.ids().size() == 7, "đủ bảy tội")
	# gán bản tính: có, đủ loại, lặp lại được theo seed
	var seen := {}
	var run := RunState.new(rules, 3)
	var run_b := RunState.new(rules, 3)
	for i in 70:
		var u := BattleUnit.new(db.by_tier(1)[i % db.by_tier(1).size()], BattleUnit.Side.PLAYER)
		var w := BattleUnit.new(db.by_tier(1)[i % db.by_tier(1).size()], BattleUnit.Side.PLAYER)
		run.add_unit(u)
		run_b.add_unit(w)
		seen[u.trait_id] = true
		_expect(UnitTrait.DATA.has(u.trait_id) and u.trait_id == w.trait_id, "bản tính hợp lệ và lặp lại được")
	_expect(seen.size() == 7 and run.traits_assigned == 70, "70 quân ra đủ 7 bản tính")
	var enemy := BattleUnit.new(db.by_tier(1)[0], BattleUnit.Side.ENEMY)
	RunState.new(rules, 1).add_unit(enemy)
	_expect(enemy.trait_id == "", "địch không có bản tính")
	# lưu/đọc
	var back := SaveData.from_dict(JSON.parse_string(JSON.stringify(SaveData.to_dict(run))), rules, db)
	_expect(back != null and back.traits_assigned == 70 and back.roster[5].trait_id == run.roster[5].trait_id, "bản tính qua lưu/đọc")
	# hiệu ứng từng tính: cộng rồi hoàn lại đúng
	for id in UnitTrait.ids():
		var u := BattleUnit.new(db.by_tier(2)[0], BattleUnit.Side.PLAYER)
		u.trait_id = id
		var e := BattleUnit.new(db.by_tier(2)[1], BattleUnit.Side.ENEMY)
		e.trait_id = "kieu_ngao"   # địch có cũng không bị tác động
		var a0 := u.attack
		var s0 := u.attack_speed
		var h0 := u.max_hp
		var g0 := u.armor
		var en0 := u.energy_gain_scale
		var d0 := u.dodge_chance
		var ea := e.attack
		var runner := BattleRunner.new(BattleContext.new(BattleConfig.new()), [u], [e])
		var fx := TraitEffects.new()
		fx.on_start(runner)
		var changed := not (is_equal_approx(u.attack, a0) and is_equal_approx(u.attack_speed, s0) and is_equal_approx(u.max_hp, h0) and is_equal_approx(u.armor, g0) and is_equal_approx(u.energy_gain_scale, en0) and is_equal_approx(u.dodge_chance, d0))
		_expect(changed or id == "tham_lam", "%s đổi chỉ số" % id)
		_expect(is_equal_approx(e.attack, ea), "địch không đổi")
		fx.revert()
		_expect(is_equal_approx(u.attack, a0) and is_equal_approx(u.attack_speed, s0) and is_equal_approx(u.max_hp, h0) and is_equal_approx(u.armor, g0) and is_equal_approx(u.energy_gain_scale, en0) and is_equal_approx(u.dodge_chance, d0), "%s hoàn lại đúng" % id)
	# tham lam: tiền lương
	var g := BattleUnit.new(db.by_tier(1)[0], BattleUnit.Side.PLAYER)
	g.trait_id = "tham_lam"
	var h := BattleUnit.new(db.by_tier(1)[1], BattleUnit.Side.PLAYER)
	h.trait_id = "tham_lam"
	h.hp = 0.0
	_expect(UnitTrait.greedy_alive([g, h]) == 1, "chỉ tính quân tham lam còn sống")
	# gộp sao giữ bản tính
	var mr := RunState.new(rules, 9)
	var first := BattleUnit.new(db.by_tier(1)[0], BattleUnit.Side.PLAYER)
	mr.add_unit(first)
	mr.add_unit(BattleUnit.new(db.by_tier(1)[0], BattleUnit.Side.PLAYER))
	mr.add_unit(BattleUnit.new(db.by_tier(1)[0], BattleUnit.Side.PLAYER))
	var done := UnitMerge.auto_merge(mr)
	_expect(done.size() == 1 and mr.roster.size() == 1 and UnitTrait.DATA.has(mr.roster[0].trait_id) and mr.traits_assigned == 4, "gộp sao quay lại bản tính ngẫu nhiên")
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
