extends SceneTree
## Kiểm tra việc 1.9 (luật quá giờ, giới hạn 60 giây, xác định thắng thua, đặt lại trạng thái quân):
##   godot --headless --script res://scripts/tests/test_battle_runner.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _config: BattleConfig
var _made: Array = []


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	AbilityRegistry.clear()
	_test_overtime_multiplier()
	_test_clear_win()
	_test_timeout_by_hp()
	_test_draw()
	_test_empty_sides()
	_test_start_state()
	AbilityLibrary.register_all()
	_test_reset_after_battle()
	_test_determinism()
	_test_many_battles()
	for u: BattleUnit in _made:
		u.release_refs()
	_made.clear()
	AbilityRegistry.clear()
	_db = null
	_config = null
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


## Tạo đội và đặt lên lưới: quân thứ i nằm ở hàng i/3, cột i%3.
func _team(ids: Array, side: int) -> Array:
	var grid := FormationGrid.new(side)
	var out: Array = []
	for i in ids.size():
		var u := BattleUnit.new(_db.get_unit(ids[i]), side)
		grid.place(u, floori(float(i) / 3.0), i % 3)
		out.append(u)
		_made.append(u)
	grid.place_units_on_ground()
	return out


func _runner(p_ids: Array, e_ids: Array, p_seed: int = 1) -> BattleRunner:
	var p := _team(p_ids, BattleUnit.Side.PLAYER)
	var e := _team(e_ids, BattleUnit.Side.ENEMY)
	return BattleRunner.new(BattleContext.new(_config, p_seed), p, e)


func _test_overtime_multiplier() -> void:
	_check(_near(_config.overtime_multiplier(0.0), 1.0), "đầu trận hệ số 1")
	_check(_near(_config.overtime_multiplier(40.0), 1.0), "đúng giây 40 vẫn là 1")
	_check(_near(_config.overtime_multiplier(40.1), 1.1), "ngay sau giây 40 là 1,1")
	_check(_near(_config.overtime_multiplier(44.9), 1.1), "giây 44,9 là 1,1")
	_check(_near(_config.overtime_multiplier(45.0), 1.2), "giây 45 là 1,2")
	_check(_near(_config.overtime_multiplier(50.0), 1.3), "giây 50 là 1,3")
	_check(_near(_config.overtime_multiplier(59.9), 1.4), "giây 59,9 là 1,4")
	_check(_near(_config.overtime_multiplier(60.0), 1.5), "giây 60 là 1,5")
	var odd := BattleConfig.from_dict({"overtime_step_s": 0})
	_check(_near(odd.overtime_multiplier(100.0), 1.0), "bước 0 giây thì không tăng, không chia cho 0")


func _test_clear_win() -> void:
	var p := _team(["bao_ve_tuan_tra", "luat_su", "thu_quy", "ke_toan_vien"], BattleUnit.Side.PLAYER)
	var e := _team(["thu_ky_phap_che"], BattleUnit.Side.ENEMY)
	var runner := BattleRunner.new(BattleContext.new(_config, 3), p, e)
	var r := runner.run_to_end()
	_check(runner.finished and r == runner.result, "run_to_end phải trả về kết quả và đánh dấu kết thúc")
	_check(r.winner == BattleUnit.Side.PLAYER, "4 quân thắng 1 quân yếu")
	_check(not r.timed_out, "thắng vì hết quân, không phải hết giờ")
	_check(r.duration > 0.0 and r.duration < 60.0, "trận phải dưới 60 giây, thực tế %.1f" % r.duration)
	_check(r.enemy_dead.size() == 1 and r.enemy_survivors.is_empty(), "kẻ địch duy nhất phải chết")
	_check(r.player_survivors.size() + r.player_dead.size() == 4, "quân sống và chết phải cộng lại đủ 4")
	var hp_sum := 0.0
	for u: BattleUnit in r.player_survivors:
		hp_sum += u.hp
		_check(u.alive, "quân trong danh sách sống phải còn sống")
	_check(_near(r.player_hp_left, hp_sum), "tổng máu còn lại phải bằng tổng máu quân sống")
	_check(_near(r.enemy_hp_left, 0.0), "phe thua không còn máu")
	for u: BattleUnit in r.player_dead:
		_check(not u.alive, "quân trong danh sách chết phải hết máu")
	# Kết thúc rồi thì step không làm gì nữa.
	var t := r.duration
	_check(not runner.step(0.1), "step sau khi kết thúc phải trả về false")
	_check(_near(runner.result.duration, t), "kết quả không đổi sau khi kết thúc")


func _test_timeout_by_hp() -> void:
	# Hai quân chỉ gãi nhau: không bên nào chết được trong 60 giây, người chơi gãi mạnh hơn nên còn nhiều máu hơn.
	var p := _team(["ke_toan_vien"], BattleUnit.Side.PLAYER)
	var e := _team(["ke_toan_vien"], BattleUnit.Side.ENEMY)
	p[0].attack = 0.02
	e[0].attack = 0.01
	var ctx := BattleContext.new(_config, 1)
	var runner := BattleRunner.new(ctx, p, e)
	var r := runner.run_to_end()
	_check(r.timed_out, "không ai chết thì phải kết thúc vì hết giờ")
	_check(r.duration >= 60.0 and r.duration < 60.3, "kết thúc ngay khi hết 60 giây, thực tế %.2f" % r.duration)
	_check(r.player_hp_left > r.enemy_hp_left, "người chơi gãi mạnh hơn nên kẻ địch phải còn ít máu hơn")
	_check(r.winner == BattleUnit.Side.PLAYER, "hết giờ thì bên còn nhiều máu hơn thắng")
	_check(r.player_survivors.size() == 1 and r.enemy_survivors.size() == 1 and r.player_dead.is_empty(), "không ai chết")
	_check(ctx.damage_multiplier > 1.4, "hệ số quá giờ phải đã tăng gần cuối trận, thực tế %f" % ctx.damage_multiplier)


func _test_draw() -> void:
	var p := _team(["ke_toan_vien"], BattleUnit.Side.PLAYER)
	var e := _team(["ke_toan_vien"], BattleUnit.Side.ENEMY)
	p[0].attack = 0.0
	e[0].attack = 0.0
	var r := BattleRunner.new(BattleContext.new(_config, 1), p, e).run_to_end()
	_check(r.timed_out and r.winner == BattleRunner.DRAW, "bằng tổng máu khi hết giờ phải là hòa")
	_check(r.player_survivors.size() == 1 and r.enemy_survivors.size() == 1, "hòa thì cả hai bên còn quân")


func _test_empty_sides() -> void:
	var p := _team(["ke_toan_vien"], BattleUnit.Side.PLAYER)
	var r := BattleRunner.new(BattleContext.new(_config, 1), p, []).run_to_end()
	_check(r.winner == BattleUnit.Side.PLAYER and _near(r.duration, 0.0) and not r.timed_out, "kẻ địch không có quân thì người chơi thắng ngay")
	var e := _team(["ke_toan_vien"], BattleUnit.Side.ENEMY)
	r = BattleRunner.new(BattleContext.new(_config, 1), [], e).run_to_end()
	_check(r.winner == BattleUnit.Side.ENEMY and _near(r.duration, 0.0), "người chơi không có quân thì thua ngay")
	r = BattleRunner.new(BattleContext.new(_config, 1), [], []).run_to_end()
	_check(r.winner == BattleRunner.DRAW, "cả hai bên không có quân thì hòa")
	# Quân đã chết bị bỏ qua; quân sai phe bị loại.
	var dead := _team(["luat_su"], BattleUnit.Side.PLAYER)
	dead[0].hp = 0.0
	var live := _team(["thu_quy"], BattleUnit.Side.ENEMY)
	r = BattleRunner.new(BattleContext.new(_config, 1), dead, live).run_to_end()
	_check(r.winner == BattleUnit.Side.ENEMY and r.player_dead.is_empty(), "quân đã chết từ trước không tham gia và không tính là mới chết")
	var wrong := _team(["luat_su"], BattleUnit.Side.ENEMY)
	var rn := BattleRunner.new(BattleContext.new(_config, 1), wrong, [])
	_check(rn.run_to_end().winner == BattleRunner.DRAW, "quân sai phe bị loại khỏi danh sách")


func _test_start_state() -> void:
	var p := _team(["ke_toan_vien", "luat_su"], BattleUnit.Side.PLAYER)
	var e := _team(["bao_ve_ca_dem"], BattleUnit.Side.ENEMY)
	# Dư âm của trận trước: máu thấp, năng lượng, khiên, hiệu ứng, mục tiêu.
	p[0].hp = 10.0
	p[0].energy = 77.0
	p[0].shield_charges = 1
	p[0].add_effect(StatusEffect.stat_mod("cu", "damage_taken_scale", 0.5, 99.0))
	p[0].target = e[0]
	var runner := BattleRunner.new(BattleContext.new(_config, 11), p, e)
	runner.start()
	_check(_near(p[0].hp, p[0].max_hp), "vào trận phải đầy máu")
	_check(_near(p[0].energy, 0.0) and p[0].shield_charges == 0, "vào trận hết năng lượng và khiên")
	_check(p[0].effects.is_empty() and _near(p[0].damage_taken_scale, 1.0), "vào trận hết hiệu ứng cũ")
	_check(p[0].target == null and p[0].forced_target == null, "vào trận chưa có mục tiêu")
	for u: BattleUnit in p + e:
		_check(u.attack_cooldown >= 0.0 and u.attack_cooldown < 1.0 / u.current_attack_speed(), "hồi đánh ban đầu phải nằm trong một nhịp đánh")
	var spread := false
	for i in range(1, p.size()):
		if not _near(p[i].attack_cooldown, p[0].attack_cooldown):
			spread = true
	_check(spread, "hồi đánh ban đầu phải khác nhau giữa các quân")
	runner.start()  # gọi lần hai không được đặt lại
	var c: float = p[0].attack_cooldown
	runner.start()
	_check(_near(p[0].attack_cooldown, c), "start lần hai không được làm gì")
	runner.run_to_end()


func _test_reset_after_battle() -> void:
	var p := _team(["ke_toan_vien", "bao_ve_ca_dem", "nhan_vien_marketing", "thu_quy"], BattleUnit.Side.PLAYER)
	var e := _team(["bao_ve_tuan_tra", "chuyen_vien_truyen_thong", "luat_su", "thu_ky_phap_che"], BattleUnit.Side.ENEMY)
	var r := BattleRunner.new(BattleContext.new(_config, 5), p, e).run_to_end()
	var all: Array = r.player_survivors + r.enemy_survivors
	_check(not all.is_empty(), "trận này phải còn quân sống")
	for u: BattleUnit in all:
		_check(u.effects.is_empty(), "%s: hiệu ứng phải được dọn khi hết trận" % u.data.id)
		_check(_near(u.energy, 0.0) and u.shield_charges == 0 and _near(u.attack_cooldown, 0.0), "%s: năng lượng, khiên, hồi đánh phải về 0" % u.data.id)
		_check(u.target == null and u.forced_target == null, "%s: mục tiêu phải được gỡ" % u.data.id)
		_check(_near(u.attack_speed_scale, 1.0) and _near(u.damage_taken_scale, 1.0) and _near(u.move_speed_scale, 1.0), "%s: các hệ số phải về 1" % u.data.id)
		_check(u.hp > 0.0 and u.hp <= u.max_hp, "%s: quân sống giữ nguyên máu còn lại" % u.data.id)
	_check(not r.ability_casts.is_empty(), "trận có đủ chiêu phải ghi nhận số lần thi triển")
	# Trận sau bằng chính các quân sống: phải đầy máu lại, và đặt lại vị trí trước khi đánh.
	var survivor: BattleUnit = r.player_survivors[0] if not r.player_survivors.is_empty() else r.enemy_survivors[0]
	var side := survivor.side
	var damaged := survivor.hp
	var grid := FormationGrid.new(side)
	grid.place(survivor, 0, 1)
	grid.place_units_on_ground()
	_check(survivor.position == grid.cell_to_ground(0, 1), "place_units_on_ground phải đưa quân về ô của nó")
	var foe := _team(["thu_ky_phap_che"], 1 - side)
	var next := BattleRunner.new(BattleContext.new(_config, 6), [survivor] if side == 0 else foe, foe if side == 0 else [survivor])
	next.start()
	_check(_near(survivor.hp, survivor.max_hp) and survivor.hp >= damaged, "trận mới: quân sống được hồi đầy máu")
	next.run_to_end()


func _test_determinism() -> void:
	var ids_p := ["ke_toan_vien", "thu_quy", "nhan_vien_marketing", "bao_ve_ca_dem"]
	var ids_e := ["bao_ve_tuan_tra", "chuyen_vien_truyen_thong", "luat_su", "thu_ky_phap_che"]
	var a := _runner(ids_p, ids_e, 21).run_to_end()
	var b := _runner(ids_p, ids_e, 21).run_to_end()
	_check(a.winner == b.winner and _near(a.duration, b.duration), "cùng hạt giống phải cùng bên thắng và thời lượng")
	_check(_near(a.player_hp_left, b.player_hp_left) and _near(a.enemy_hp_left, b.enemy_hp_left), "cùng hạt giống phải cùng máu còn lại")
	_check(a.ability_casts == b.ability_casts, "cùng hạt giống phải cùng số lần thi triển chiêu")
	_check(a.player_dead.size() == b.player_dead.size() and a.enemy_dead.size() == b.enemy_dead.size(), "cùng hạt giống phải cùng số quân chết")


## Kiểm tra sức khỏe tổng thể: nhiều trận ngẫu nhiên đều phải kết thúc, thời lượng hợp lý.
func _test_many_battles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var ids: Array = _db.ids()
	var durations: Array = []
	var timeouts := 0
	var wins := [0, 0, 0]  # người chơi, kẻ địch, hòa
	var n := 40
	for i in n:
		var p_ids: Array = []
		var e_ids: Array = []
		for k in 4:
			p_ids.append(ids[rng.randi_range(0, ids.size() - 1)])
			e_ids.append(ids[rng.randi_range(0, ids.size() - 1)])
		var r := _runner(p_ids, e_ids, 100 + i).run_to_end()
		_check(r.duration > 0.0 and r.duration <= 60.3, "trận %d phải kết thúc trong 60 giây, thực tế %.1f" % [i, r.duration])
		_check(is_finite(r.player_hp_left) and is_finite(r.enemy_hp_left), "trận %d: máu còn lại phải hữu hạn" % i)
		_check(r.player_survivors.size() + r.player_dead.size() == 4 and r.enemy_survivors.size() + r.enemy_dead.size() == 4, "trận %d: quân sống + chết phải đủ 4 mỗi phe" % i)
		if r.timed_out:
			timeouts += 1
		durations.append(r.duration)
		if r.winner == BattleUnit.Side.PLAYER:
			wins[0] += 1
		elif r.winner == BattleUnit.Side.ENEMY:
			wins[1] += 1
		else:
			wins[2] += 1
	durations.sort()
	var median: float = durations[n / 2]
	_check(median > 12.0 and median < 50.0, "thời lượng trung vị phải hợp lý, thực tế %.1f" % median)
	_check(timeouts <= 14, "không quá 35%% trận phải hết giờ, thực tế %d/%d" % [timeouts, n])
	_check(wins[0] >= 8 and wins[1] >= 8, "hai phe đều phải thắng được một số trận (người chơi %d, địch %d)" % [wins[0], wins[1]])
	print("40 trận ngẫu nhiên: trung vị %.1f giây, hết giờ %d, người chơi thắng %d, địch thắng %d, hòa %d" % [median, timeouts, wins[0], wins[1], wins[2]])
