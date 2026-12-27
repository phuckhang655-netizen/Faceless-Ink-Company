extends SceneTree
## Kiểm tra "Quyết định của sếp", chạy: godot --headless --script res://scripts/tests/test_boss_order.gd

var _failures := 0
var _checks := 0


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _make(db: UnitDatabase) -> BattleRunner:
	var ctx := BattleContext.new(BattleConfig.new())
	var p: Array = []
	var e: Array = []
	for i in 3:
		p.append(BattleUnit.new(db.by_tier(2)[i], BattleUnit.Side.PLAYER))
		e.append(BattleUnit.new(db.by_tier(2)[i], BattleUnit.Side.ENEMY))
	FormationGrid.auto_layout(p, BattleUnit.Side.PLAYER)
	FormationGrid.auto_layout(e, BattleUnit.Side.ENEMY)
	var r := BattleRunner.new(ctx, p, e)
	r.start()
	return r


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var r := _make(db)
	_expect(not BossOrder.issue("khong_co", r), "lệnh lạ bị từ chối")
	_expect(not BossOrder.issue("tang_ca", null), "không có trận thì từ chối")
	_expect(BossOrder.issue("tang_ca", r), "tăng ca được ra")
	for u: BattleUnit in r.ctx.units:
		if u.side == BattleUnit.Side.PLAYER:
			_expect(is_equal_approx(u.attack_speed_scale, BossOrder.ATTACK_SPEED_FACTOR), "quân ta nhanh hơn")
		else:
			_expect(is_equal_approx(u.attack_speed_scale, 1.0), "địch không đổi")
	var r2 := _make(db)
	for u: BattleUnit in r2.ctx.units:
		if u.side == BattleUnit.Side.PLAYER:
			u.hp = u.max_hp * 0.2
	BossOrder.issue("tiep_te", r2)
	for u: BattleUnit in r2.ctx.units:
		if u.side == BattleUnit.Side.PLAYER:
			_expect(is_equal_approx(u.hp, u.max_hp * 0.5), "hồi 30%")
	var r3 := _make(db)
	BossOrder.issue("tu_thu", r3)
	var u3: BattleUnit = r3.ctx.units[0] if r3.ctx.units[0].side == BattleUnit.Side.PLAYER else r3.ctx.units[3]
	_expect(is_equal_approx(u3.damage_taken_scale, BossOrder.DAMAGE_TAKEN_FACTOR), "cố thủ giảm sát thương nhận")
	r3.run_to_end()
	_expect(not BossOrder.issue("tang_ca", r3), "hết trận thì không ra lệnh")
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
