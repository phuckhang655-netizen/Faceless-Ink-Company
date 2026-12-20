extends SceneTree
## Kiểm tra việc 1.8 (Tuần tra, Phủ sóng, Điều khoản phụ, Công chứng) và trận 4v4 chạy đủ 8 chiêu:
##   godot --headless --script res://scripts/tests/test_abilities_2.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _made: Array = []


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_test_registration()
	_test_tuan_tra()
	_test_phu_song()
	_test_dieu_khoan_phu()
	_test_cong_chung()
	_test_full_battle()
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


func _ctx(units: Array, p_seed: int = 1) -> BattleContext:
	var ctx := BattleContext.new(BattleConfig.from_dict(_db.config), p_seed)
	for u in units:
		ctx.add_unit(u)
	return ctx


func _test_registration() -> void:
	for id in _db.ids():
		_check(AbilityRegistry.has_ability(id), "%s phải có chiêu đã đăng ký" % id)
	_check(_db.ids().size() == 12, "phải có đủ 12 quân")


func _test_tuan_tra() -> void:
	var cop := _unit("bao_ve_tuan_tra", BattleUnit.Side.PLAYER, Vector2(-1.5, 0))  # công 35
	var near_e := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(1, 0))
	var mid_e := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(3, 0))
	var far_e := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(8, 0))            # giáp 0
	var dead_e := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(20, 0))
	dead_e.hp = 0.0
	var ctx := _ctx([cop, near_e, mid_e, far_e, dead_e])
	AbilityLibrary.tuan_tra(cop, ctx)
	_check(_near(far_e.max_hp - far_e.hp, 105.0), "gây 3 lần sát thương: 35 x 3 = 105, thực tế %f" % (far_e.max_hp - far_e.hp))
	_check(_near(near_e.hp, near_e.max_hp) and _near(mid_e.hp, mid_e.max_hp), "chỉ kẻ địch xa nhất bị đánh")
	_check(cop.position.is_equal_approx(Vector2(7.5, 0.0)), "phải lao tới cách mục tiêu 0,5 ở phía mình đứng, thực tế %s" % str(cop.position))
	_check(cop.target == far_e, "sau khi lao tới phải nhắm kẻ địch vừa bị đánh")
	_check(BattleMovement.in_attack_range(cop), "sau khi lao tới phải đủ tầm đánh thường")
	_check(_near(far_e.energy, 5.0) and _near(cop.energy, 0.0), "mục tiêu +5 năng lượng, người thi triển không được cộng")
	# Hệ số sát thương chung của trận.
	ctx.damage_multiplier = 1.5
	cop.position = Vector2(-1.5, 0)  # đặt lại để kẻ địch xa nhất vẫn là far_e
	var before := far_e.hp
	AbilityLibrary.tuan_tra(cop, ctx)
	_check(_near(before - far_e.hp, 157.5), "hệ số chung 1,5 áp lên chiêu: 105 x 1,5 = 157,5, thực tế %f" % (before - far_e.hp))
	# Trùng vị trí: đứng ở phía mình.
	var cop2 := _unit("bao_ve_tuan_tra", BattleUnit.Side.ENEMY, Vector2(5, 5))
	var lone := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(5, 5))
	AbilityLibrary.tuan_tra(cop2, _ctx([cop2, lone]))
	_check(cop2.position.is_equal_approx(Vector2(5.5, 5.0)), "trùng vị trí thì Bảo vệ phe địch đứng bên phải mục tiêu")
	_check(is_finite(cop2.position.x) and is_finite(cop2.position.y), "vị trí không được là NaN")
	# Bằng khoảng cách: chọn kẻ địch đứng trước trong danh sách.
	var c3 := _unit("bao_ve_tuan_tra", BattleUnit.Side.PLAYER, Vector2.ZERO)
	var t1 := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(4, 0))
	var t2 := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(-4, 0))
	AbilityLibrary.tuan_tra(c3, _ctx([c3, t1, t2]))
	_check(c3.target == t1 and _near(t2.hp, t2.max_hp), "bằng khoảng cách thì chọn kẻ địch đứng trước danh sách")
	# Không có kẻ địch: không lỗi, không đổi vị trí.
	var c4 := _unit("bao_ve_tuan_tra", BattleUnit.Side.PLAYER, Vector2(1, 1))
	AbilityLibrary.tuan_tra(c4, _ctx([c4]))
	_check(c4.position == Vector2(1, 1) and c4.target == null, "không có kẻ địch thì đứng yên")


func _test_phu_song() -> void:
	var mk := _unit("chuyen_vien_truyen_thong", BattleUnit.Side.PLAYER, Vector2.ZERO)  # công 33
	var es: Array = []
	for i in 4:
		es.append(_unit("luat_su", BattleUnit.Side.ENEMY, Vector2(i + 1, 0)))
	var ally := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(0.2, 0))
	var ctx := _ctx([mk, ally] + es)
	AbilityLibrary.phu_song(mk, ctx)
	for i in 3:
		_check(_near(es[i].max_hp - es[i].hp, 49.5), "kẻ địch thứ %d phải mất 33 x 1,5 = 49,5" % (i + 1))
		_check(_near(es[i].energy, 5.0), "mục tiêu trúng chiêu +5 năng lượng")
	_check(_near(es[3].hp, es[3].max_hp), "kẻ địch thứ tư không bị đánh")
	_check(_near(ally.hp, ally.max_hp), "đồng minh không bị đánh")
	# Giáp vẫn có tác dụng.
	var tank := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(0.5, 0))  # giáp 20%
	var c2 := _ctx([mk, tank])
	AbilityLibrary.phu_song(mk, c2)
	_check(_near(tank.max_hp - tank.hp, 49.5 * 0.8), "giáp 20%% giảm còn 39,6")
	# Ít hơn 3 kẻ địch, và kẻ địch đã chết bị bỏ qua.
	var d1 := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(1, 0))
	d1.hp = 0.0
	var d2 := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(2, 0))
	AbilityLibrary.phu_song(mk, _ctx([mk, d1, d2]))
	_check(_near(d2.max_hp - d2.hp, 49.5) and _near(d1.hp, 0.0), "chỉ đánh kẻ địch còn sống")
	AbilityLibrary.phu_song(mk, _ctx([mk]))
	_check(true, "không có kẻ địch thì không lỗi")


func _test_dieu_khoan_phu() -> void:
	var lawyer := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2.ZERO)
	var e1 := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(2, 0))   # tốc đánh 0,75
	var e2 := _unit("thu_quy", BattleUnit.Side.ENEMY, Vector2(4, 0))         # 0,8
	var dead := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(5, 0))
	dead.hp = 0.0
	var ally := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-1, 0))
	var ctx := _ctx([lawyer, e1, e2, dead, ally])
	AbilityLibrary.dieu_khoan_phu(lawyer, ctx)
	_check(_near(e1.move_speed_scale, 0.7) and _near(e2.move_speed_scale, 0.7), "kẻ địch bị chậm 30%% di chuyển")
	_check(_near(e1.attack_speed_scale, 0.7) and _near(e2.attack_speed_scale, 0.7), "kẻ địch bị chậm 30%% tốc đánh")
	_check(_near(e1.current_attack_speed(), 0.75 * 0.7), "tốc đánh hiện tại phải tính làm chậm")
	_check(dead.effects.is_empty(), "kẻ địch đã chết bị bỏ qua")
	_check(_near(ally.move_speed_scale, 1.0) and _near(lawyer.attack_speed_scale, 1.0), "đồng minh không bị chậm")
	# Làm chậm phải thật sự giảm tốc độ đi.
	var walker := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(10, 0))
	walker.target = lawyer
	var c2 := _ctx([lawyer, walker])
	AbilityLibrary.dieu_khoan_phu(lawyer, c2)
	BattleMovement.step(walker, 1.0)
	_check(_near(10.0 - walker.position.x, 1.4 * 0.7), "bị chậm 30%% thì mỗi giây chỉ đi 0,98, thực tế %f" % (10.0 - walker.position.x))
	# Hai Luật sư cùng dùng không cộng dồn.
	var lawyer2 := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(-1, 1))
	c2.add_unit(lawyer2)
	AbilityLibrary.dieu_khoan_phu(lawyer2, c2)
	_check(_near(walker.move_speed_scale, 0.7) and _near(walker.attack_speed_scale, 0.7), "hai Luật sư không được cộng dồn thành 0,49")
	c2.advance(2.9)
	_check(_near(walker.move_speed_scale, 0.7), "chưa hết 3 giây vẫn còn chậm")
	c2.advance(0.2)
	_check(_near(walker.move_speed_scale, 1.0) and _near(walker.attack_speed_scale, 1.0), "hết 3 giây thì trở lại bình thường")
	# Cộng dồn đúng với hiệu ứng khác loại: chậm x buff tốc đánh.
	var buffed := _unit("ke_toan_vien", BattleUnit.Side.ENEMY, Vector2(3, 3))
	buffed.add_effect(StatusEffect.stat_mod("chien_dich", "attack_speed_scale", 1.3, 4.0))
	AbilityLibrary.dieu_khoan_phu(lawyer, _ctx([lawyer, buffed]))
	_check(_near(buffed.attack_speed_scale, 1.3 * 0.7), "buff và làm chậm nhân dồn: 1,3 x 0,7 = 0,91")


func _test_cong_chung() -> void:
	var clerk := _unit("thu_ky_phap_che", BattleUnit.Side.PLAYER, Vector2.ZERO)
	var a := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-1, 0))
	var b := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(-2, 0))
	var foe := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(3, 0))
	var dead := _unit("thu_quy", BattleUnit.Side.PLAYER, Vector2(-3, 0))
	dead.hp = 0.0
	var picked := {}
	for s in 60:
		for u: BattleUnit in [clerk, a, b, foe, dead]:
			u.shield_charges = 0
		var ctx := _ctx([clerk, a, b, foe, dead], s)
		AbilityLibrary.cong_chung(clerk, ctx)
		var shielded: Array = []
		for u: BattleUnit in [clerk, a, b, foe, dead]:
			if u.shield_charges > 0:
				shielded.append(u)
		_check(shielded.size() == 1, "hạt giống %d: đúng một quân nhận khiên, thực tế %d" % [s, shielded.size()])
		if shielded.size() == 1:
			picked[shielded[0]] = true
			_check(shielded[0].side == BattleUnit.Side.PLAYER and shielded[0].alive, "khiên chỉ đến đồng minh còn sống")
	_check(picked.has(clerk) and picked.has(a) and picked.has(b), "qua 60 hạt giống, cả ba đồng minh (kể cả người thi triển) đều từng nhận khiên")
	# Cùng hạt giống thì cùng kết quả.
	var results: Array = []
	for run in 2:
		for u: BattleUnit in [clerk, a, b]:
			u.shield_charges = 0
		AbilityLibrary.cong_chung(clerk, _ctx([clerk, a, b], 99))
		for u: BattleUnit in [clerk, a, b]:
			if u.shield_charges > 0:
				results.append(u)
	_check(results.size() == 2 and results[0] == results[1], "cùng hạt giống phải chọn cùng một đồng minh")
	# Khiên không cộng dồn và chặn đúng một đòn.
	a.shield_charges = 1
	var solo := _unit("thu_ky_phap_che", BattleUnit.Side.PLAYER, Vector2.ZERO)
	AbilityLibrary.cong_chung(solo, _ctx([solo]))
	_check(solo.shield_charges == 1, "chỉ có một mình thì tự nhận khiên")
	AbilityLibrary.cong_chung(solo, _ctx([solo]))
	_check(solo.shield_charges == 1, "khiên không cộng dồn")
	var r1 := BattleCombat.strike(foe, solo)
	var r2 := BattleCombat.strike(foe, solo)
	_check(r1.blocked and not r2.blocked, "khiên chặn đúng một đòn rồi mất")
	# Không còn đồng minh sống: không lỗi.
	var ghost := _unit("thu_ky_phap_che", BattleUnit.Side.PLAYER, Vector2.ZERO)
	ghost.hp = 0.0
	AbilityLibrary.cong_chung(ghost, _ctx([ghost]))
	_check(ghost.shield_charges == 0, "không có đồng minh sống thì không có khiên")


## Chạy một trận 4v4 đủ 8 chiêu bằng vòng lặp thô, trả về thống kê.
func _run_battle(p_seed: int) -> Dictionary:
	var player_ids := ["ke_toan_vien", "thu_quy", "nhan_vien_marketing", "bao_ve_ca_dem"]
	var enemy_ids := ["bao_ve_tuan_tra", "chuyen_vien_truyen_thong", "luat_su", "thu_ky_phap_che"]
	var pg := FormationGrid.new(BattleUnit.Side.PLAYER)
	var eg := FormationGrid.new(BattleUnit.Side.ENEMY)
	var layout := [Vector2i(0, 0), Vector2i(0, 2), Vector2i(2, 1), Vector2i(3, 1)]
	var ctx := BattleContext.new(BattleConfig.from_dict(_db.config), p_seed)
	var units: Array = []
	for i in 4:
		var p := BattleUnit.new(_db.get_unit(player_ids[i]), BattleUnit.Side.PLAYER)
		var e := BattleUnit.new(_db.get_unit(enemy_ids[i]), BattleUnit.Side.ENEMY)
		pg.place(p, layout[i].x, layout[i].y)
		eg.place(e, layout[i].x, layout[i].y)
		p.position = pg.cell_to_ground(layout[i].x, layout[i].y)
		e.position = eg.cell_to_ground(layout[i].x, layout[i].y)
		ctx.add_unit(p)
		ctx.add_unit(e)
		units.append(p)
		units.append(e)
	var casts := {}
	var dt := 0.1
	var t := 0.0
	while t < 90.0:
		t += dt
		for u: BattleUnit in units:
			if not u.alive:
				continue
			BattleMovement.update_target(u, ctx.enemies_of(u))
			if BattleMovement.step(u, dt):
				var r := BattleCombat.tick_attack(u, dt, 1.0, ctx)
				if r != null and r.is_ability:
					casts[u.data.id] = int(casts.get(u.data.id, 0)) + 1
		ctx.advance(dt)
		if ctx.enemies_of(units[0]).is_empty() or ctx.allies_of(units[0]).is_empty():
			break
	var hp_sum := 0.0
	for u: BattleUnit in units:
		hp_sum += u.hp
	var winner := ""
	if ctx.enemies_of(units[0]).is_empty():
		winner = "player"
	elif ctx.allies_of(units[0]).is_empty():
		winner = "enemy"
	ctx.release()
	for u: BattleUnit in units:
		u.release_refs()
	return {"time": t, "hp_sum": hp_sum, "winner": winner, "casts": casts}


func _test_full_battle() -> void:
	var a := _run_battle(5)
	_check(a["winner"] != "", "trận 4v4 phải có bên thắng trong 90 giây, thực tế %s ở %.1f giây" % [str(a["winner"]), a["time"]])
	_check(a["time"] > 10.0, "trận không thể kết thúc quá nhanh, thực tế %.1f giây" % a["time"])
	_check(a["casts"].size() >= 4, "ít nhất 4 loại chiêu phải được thi triển trong trận, thực tế %s" % str(a["casts"]))
	var b := _run_battle(5)
	_check(a["winner"] == b["winner"] and _near(a["time"], b["time"]) and _near(a["hp_sum"], b["hp_sum"]), "cùng hạt giống phải ra đúng cùng kết quả")
	print("Trận thử: bên thắng %s sau %.1f giây, chiêu đã dùng %s" % [str(a["winner"]), a["time"], str(a["casts"])])
