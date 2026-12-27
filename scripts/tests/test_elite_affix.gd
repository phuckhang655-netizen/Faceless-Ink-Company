extends SceneTree
## Kiểm tra tiền tố địch tinh nhuệ, chạy: godot --headless --script res://scripts/tests/test_elite_affix.gd

var _failures := 0
var _checks := 0


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _init() -> void:
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	for seed in 12:
		var plan := RunPlan.generate(rules, seed)
		for stage in range(1, 6):
			var elite := TestSpecs.elite(plan, stage, rules)
			var a := EnemyGenerator.generate(rules, db, elite)
			var b := EnemyGenerator.generate(rules, db, elite)
			var tagged: Array = []
			for u: BattleUnit in a:
				if u.prefix != "":
					tagged.append(u.prefix)
			_expect(tagged.size() == EliteAffix.count_for(stage), "ải %d có %d quân tiền tố (có %d)" % [stage, EliteAffix.count_for(stage), tagged.size()])
			var uniq := {}
			for t in tagged:
				uniq[t] = true
			_expect(uniq.size() == tagged.size(), "các tiền tố khác nhau")
			var same := a.size() == b.size()
			for i in a.size():
				same = same and a[i].prefix == b[i].prefix and a[i].data.id == b[i].data.id and is_equal_approx(a[i].attack, b[i].attack)
			_expect(same, "cùng phòng cùng kết quả")
			var normal := TestSpecs.find_type(plan, stage, RoomSpec.Type.BATTLE)
			if normal != null:
				for u: BattleUnit in EnemyGenerator.generate(rules, db, normal):
					_expect(u.prefix == "", "trận thường không có tiền tố")
	var u := BattleUnit.new(db.by_tier(1)[0], BattleUnit.Side.ENEMY)
	var atk := u.attack
	EliteAffix.apply_to(u, "hung_han")
	_expect(is_equal_approx(u.attack, atk * 1.3) and u.prefix == "hung_han", "hung hãn +30% sát thương")
	var g := BattleUnit.new(db.by_tier(1)[0], BattleUnit.Side.ENEMY)
	EliteAffix.apply_to(g, "gai_goc")
	_expect(g.reflect_ratio == 0.2, "gai góc phản 20%")
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
