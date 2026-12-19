extends SceneTree
## Kiểm tra việc 1.6 (thanh chiêu cuối và hệ thống chiêu), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_ultimate.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _made: Array = []


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	_test_config()
	_test_energy()
	_test_effects()
	_test_taunt()
	_test_registry()
	_test_cast_flow()
	_test_ability_damage_and_context()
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


## Hai quân sát nhau, đã đặt mục tiêu cho nhau.
func _pair(a_id: String, b_id: String) -> Array:
	var a := _unit(a_id, BattleUnit.Side.PLAYER, Vector2(0, 0))
	var b := _unit(b_id, BattleUnit.Side.ENEMY, Vector2(0.5, 0))
	a.target = b
	b.target = a
	return [a, b]


func _test_config() -> void:
	var c := BattleConfig.from_dict(_db.config)
	_check(_near(c.energy_max, 100.0), "energy_max phải là 100")
	_check(_near(c.energy_per_attack, 10.0) and _near(c.energy_per_hit_taken, 5.0), "năng lượng mỗi đòn đánh và mỗi lần trúng đòn phải là 10 và 5")
	_check(_near(c.overtime_start_s, 40.0) and _near(c.overtime_step_s, 5.0), "mốc quá giờ phải là 40 giây, mỗi bước 5 giây")
	_check(_near(c.overtime_damage_step, 0.1) and _near(c.match_time_limit_s, 60.0), "bước tăng sát thương 0,1 và giới hạn 60 giây")
	var d := BattleConfig.from_dict({})
	_check(_near(d.energy_max, 100.0) and _near(d.match_time_limit_s, 60.0), "dictionary rỗng phải giữ giá trị mặc định")


func _test_energy() -> void:
	var p := _pair("nhan_vien_marketing", "bao_ve_ca_dem")
	var a: BattleUnit = p[0]
	var b: BattleUnit = p[1]
	BattleCombat.strike(a, b)
	_check(_near(a.energy, 10.0), "người đánh được cộng 10 năng lượng")
	_check(_near(b.energy, 5.0), "người trúng đòn được cộng 5 năng lượng")
	b.shield_charges = 1
	BattleCombat.strike(a, b)
	_check(_near(a.energy, 20.0), "đánh vào khiên vẫn được cộng năng lượng cho người đánh")
	_check(_near(b.energy, 5.0), "khiên chặn hết thì người trúng đòn không được cộng")
	a.energy = 95.0
	BattleCombat.strike(a, b)
	_check(_near(a.energy, 100.0), "năng lượng không vượt mức tối đa")
	var cfg := BattleConfig.from_dict({"energy_max": 50, "energy_per_attack": 20, "energy_per_hit_taken": 8})
	var q := _pair("nhan_vien_marketing", "bao_ve_ca_dem")
	BattleCombat.strike(q[0], q[1], 1.0, cfg)
	BattleCombat.strike(q[0], q[1], 1.0, cfg)
	BattleCombat.strike(q[0], q[1], 1.0, cfg)
	_check(_near(q[0].energy, 50.0), "cấu hình riêng: 3 đòn x 20 bị chặn ở mức 50")
	_check(_near(q[1].energy, 24.0), "cấu hình riêng: 3 lần trúng đòn x 8 = 24")


func _test_effects() -> void:
	var u := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2.ZERO)
	_check(u.add_effect(StatusEffect.stat_mod("giap", "damage_taken_scale", 0.6, 4.0)), "thêm hiệu ứng hợp lệ phải thành công")
	_check(_near(u.damage_taken_scale, 0.6) and u.has_effect("giap"), "hiệu ứng phải đổi hệ số")
	u.tick_effects(3.9)
	_check(_near(u.damage_taken_scale, 0.6), "chưa hết hạn thì giữ nguyên")
	u.tick_effects(0.2)
	_check(_near(u.damage_taken_scale, 1.0) and not u.has_effect("giap"), "hết hạn phải hoàn lại hệ số")
	# Cùng id không cộng dồn, chỉ làm mới thời gian.
	u.add_effect(StatusEffect.stat_mod("giap", "damage_taken_scale", 0.6, 4.0))
	u.tick_effects(3.0)
	u.add_effect(StatusEffect.stat_mod("giap", "damage_taken_scale", 0.6, 4.0))
	_check(_near(u.damage_taken_scale, 0.6) and u.effects.size() == 1, "cùng id không được nhân hai lần")
	u.tick_effects(3.0)
	_check(u.has_effect("giap"), "làm mới phải kéo dài thời hạn")
	u.tick_effects(1.5)
	_check(_near(u.damage_taken_scale, 1.0), "sau khi hết hạn lần làm mới phải về 1")
	# Khác id thì nhân dồn, xoá hết thì về 1.
	u.add_effect(StatusEffect.stat_mod("a", "attack_speed_scale", 1.3, 10.0))
	u.add_effect(StatusEffect.stat_mod("b", "attack_speed_scale", 0.7, 10.0))
	_check(_near(u.attack_speed_scale, 0.91), "hai hiệu ứng khác id phải nhân dồn: 1,3 x 0,7 = 0,91")
	_check(_near(u.current_attack_speed(), 0.8 * 0.91), "tốc đánh hiện tại phải tính hệ số")
	u.clear_effects()
	_check(_near(u.attack_speed_scale, 1.0) and u.effects.is_empty(), "clear_effects phải hoàn lại tất cả")
	# Hệ số làm chậm di chuyển.
	u.add_effect(StatusEffect.stat_mod("cham", "move_speed_scale", 0.7, 3.0))
	_check(_near(u.move_speed_scale, 0.7), "làm chậm di chuyển 30%")
	u.clear_effects()
	# Hiệu ứng sai.
	var hp_before := u.hp
	_check(not u.add_effect(StatusEffect.stat_mod("bay", "hp", 0.0, 3.0)), "hệ số ngoài danh sách phải bị từ chối")
	_check(_near(u.hp, hp_before) and u.effects.is_empty(), "hiệu ứng bị từ chối không được đổi gì")
	_check(not u.add_effect(StatusEffect.new()), "hiệu ứng rỗng phải bị từ chối")
	# release_refs hoàn lại hiệu ứng.
	u.add_effect(StatusEffect.stat_mod("x", "damage_taken_scale", 0.5, 10.0))
	u.release_refs()
	_check(_near(u.damage_taken_scale, 1.0) and u.effects.is_empty(), "release_refs phải hoàn lại hiệu ứng")


func _test_taunt() -> void:
	var me := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-2, 0))
	var taunter := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(8, 0))
	var close := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(-1.5, 0))
	var pool: Array = [close, taunter]
	me.add_effect(StatusEffect.taunt("khieu_khich", taunter, 3.0))
	_check(me.forced_target == taunter, "khiêu khích phải đặt mục tiêu bắt buộc")
	BattleMovement.update_target(me, pool)
	_check(me.target == taunter, "bị khiêu khích thì nhắm kẻ khiêu khích dù ở xa")
	me.tick_effects(3.1)
	_check(me.forced_target == null, "hết hạn khiêu khích phải gỡ mục tiêu bắt buộc")
	BattleMovement.update_target(me, pool)
	_check(me.target == close, "hết khiêu khích thì quay lại chọn gần nhất")
	# Hết hạn không được gỡ mục tiêu bắt buộc do nguồn khác đặt.
	me.add_effect(StatusEffect.taunt("khieu_khich", taunter, 3.0))
	me.forced_target = close
	me.tick_effects(3.1)
	_check(me.forced_target == close, "không được gỡ mục tiêu bắt buộc đã bị đổi sang nguồn khác")


func _test_registry() -> void:
	AbilityRegistry.clear()
	var ctx := BattleContext.new()
	var u := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2.ZERO)
	_check(not AbilityRegistry.has_ability("ke_toan_vien"), "chưa đăng ký thì không có chiêu")
	_check(not AbilityRegistry.cast(u, ctx), "quân chưa có chiêu thì cast trả về false")
	var calls: Array = []
	AbilityRegistry.register("ke_toan_vien", func(caster: BattleUnit, _c: BattleContext) -> void: calls.append(caster))
	_check(AbilityRegistry.has_ability("ke_toan_vien"), "đăng ký xong phải có chiêu")
	_check(AbilityRegistry.cast(u, ctx) and calls.size() == 1 and calls[0] == u, "cast phải gọi đúng chiêu với đúng người thi triển")
	AbilityRegistry.unregister("ke_toan_vien")
	_check(not AbilityRegistry.has_ability("ke_toan_vien"), "huỷ đăng ký phải xoá chiêu")
	calls.clear()
	AbilityRegistry.clear()


func _test_cast_flow() -> void:
	AbilityRegistry.clear()
	var p := _pair("nhan_vien_marketing", "bao_ve_ca_dem")
	var a: BattleUnit = p[0]
	var dummy: BattleUnit = p[1]
	dummy.hp = 1.0e9
	dummy.max_hp = 1.0e9
	var ctx := BattleContext.new()
	ctx.add_unit(a)
	ctx.add_unit(dummy)
	var casts: Array = []
	AbilityRegistry.register("nhan_vien_marketing", func(caster: BattleUnit, c: BattleContext) -> void:
		casts.append(c.time)
		caster.add_effect(StatusEffect.stat_mod("buff_thu", "attack_speed_scale", 1.3, 4.0)))
	# 10 đòn thường x 10 năng lượng = 100.
	for i in 10:
		a.attack_cooldown = 0.0
		var r := BattleCombat.tick_attack(a, 0.1, 1.0, ctx)
		_check(r != null and not r.is_ability, "đòn thứ %d phải là đòn thường" % (i + 1))
	_check(_near(a.energy, 100.0) and casts.is_empty(), "sau 10 đòn phải đầy năng lượng và chưa thi triển")
	var hp_before := dummy.hp
	a.attack_cooldown = 0.0
	var cast := BattleCombat.tick_attack(a, 0.1, 1.0, ctx)
	_check(cast != null and cast.is_ability, "lượt kế tiếp phải thi triển chiêu cuối")
	_check(casts.size() == 1, "chiêu phải được gọi đúng một lần")
	_check(_near(a.energy, 0.0), "thi triển xong năng lượng về 0")
	_check(_near(dummy.hp, hp_before), "lượt thi triển thay cho đòn thường, không gây thêm sát thương thường")
	_check(cast.target == dummy, "kết quả phải ghi mục tiêu của người thi triển")
	_check(a.has_effect("buff_thu") and _near(a.attack_speed_scale, 1.3), "chiêu đã gây hiệu ứng lên người thi triển")
	# Hồi đánh sau chiêu tính theo tốc đánh đã được buff.
	# Hồi đánh: 0 - 0,1 (bước thời gian) + 1/1,1 (tốc đánh 1,1, tính trước khi buff có hiệu lực).
	_check(_near(a.attack_cooldown, 1.0 / 1.1 - 0.1), "hồi đánh của lượt thi triển tính theo tốc đánh trước buff, thực tế %f" % a.attack_cooldown)
	ctx.advance(3.9)
	_check(a.has_effect("buff_thu"), "buff chưa hết hạn")
	ctx.advance(0.2)
	_check(not a.has_effect("buff_thu") and _near(a.attack_speed_scale, 1.0), "ctx.advance phải làm hiệu ứng hết hạn")
	_check(_near(ctx.time, 4.1), "đồng hồ trận phải tiến theo advance")
	a.attack_cooldown = 0.0
	var next := BattleCombat.tick_attack(a, 0.1, 1.0, ctx)
	_check(next != null and not next.is_ability and _near(a.energy, 10.0), "sau chiêu lại đánh thường và bắt đầu tích năng lượng")
	# Đầy năng lượng nhưng chưa có chiêu: vẫn đánh thường, năng lượng giữ đầy.
	var q := _pair("thu_quy", "bao_ve_ca_dem")
	q[1].hp = 1.0e9
	q[1].max_hp = 1.0e9
	var ctx2 := BattleContext.new()
	ctx2.add_unit(q[0])
	ctx2.add_unit(q[1])
	q[0].energy = 100.0
	q[0].attack_cooldown = 0.0
	var before: float = q[1].hp
	var r2 := BattleCombat.tick_attack(q[0], 0.1, 1.0, ctx2)
	_check(r2 != null and not r2.is_ability and q[1].hp < before, "quân chưa có chiêu vẫn đánh thường khi đầy năng lượng")
	_check(_near(q[0].energy, 100.0), "năng lượng đầy của quân chưa có chiêu không bị tiêu")
	# Không có ctx thì không thi triển được.
	var n := _pair("nhan_vien_marketing", "bao_ve_ca_dem")
	n[0].energy = 100.0
	n[0].attack_cooldown = 0.0
	var r3 := BattleCombat.tick_attack(n[0], 0.1)
	_check(r3 != null and not r3.is_ability, "không có ctx thì chỉ đánh thường")
	AbilityRegistry.clear()
	ctx.release()
	ctx2.release()


func _test_ability_damage_and_context() -> void:
	AbilityRegistry.clear()
	var caster := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(0, 0))
	var ally := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-1, 0))
	var foe1 := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(1, 0))   # giáp 20%
	var foe2 := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(2, 0))         # giáp 0
	var dead := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(3, 0))
	dead.hp = 0.0
	var ctx := BattleContext.new(null, 42)
	for u in [caster, ally, foe1, foe2, dead]:
		ctx.add_unit(u)
	ctx.add_unit(foe1)  # thêm trùng không được nhân đôi
	_check(ctx.units.size() == 5, "thêm trùng một quân không được nhân đôi trong danh sách")
	_check(ctx.enemies_of(caster) == [foe1, foe2], "kẻ địch còn sống theo thứ tự thêm vào")
	_check(ctx.allies_of(caster) == [caster, ally], "đồng minh mặc định gồm cả bản thân")
	_check(ctx.allies_of(caster, false) == [ally], "include_self = false phải bỏ bản thân")
	_check(ctx.enemies_of(foe1) == [caster, ally], "góc nhìn của phe địch phải đảo ngược")
	# Chiêu gây sát thương diện rộng.
	AbilityRegistry.register("luat_su", func(c: BattleUnit, cx: BattleContext) -> void:
		for e: BattleUnit in cx.enemies_of(c):
			BattleCombat.ability_damage(e, 100.0, cx))
	var hp1 := foe1.hp
	var hp2 := foe2.hp
	AbilityRegistry.cast(caster, ctx)
	_check(_near(hp1 - foe1.hp, 80.0), "100 qua giáp 20%% phải mất 80, thực tế %f" % (hp1 - foe1.hp))
	_check(_near(hp2 - foe2.hp, 100.0), "giáp 0 mất nguyên 100")
	_check(_near(foe1.energy, 5.0) and _near(foe2.energy, 5.0), "mục tiêu trúng chiêu được cộng 5 năng lượng")
	_check(_near(caster.energy, 0.0), "người thi triển không được cộng năng lượng từ chiêu của mình")
	# Hệ số sát thương chung áp lên cả chiêu và đòn thường.
	ctx.damage_multiplier = 1.5
	hp2 = foe2.hp
	AbilityRegistry.cast(caster, ctx)
	_check(_near(hp2 - foe2.hp, 150.0), "hệ số chung 1,5 phải áp lên chiêu: 100 x 1,5 = 150")
	var pair := _pair("nhan_vien_marketing", "luat_su")
	var cx2 := BattleContext.new()
	cx2.damage_multiplier = 2.0
	pair[0].attack_cooldown = 0.0
	var hp_b: float = pair[1].hp
	BattleCombat.tick_attack(pair[0], 0.1, 1.0, cx2)
	_check(_near(hp_b - pair[1].hp, 66.0), "hệ số chung 2 áp lên đòn thường: 33 x 2 = 66")
	# Bộ số ngẫu nhiên có hạt giống phải lặp lại được.
	var r1 := BattleContext.new(null, 7)
	var r2 := BattleContext.new(null, 7)
	var same := true
	for i in 5:
		if r1.rng.randi() != r2.rng.randi():
			same = false
	_check(same, "cùng hạt giống phải cho cùng chuỗi số")
	ctx.release()
	_check(ctx.units.is_empty(), "release phải xoá danh sách quân")
	AbilityRegistry.clear()
