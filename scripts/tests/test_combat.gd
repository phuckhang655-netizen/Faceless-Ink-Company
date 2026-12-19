extends SceneTree
## Kiểm tra việc 1.5 (đánh thường và công thức sát thương), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_combat.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _made: Array = []


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	_test_damage_formula()
	_test_cooldown()
	_test_range_and_death()
	_test_modifiers()
	_test_duel()
	for u: BattleUnit in _made:
		u.release_refs()
	_made.clear()
	_db = null
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


func _unit(id: String, side: int, pos: Vector2) -> BattleUnit:
	var u := BattleUnit.new(_db.get_unit(id), side)
	u.position = pos
	_made.append(u)
	return u


## Hai quân đứng sát nhau, đã đặt mục tiêu cho nhau.
func _pair(a_id: String, b_id: String) -> Array:
	var a := _unit(a_id, BattleUnit.Side.PLAYER, Vector2(0, 0))
	var b := _unit(b_id, BattleUnit.Side.ENEMY, Vector2(0.5, 0))
	a.target = b
	b.target = a
	return [a, b]


func _test_damage_formula() -> void:
	var p := _pair("nhan_vien_marketing", "bao_ve_ca_dem")  # công 33 vs giáp 20%
	var atk: BattleUnit = p[0]
	var def: BattleUnit = p[1]
	var r := BattleCombat.strike(atk, def)
	_check(_near(r.raw_damage, 33.0), "sát thương thô phải bằng công, thực tế %f" % r.raw_damage)
	_check(_near(r.dealt_damage, 26.4), "33 qua giáp 20%% phải còn 26,4, thực tế %f" % r.dealt_damage)
	_check(_near(def.hp, 450.0 - 26.4), "máu phải giảm đúng sát thương thực")
	_check(not r.killed and not r.blocked, "đòn thường không giết và không bị chặn")
	r = BattleCombat.strike(atk, def, 1.5)
	_check(_near(r.raw_damage, 49.5), "hệ số 1,5 phải nhân sát thương thô")
	_check(_near(r.dealt_damage, 39.6), "49,5 qua giáp 20%% phải còn 39,6")


func _test_cooldown() -> void:
	var p := _pair("ke_toan_vien", "bao_ve_ca_dem")  # tốc đánh 0,8 => 1,25 giây một đòn
	var a: BattleUnit = p[0]
	a.attack_cooldown = 0.5
	_check(BattleCombat.tick_attack(a, 0.3) == null, "còn hồi đánh thì chưa đánh")
	_check(_near(a.attack_cooldown, 0.2), "hồi đánh phải giảm theo thời gian")
	var r := BattleCombat.tick_attack(a, 0.3)
	_check(r != null, "hết hồi đánh thì phải đánh")
	_check(_near(a.attack_cooldown, 1.15), "sau đòn, hồi đánh = phần dư âm + 1,25, thực tế %f" % a.attack_cooldown)
	# Nhịp đánh dài hạn: 10 giây, tốc đánh 0,8, khoảng 8 đòn.
	var c := _pair("ke_toan_vien", "bao_ve_ca_dem")
	var attacker: BattleUnit = c[0]
	var dummy: BattleUnit = c[1]
	dummy.hp = 1.0e9
	dummy.max_hp = 1.0e9
	var hits := 0
	for i in 100:
		if BattleCombat.tick_attack(attacker, 0.1) != null:
			hits += 1
	_check(hits >= 7 and hits <= 9, "10 giây tốc đánh 0,8 phải khoảng 8 đòn, thực tế %d" % hits)
	# Buff tốc đánh và làm chậm.
	var d := _pair("ke_toan_vien", "bao_ve_ca_dem")
	var fast: BattleUnit = d[0]
	fast.attack_speed_scale = 1.3
	fast.attack_cooldown = 0.0
	BattleCombat.tick_attack(fast, 0.0)
	_check(_near(fast.attack_cooldown, 1.0 / (0.8 * 1.3)), "buff tốc đánh phải rút ngắn hồi đánh")
	var slow := _pair("ke_toan_vien", "bao_ve_ca_dem")[0] as BattleUnit
	slow.attack_speed_scale = 0.7
	slow.attack_cooldown = 0.0
	BattleCombat.tick_attack(slow, 0.0)
	_check(_near(slow.attack_cooldown, 1.0 / (0.8 * 0.7)), "làm chậm phải kéo dài hồi đánh")


func _test_range_and_death() -> void:
	var a := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(0, 0))
	var b := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(5, 0))
	a.target = b
	a.attack_cooldown = 0.7
	_check(BattleCombat.tick_attack(a, 0.5) == null, "ngoài tầm thì không đánh")
	_check(_near(a.attack_cooldown, 0.7), "ngoài tầm thì hồi đánh không giảm")
	b.position = Vector2(0.5, 0)
	b.hp = 10.0
	a.attack_cooldown = 0.0
	var r := BattleCombat.tick_attack(a, 0.1)
	_check(r != null and r.killed and not b.alive, "đòn kết liễu phải báo killed")
	a.attack_cooldown = 0.0
	_check(BattleCombat.tick_attack(a, 0.1) == null, "mục tiêu đã chết thì không đánh nữa")
	var dead := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(0, 0))
	var alive := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(0.5, 0))
	dead.target = alive
	dead.hp = 0.0
	_check(BattleCombat.tick_attack(dead, 0.1) == null and _near(alive.hp, alive.max_hp), "quân đã chết không đánh được")


func _test_modifiers() -> void:
	var p := _pair("nhan_vien_marketing", "luat_su")  # Luật sư giáp 0
	var atk: BattleUnit = p[0]
	var def: BattleUnit = p[1]
	def.damage_taken_scale = 0.6
	var r := BattleCombat.strike(atk, def)
	_check(_near(r.dealt_damage, 19.8), "giảm 40%% sát thương nhận: 33 x 0,6 = 19,8, thực tế %f" % r.dealt_damage)
	def.damage_taken_scale = 1.0
	var hp_before := def.hp
	def.shield_charges = 1
	r = BattleCombat.strike(atk, def)
	_check(r.blocked and _near(r.dealt_damage, 0.0) and _near(def.hp, hp_before), "khiên phải chặn hoàn toàn một đòn")
	_check(def.shield_charges == 0, "khiên phải mất sau khi chặn")
	r = BattleCombat.strike(atk, def)
	_check(not r.blocked and _near(r.dealt_damage, 33.0), "đòn sau khiên mất phải trúng bình thường")


## Hai tank đấu tay đôi tới chết, kiểm tra tổng thể di chuyển + đánh thường.
func _test_duel() -> void:
	var a := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-1.5, 0))
	var b := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(1.5, 0))
	var both: Array = [a, b]
	var t := 0.0
	var dt := 0.1
	while t < 120.0 and a.alive and b.alive:
		t += dt
		for u: BattleUnit in both:
			if not u.alive:
				continue
			var foe: BattleUnit = b if u == a else a
			BattleMovement.update_target(u, [foe])
			if BattleMovement.step(u, dt):
				BattleCombat.tick_attack(u, dt)
	_check(a.alive != b.alive, "tay đôi phải có đúng một bên thắng")
	_check(b.alive, "Bảo vệ ca đêm (giáp cao, sát thương thực cao hơn) phải thắng Kế toán viên")
	_check(t > 30.0 and t < 50.0, "trận tay đôi kéo dài khoảng 40 giây, thực tế %.1f" % t)
	_check(b.hp > 40.0 and b.hp < 120.0, "người thắng còn khoảng 80 máu, thực tế %.1f" % b.hp)
