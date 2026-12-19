extends SceneTree
## Kiểm tra việc 1.7 (Chốt sổ, Hoàn ứng, Chiến dịch, Chốt cổng), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_abilities_1.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _made: Array = []


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_test_registration()
	_test_chot_so()
	_test_hoan_ung()
	_test_chien_dich()
	_test_chot_cong()
	for u: BattleUnit in _made:
		u.release_refs()
	_made.clear()
	AbilityRegistry.clear()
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


func _ctx(units: Array) -> BattleContext:
	var ctx := BattleContext.new(BattleConfig.from_dict(_db.config), 1)
	for u in units:
		ctx.add_unit(u)
	return ctx


func _test_registration() -> void:
	for id in ["ke_toan_vien", "thu_quy", "nhan_vien_marketing", "bao_ve_ca_dem"]:
		_check(AbilityRegistry.has_ability(id), "%s phải có chiêu đã đăng ký" % id)
	# Đủ năng lượng thì lượt đánh kế tiếp thi triển đúng chiêu của quân.
	var kt := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2.ZERO)
	var foe := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(0.5, 0))
	foe.hp = 1.0e9
	kt.target = foe
	var ctx := _ctx([kt, foe])
	kt.energy = 100.0
	kt.attack_cooldown = 0.0
	var r := BattleCombat.tick_attack(kt, 0.1, 1.0, ctx)
	_check(r != null and r.is_ability, "Kế toán viên đầy năng lượng phải thi triển chiêu")
	_check(kt.has_effect("chot_so"), "chiêu đăng ký cho Kế toán viên phải là Chốt sổ")


func _test_chot_so() -> void:
	var kt := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2.ZERO)  # giáp 15%
	var ctx := _ctx([kt])
	AbilityLibrary.chot_so(kt, ctx)
	_check(_near(kt.damage_taken_scale, 0.6), "Chốt sổ phải giảm 40% sát thương nhận")
	var dealt := kt.take_damage(100.0)
	_check(_near(dealt, 51.0), "100 sát thương: x0,6 rồi giáp 15%% còn 51, thực tế %f" % dealt)
	ctx.advance(3.9)
	_check(kt.has_effect("chot_so"), "Chốt sổ còn hiệu lực sau 3,9 giây")
	ctx.advance(0.2)
	_check(not kt.has_effect("chot_so") and _near(kt.damage_taken_scale, 1.0), "Chốt sổ hết sau 4 giây")
	AbilityLibrary.chot_so(kt, ctx)
	AbilityLibrary.chot_so(kt, ctx)
	_check(_near(kt.damage_taken_scale, 0.6) and kt.effects.size() == 1, "dùng hai lần không được cộng dồn thành 0,36")


func _test_hoan_ung() -> void:
	var tq := _unit("thu_quy", BattleUnit.Side.PLAYER, Vector2.ZERO)        # máu tối đa 540
	var kt := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-1, 0))  # 395
	var ls := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(-2, 0))       # 500
	var foe := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(3, 0))
	foe.hp = 10.0  # kẻ địch yếu nhất, không được hồi
	var ctx := _ctx([tq, kt, ls, foe])
	kt.hp = 100.0
	ls.hp = 300.0
	AbilityLibrary.hoan_ung(tq, ctx)
	_check(_near(kt.hp, 100.0 + 0.3 * 395.0), "phải hồi 30%% máu tối đa cho đồng minh yếu nhất, thực tế %f" % kt.hp)
	_check(_near(ls.hp, 300.0) and _near(foe.hp, 10.0), "không hồi cho người khác hay kẻ địch")
	# Không vượt máu tối đa.
	kt.hp = 380.0
	ls.hp = ls.max_hp
	AbilityLibrary.hoan_ung(tq, ctx)
	_check(_near(kt.hp, 395.0), "hồi không vượt máu tối đa")
	# Chọn theo tỉ lệ máu chứ không theo máu tuyệt đối: 400/500 = 80% yếu hơn 380/395 = 96%.
	kt.hp = 380.0
	ls.hp = 400.0
	AbilityLibrary.hoan_ung(tq, ctx)
	_check(_near(kt.hp, 380.0) and _near(ls.hp, 500.0), "phải chọn người có tỉ lệ máu thấp nhất")
	# Chính mình yếu nhất thì tự hồi.
	kt.hp = kt.max_hp
	ls.hp = ls.max_hp
	tq.hp = 100.0
	AbilityLibrary.hoan_ung(tq, ctx)
	_check(_near(tq.hp, 100.0 + 0.3 * 540.0), "người thi triển tự hồi khi mình yếu nhất")
	# Đồng minh đã chết bị bỏ qua, chọn người yếu nhất còn sống.
	ls.hp = 0.0
	tq.hp = tq.max_hp
	kt.hp = 200.0
	AbilityLibrary.hoan_ung(tq, ctx)
	_check(_near(kt.hp, 200.0 + 0.3 * 395.0) and _near(ls.hp, 0.0), "bỏ qua đồng minh đã chết")


func _test_chien_dich() -> void:
	var mk := _unit("nhan_vien_marketing", BattleUnit.Side.PLAYER, Vector2(0, 0))
	var a := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-1, 0))
	var b := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(-2, 0.5))
	var c := _unit("thu_quy", BattleUnit.Side.PLAYER, Vector2(-5, 0))
	var foe := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(0.5, 0))
	var ctx := _ctx([mk, a, b, c, foe])
	AbilityLibrary.chien_dich(mk, ctx)
	_check(_near(a.attack_speed_scale, 1.3) and _near(b.attack_speed_scale, 1.3), "2 đồng minh gần nhất được +30% tốc đánh")
	_check(_near(c.attack_speed_scale, 1.0), "đồng minh thứ ba ở xa không được buff")
	_check(_near(mk.attack_speed_scale, 1.0), "người thi triển không tự buff")
	_check(_near(foe.attack_speed_scale, 1.0), "kẻ địch không được buff")
	_check(_near(a.current_attack_speed(), 0.8 * 1.3), "tốc đánh hiện tại phải tính buff")
	ctx.advance(4.1)
	_check(_near(a.attack_speed_scale, 1.0) and _near(b.attack_speed_scale, 1.0), "buff hết sau 4 giây")
	# Chỉ có một đồng minh.
	var solo := _unit("nhan_vien_marketing", BattleUnit.Side.PLAYER, Vector2.ZERO)
	var only := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-1, 0))
	var ctx2 := _ctx([solo, only])
	AbilityLibrary.chien_dich(solo, ctx2)
	_check(_near(only.attack_speed_scale, 1.3), "chỉ có một đồng minh thì buff một người")
	# Không có đồng minh nào: không lỗi.
	var alone := _unit("nhan_vien_marketing", BattleUnit.Side.PLAYER, Vector2.ZERO)
	AbilityLibrary.chien_dich(alone, _ctx([alone]))
	_check(alone.effects.is_empty(), "không có đồng minh thì không có hiệu ứng nào")
	# Đồng minh đã chết không được buff.
	var dead := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(-0.5, 0))
	dead.hp = 0.0
	var live := _unit("thu_quy", BattleUnit.Side.PLAYER, Vector2(-3, 0))
	var m2 := _unit("nhan_vien_marketing", BattleUnit.Side.PLAYER, Vector2.ZERO)
	AbilityLibrary.chien_dich(m2, _ctx([m2, dead, live]))
	_check(dead.effects.is_empty() and _near(live.attack_speed_scale, 1.3), "bỏ qua đồng minh đã chết")
	# Cùng khoảng cách: giữ thứ tự trong danh sách.
	var m3 := _unit("nhan_vien_marketing", BattleUnit.Side.PLAYER, Vector2.ZERO)
	var t1 := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-1, 0))
	var t2 := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(1, 0))
	var t3 := _unit("thu_quy", BattleUnit.Side.PLAYER, Vector2(0, 1))
	AbilityLibrary.chien_dich(m3, _ctx([m3, t1, t2, t3]))
	_check(t1.has_effect("chien_dich") and t2.has_effect("chien_dich") and not t3.has_effect("chien_dich"), "bằng khoảng cách thì chọn theo thứ tự danh sách")


func _test_chot_cong() -> void:
	var guard := _unit("bao_ve_ca_dem", BattleUnit.Side.PLAYER, Vector2(-1.5, 0))
	var decoy := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(0.4, 0))
	var e1 := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(1, 0))
	var e2 := _unit("thu_quy", BattleUnit.Side.ENEMY, Vector2(4, 1))
	var e3 := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(2, 0))
	e3.hp = 0.0
	var ctx := _ctx([guard, decoy, e1, e2, e3])
	var foes_of_enemy: Array = [guard, decoy]
	_check(BattleMovement.choose_target(e1, foes_of_enemy) == decoy, "trước khi khiêu khích, e1 nhắm quân gần nhất")
	AbilityLibrary.chot_cong(guard, ctx)
	_check(e1.forced_target == guard and e2.forced_target == guard, "mọi kẻ địch còn sống phải bị khiêu khích")
	_check(e3.forced_target == null and e3.effects.is_empty(), "kẻ địch đã chết bị bỏ qua")
	_check(guard.forced_target == null and decoy.forced_target == null, "quân mình không bị ảnh hưởng")
	BattleMovement.update_target(e1, foes_of_enemy)
	BattleMovement.update_target(e2, foes_of_enemy)
	_check(e1.target == guard and e2.target == guard, "kẻ địch phải nhắm Bảo vệ dù có quân gần hơn")
	ctx.advance(2.9)
	_check(e1.forced_target == guard, "khiêu khích còn hiệu lực sau 2,9 giây")
	ctx.advance(0.2)
	_check(e1.forced_target == null and e2.forced_target == null, "khiêu khích hết sau 3 giây")
	_check(BattleMovement.choose_target(e1, foes_of_enemy) == decoy, "hết khiêu khích thì chọn lại quân gần nhất")
	# Dùng lại làm mới, không chồng hiệu ứng.
	AbilityLibrary.chot_cong(guard, ctx)
	ctx.advance(2.0)
	AbilityLibrary.chot_cong(guard, ctx)
	_check(e1.effects.size() == 1, "dùng lại không được chồng hiệu ứng")
	ctx.advance(2.0)
	_check(e1.forced_target == guard, "làm mới phải kéo dài thời hạn")
	# Hai Bảo vệ: người dùng sau cùng được ưu tiên.
	var guard2 := _unit("bao_ve_ca_dem", BattleUnit.Side.PLAYER, Vector2(-2, 1))
	ctx.add_unit(guard2)
	AbilityLibrary.chot_cong(guard2, ctx)
	_check(e1.forced_target == guard2, "Bảo vệ dùng sau cùng được ưu tiên")
	ctx.advance(3.1)
	_check(e1.forced_target == null, "hết hạn thì không còn khiêu khích nào")
	# Bảo vệ chết: kẻ địch quay về chọn gần nhất.
	AbilityLibrary.chot_cong(guard, ctx)
	guard.hp = 0.0
	_check(BattleMovement.choose_target(e1, [decoy]) == decoy, "Bảo vệ chết thì kẻ địch chọn lại mục tiêu")
