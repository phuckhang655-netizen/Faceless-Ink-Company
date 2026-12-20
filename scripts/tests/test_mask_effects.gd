extends SceneTree
## Kiểm tra việc 3.5 (hiệu ứng 12 mặt nạ trong trận), chạy:
##   godot --headless --script res://scripts/tests/test_mask_effects.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _config: BattleConfig


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	_test_stat_masks()
	_test_quality_scaling()
	_test_caps()
	_test_dodge_reflect()
	_test_sleep()
	_test_regen()
	_test_thief()
	_test_official()
	_test_printer()
	_test_disabled()
	_test_revert()
	_test_integration()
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


func _unit(id: String, side: int, mask_id: String = "", quality: int = 0) -> BattleUnit:
	var u := BattleUnit.new(_db.get_unit(id), side)
	if mask_id != "":
		u.mask = Mask.new(mask_id, quality)
	return u


## Dựng trận với hook mặt nạ, đã start. Trả về [runner, hook].
func _battle(players: Array, enemies: Array, disabled: bool = false) -> Array:
	FormationGrid.auto_layout(players, BattleUnit.Side.PLAYER)
	FormationGrid.auto_layout(enemies, BattleUnit.Side.ENEMY)
	var ctx := BattleContext.new(_config, 1)
	ctx.masks_disabled = disabled
	var runner := BattleRunner.new(ctx, players, enemies)
	var hook := MaskEffects.new(_rules)
	runner.hooks = [hook]
	runner.start()
	return [runner, hook]


func _foe() -> BattleUnit:
	return _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY)


func _test_stat_masks() -> void:
	var base := _unit("ke_toan_vien", BattleUnit.Side.PLAYER)
	var smile := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "nu_cuoi")
	var rage := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "gian_du")
	var fear := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "so_hai")
	var boss := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "ong_chu")
	var white := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "trang")
	var b := _battle([base, smile, rage, fear, boss, white], [_foe()])
	_check(_near(smile.attack, base.attack * 1.15), "Nụ cười: sát thương +15%")
	_check(_near(rage.attack_speed, base.attack_speed * 1.15), "Giận dữ: tốc đánh +15%")
	_check(_near(fear.damage_taken_scale, 0.85), "Sợ hãi: nhận vào -15%")
	_check(_near(boss.energy_gain_scale, 1.2), "Ông chủ: năng lượng ×1,2")
	boss.energy = 0.0
	boss.add_energy(10.0, 100.0)
	_check(_near(boss.energy, 12.0), "Ông chủ: nhận 10 năng lượng thành 12")
	_check(_near(white.max_hp, base.max_hp * 1.08) and _near(white.hp, white.max_hp), "Trắng: máu tối đa +8%, đầy máu")
	_check(_near(white.attack, base.attack * 1.08) and _near(white.attack_speed, base.attack_speed * 1.08), "Trắng: sát thương và tốc đánh +8%")
	_check(_near(base.attack, _db.get_unit("ke_toan_vien").sat_thuong), "quân không mặt nạ không đổi")
	b[0].ctx.release()


func _test_quality_scaling() -> void:
	var rare := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "nu_cuoi", Mask.Quality.RARE)
	var leg := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "nu_cuoi", Mask.Quality.LEGENDARY)
	var fear := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "so_hai", Mask.Quality.LEGENDARY)
	var base_attack: float = _db.get_unit("ke_toan_vien").sat_thuong
	var b := _battle([rare, leg, fear], [_foe()])
	_check(_near(rare.attack, base_attack * (1.0 + 0.15 * 1.5)), "Hiếm: ×1,5 hiệu ứng")
	_check(_near(leg.attack, base_attack * (1.0 + 0.15 * 2.2)), "Truyền thuyết: ×2,2 hiệu ứng")
	_check(_near(fear.damage_taken_scale, 1.0 - 0.15 * 2.2), "Sợ hãi truyền thuyết: nhận vào -33%")
	b[0].ctx.release()


func _test_caps() -> void:
	var u := _unit("ke_toan_vien", BattleUnit.Side.PLAYER)
	u.damage_taken_scale = 0.1
	u.armor = 0.0
	_check(_near(u.take_damage(100.0), 40.0), "giảm sát thương nhận vào tối đa 60%%")
	var d := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "bong_toi", Mask.Quality.LEGENDARY)
	var g := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "guong", Mask.Quality.LEGENDARY)
	var b := _battle([d, g], [_foe()])
	_check(_near(d.dodge_chance, 0.33) and _near(g.reflect_ratio, 0.33), "né và phản truyền thuyết = 33%%")
	d.dodge_chance = 0.9
	_check(true, "đặt né 0.9 để thử trần ở phần strike")
	b[0].ctx.release()


func _test_dodge_reflect() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var attacker := _unit("luat_su", BattleUnit.Side.ENEMY)
	var target := _unit("bao_ve_ca_dem", BattleUnit.Side.PLAYER)
	target.dodge_chance = 0.9  # bị chặn ở 0.5
	var dodged := 0
	var n := 2000
	for i in n:
		target.hp = target.max_hp
		if BattleCombat.strike(attacker, target, 1.0, _config, rng).dodged:
			dodged += 1
	_check(absf(float(dodged) / n - 0.5) < 0.05, "né tối đa 50%% dù đặt cao (%d/%d)" % [dodged, n])
	target.dodge_chance = 0.0
	var res := BattleCombat.strike(attacker, target, 1.0, _config, rng)
	_check(not res.dodged and res.dealt_damage > 0.0, "không né thì trúng")
	# phản sát thương
	target.reflect_ratio = 0.15
	attacker.hp = attacker.max_hp
	target.hp = target.max_hp
	var r2 := BattleCombat.strike(attacker, target, 1.0, _config, rng)
	_check(_near(attacker.max_hp - attacker.hp, r2.dealt_damage * 0.15), "Gương phản 15%% sát thương đã nhận")
	target.reflect_ratio = 0.9
	attacker.hp = attacker.max_hp
	var r3 := BattleCombat.strike(attacker, target, 1.0, _config, rng)
	_check(_near(attacker.max_hp - attacker.hp, r3.dealt_damage * 0.5), "phản tối đa 50%%")
	# khiên chặn thì không có gì để phản
	target.shield_charges = 1
	attacker.hp = attacker.max_hp
	BattleCombat.strike(attacker, target, 1.0, _config, rng)
	_check(_near(attacker.hp, attacker.max_hp), "đòn bị khiên chặn không bị phản")
	# phản không giết vòng lặp: kẻ đánh chết vì phản vẫn xử lý
	target.shield_charges = 0
	attacker.hp = 1.0
	BattleCombat.strike(attacker, target, 1.0, _config, rng)
	_check(not attacker.alive, "phản đủ mạnh có thể hạ kẻ đánh")


func _test_sleep() -> void:
	var sleeper := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "ngu_gat")
	var foe := _foe()
	var b := _battle([sleeper], [foe])
	var runner: BattleRunner = b[0]
	_check(sleeper.sleeping, "Ngủ gật: ngủ từ đầu trận")
	var start_pos := sleeper.position
	var base_attack: float = _db.get_unit("ke_toan_vien").sat_thuong
	while runner.ctx.time < 2.85 and not runner.finished:
		runner.step(0.1)
	_check(sleeper.sleeping and sleeper.position == start_pos and _near(foe.hp, foe.max_hp), "Ngủ gật: 3 giây đầu không di chuyển, không đánh")
	while runner.ctx.time < 3.15 and not runner.finished:
		runner.step(0.1)
	_check(not sleeper.sleeping and _near(sleeper.attack, base_attack * 1.35), "Ngủ gật: sau 3 giây tỉnh và sát thương +35%")
	runner.ctx.release()
	var legendary := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "ngu_gat", Mask.Quality.LEGENDARY)
	var b2 := _battle([legendary], [_foe()])
	while b2[0].ctx.time < 3.15 and not b2[0].finished:
		b2[0].step(0.1)
	_check(_near(legendary.attack, base_attack * (1.0 + 0.35 * 2.2)), "Ngủ gật truyền thuyết: +77%, vẫn ngủ 3 giây")
	b2[0].ctx.release()


func _test_regen() -> void:
	var u := _unit("bao_ve_ca_dem", BattleUnit.Side.PLAYER, "nuoc_mat")
	var b := _battle([u], [_foe()])
	u.hp = u.max_hp * 0.5
	b[1].on_step(b[0], 1.0)
	_check(_near(u.hp, u.max_hp * 0.51), "Nước mắt: hồi 1%% máu tối đa mỗi giây")
	u.hp = u.max_hp
	b[1].on_step(b[0], 1.0)
	_check(_near(u.hp, u.max_hp), "không hồi quá máu tối đa")
	u.hp = 0.0
	b[1].on_step(b[0], 1.0)
	_check(u.hp == 0.0, "quân đã chết không được hồi")
	b[0].ctx.release()


func _kill_result(attacker: BattleUnit, target: BattleUnit) -> BattleCombat.AttackResult:
	var r := BattleCombat.AttackResult.new()
	r.attacker = attacker
	r.target = target
	r.killed = true
	return r


func _test_thief() -> void:
	var thief := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "ke_trom")
	var other := _unit("luat_su", BattleUnit.Side.PLAYER)
	var foe := _foe()
	var b := _battle([thief, other], [foe])
	var hook: MaskEffects = b[1]
	_check(_near(hook.recovery_bonus(), 0.0), "chưa hạ gục thì chưa có bonus")
	for i in 3:
		hook.on_attack(b[0], _kill_result(thief, foe))
	hook.on_attack(b[0], _kill_result(other, foe))
	_check(_near(hook.recovery_bonus(), 0.09), "Kẻ trộm: 3 lần hạ gục = +9 điểm phần trăm (quân khác không tính)")
	for i in 10:
		hook.on_attack(b[0], _kill_result(thief, foe))
	_check(_near(hook.recovery_bonus(), 0.15), "Kẻ trộm: trần 15 điểm")
	b[0].ctx.release()
	var rare := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "ke_trom", Mask.Quality.RARE)
	var b2 := _battle([rare], [_foe()])
	for i in 20:
		b2[1].on_attack(b2[0], _kill_result(rare, foe))
	_check(_near(b2[1].recovery_bonus(), 0.225), "Kẻ trộm hiếm: trần 22,5 điểm")
	b2[0].ctx.release()


func _test_official() -> void:
	var chief := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "quan_chuc")
	var a := _unit("luat_su", BattleUnit.Side.PLAYER)
	var c := _unit("luat_su", BattleUnit.Side.PLAYER)
	var far := _unit("luat_su", BattleUnit.Side.PLAYER)
	var foe := _foe()
	var grid := FormationGrid.new(BattleUnit.Side.PLAYER)
	grid.place(chief, 1, 1)
	grid.place(a, 0, 0)   # chéo
	grid.place(c, 1, 2)   # cạnh
	grid.place(far, 3, 1) # xa hai hàng
	grid.place_units_on_ground()
	FormationGrid.auto_layout([foe], BattleUnit.Side.ENEMY)
	var ctx := BattleContext.new(_config, 1)
	var runner := BattleRunner.new(ctx, [chief, a, c, far], [foe])
	var hook := MaskEffects.new(_rules)
	runner.hooks = [hook]
	var armor_a := a.armor
	runner.start()
	_check(_near(a.armor, armor_a + 0.10) and _near(c.armor, armor_a + 0.10), "Quan chức: đồng minh kề (cả chéo) +10%% giáp")
	_check(_near(far.armor, armor_a), "Quan chức: đồng minh xa không được")
	_check(_near(chief.armor, _db.get_unit("ke_toan_vien").giap), "Quan chức: bản thân không được")
	hook.revert()
	_check(_near(a.armor, armor_a) and _near(c.armor, armor_a), "hoàn lại giáp sau trận")
	ctx.release()


func _test_printer() -> void:
	var printer := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "tho_in")
	var ally := _unit("luat_su", BattleUnit.Side.PLAYER)
	var foe := _foe()
	var b := _battle([printer, ally], [foe])
	var runner: BattleRunner = b[0]
	var hook: MaskEffects = b[1]
	foe.position = Vector2(-2.0, 0.0)
	ally.position = Vector2(-2.5, 0.0)
	var r := BattleCombat.AttackResult.new()
	r.attacker = printer
	r.target = foe
	hook.on_attack(runner, r)
	hook.on_step(runner, 0.1)
	_check(_near(ally.attack_speed_scale, 1.1), "Thợ in: đồng minh trên vệt +10%% tốc đánh")
	ally.position = Vector2(-5.0, 0.0)
	hook.on_step(runner, 0.1)
	_check(_near(ally.attack_speed_scale, 1.0), "rời vệt thì mất bonus")
	ally.position = Vector2(-2.5, 0.0)
	hook.on_step(runner, 0.1)
	_check(_near(ally.attack_speed_scale, 1.1), "quay lại vệt thì có lại")
	runner.ctx.time = 5.0
	hook.on_step(runner, 0.1)
	_check(_near(ally.attack_speed_scale, 1.0), "vệt tan sau 4 giây")
	runner.ctx.release()


func _test_disabled() -> void:
	var u := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, "nu_cuoi")
	var base: float = _db.get_unit("ke_toan_vien").sat_thuong
	var b := _battle([u], [_foe()], true)
	_check(_near(u.attack, base), "Tổng biên tập vô hiệu hóa mặt nạ: chỉ số không đổi")
	b[0].ctx.release()


func _test_revert() -> void:
	var units: Array = []
	for id in ["nu_cuoi", "nuoc_mat", "gian_du", "so_hai", "ngu_gat", "ke_trom", "bong_toi", "guong", "ong_chu", "trang"]:
		units.append(_unit("ke_toan_vien", BattleUnit.Side.PLAYER, id, Mask.Quality.RARE))
	var snap: Array = []
	for u: BattleUnit in units:
		snap.append([u.max_hp, u.attack, u.attack_speed, u.armor, u.damage_taken_scale])
	var b := _battle(units, [_foe()])
	b[1].revert()
	var ok := true
	for i in units.size():
		var u: BattleUnit = units[i]
		var s: Array = snap[i]
		ok = ok and _near(u.max_hp, s[0]) and _near(u.attack, s[1]) and _near(u.attack_speed, s[2]) and _near(u.armor, s[3]) and _near(u.damage_taken_scale, s[4])
		ok = ok and u.dodge_chance == 0.0 and u.reflect_ratio == 0.0 and _near(u.energy_gain_scale, 1.0) and not u.sleeping
	_check(ok, "revert hoàn lại mọi chỉ số gốc của cả 10 loại mặt nạ")
	b[0].ctx.release()


func _test_integration() -> void:
	# Qua RoomFlow: trận hoàn chỉnh, chỉ số hoàn lại sau trận, Kẻ trộm cộng vào thu hồi.
	var plan := RunPlan.generate(_rules, 2024)
	var spec: RoomSpec = plan.get_room(0)
	var results: Array = []
	for masked in [false, true]:
		var run := RunState.new(_rules, 2024)
		var u := BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 3.0)
		if masked:
			u.mask = Mask.new("ke_trom")
		run.add_unit(u)
		var base_attack := u.attack
		var flow := RoomFlow.new(run, spec, _config)
		flow.set_field([u])
		var foes := [_unit("thu_ky_phap_che", BattleUnit.Side.ENEMY), _unit("ke_toan_vien", BattleUnit.Side.ENEMY)]
		flow.start_battle(foes)
		flow.run_battle_to_end()
		flow.settle()
		results.append([flow.report.recovery_ratio, flow.result.mask_recovery_bonus, flow.player_won()])
		_check(_near(u.attack, base_attack) and u.damage_taken_scale == 1.0, "sau trận chỉ số quân được hoàn lại")
		_check((u.mask != null) == masked, "mặt nạ vẫn còn trên quân sau trận")
		flow.release()
		run.release()
	_check(results[0][2] and results[1][2], "thiết lập: thắng cả hai lần")
	_check(results[0][1] == 0.0, "không mặt nạ: không có bonus")
	_check(results[1][1] > 0.0 and results[1][0] > results[0][0], "Kẻ trộm: tỉ lệ thu hồi cao hơn khi có hạ gục")
