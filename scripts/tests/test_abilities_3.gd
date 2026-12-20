extends SceneTree
## Kiểm tra 4 chiêu của quân cấp 3 (Quyết toán, Trấn áp, Bão quảng cáo, Lệnh cấm), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_abilities_3.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _made: Array = []


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_test_data()
	_test_quyet_toan()
	_test_tran_ap()
	_test_bao_quang_cao()
	_test_lenh_cam()
	_test_full_battle()
	for u: BattleUnit in _made:
		u.release_refs()
	AbilityRegistry.clear()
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


func _test_data() -> void:
	var ids := ["ke_toan_truong", "doi_truong_bao_ve", "giam_doc_marketing", "truong_phong_phap_che"]
	var costs := [130, 140, 160, 170]
	var depts := ["Kế toán", "Bảo vệ", "Marketing", "Pháp chế"]
	for i in 4:
		var u := _db.get_unit(ids[i])
		_check(u != null and u.cap == 3, "%s là quân cấp 3" % ids[i])
		_check(u.gia == costs[i] and u.phong_ban == depts[i], "%s đúng giá và phòng ban theo GDD" % ids[i])
		_check(AbilityRegistry.has_ability(ids[i]), "%s có chiêu đăng ký" % ids[i])
	_check(not _db.purchasable().any(func(u: UnitData) -> bool: return u.cap == 3), "quân cấp 3 không có trong cửa hàng")


func _test_quyet_toan() -> void:
	var boss := _unit("ke_toan_truong", BattleUnit.Side.PLAYER, Vector2(-1, 0))
	var a := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(-2, 0))
	var dead := _unit("thu_quy", BattleUnit.Side.PLAYER, Vector2(-2, 1))
	var foe := _unit("ke_toan_vien", BattleUnit.Side.ENEMY, Vector2(1, 0))
	boss.hp = 100.0
	a.hp = 100.0
	dead.hp = 0.0
	foe.hp = 100.0
	AbilityLibrary.quyet_toan(boss, _ctx([boss, a, dead, foe]))
	_check(_near(boss.hp, 100.0 + boss.max_hp * 0.15), "hồi 15%% máu tối đa cho chính mình")
	_check(_near(a.hp, 100.0 + a.max_hp * 0.15), "hồi 15%% cho đồng minh")
	_check(dead.hp == 0.0, "quân chết không được hồi")
	_check(_near(foe.hp, 100.0), "kẻ địch không được hồi")
	boss.hp = boss.max_hp - 10.0
	AbilityLibrary.quyet_toan(boss, _ctx([boss]))
	_check(_near(boss.hp, boss.max_hp), "hồi không vượt máu tối đa")


func _test_tran_ap() -> void:
	var cap := _unit("doi_truong_bao_ve", BattleUnit.Side.PLAYER, Vector2(-1, 0))
	var ally := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(-2, 0))
	AbilityLibrary.tran_ap(cap, _ctx([cap, ally]))
	_check(_near(cap.attack_speed_scale, 1.5), "tăng 50%% tốc đánh")
	_check(_near(cap.damage_taken_scale, 0.8), "giảm 20%% sát thương nhận")
	_check(_near(ally.attack_speed_scale, 1.0) and _near(ally.damage_taken_scale, 1.0), "chỉ tác dụng lên chính mình")
	cap.tick_effects(5.1)
	_check(_near(cap.attack_speed_scale, 1.0) and _near(cap.damage_taken_scale, 1.0), "hết 5 giây thì hoàn lại")


func _test_bao_quang_cao() -> void:
	var gd := _unit("giam_doc_marketing", BattleUnit.Side.PLAYER, Vector2(-3, 0))
	var e1 := _unit("ke_toan_vien", BattleUnit.Side.ENEMY, Vector2(1, 0))      # giáp 0.15
	var e2 := _unit("thu_quy", BattleUnit.Side.ENEMY, Vector2(2, 1))           # giáp 0
	var e3 := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(3, -1))
	var dead := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(4, 0))
	var ally := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(-2, 0))
	dead.hp = 0.0
	var h1 := e1.hp
	var h2 := e2.hp
	var h3 := e3.hp
	var ha := ally.hp
	var ctx := _ctx([gd, e1, e2, e3, dead, ally])
	AbilityLibrary.bao_quang_cao(gd, ctx)
	_check(_near(h1 - e1.hp, gd.attack * 0.85), "kẻ địch 1 nhận 1 lần sát thương trừ giáp")
	_check(_near(h2 - e2.hp, gd.attack) and _near(h3 - e3.hp, gd.attack), "mọi kẻ địch còn sống đều trúng")
	_check(dead.hp == 0.0 and _near(ally.hp, ha), "quân chết và đồng minh không bị ảnh hưởng")
	_check(e2.energy > 0.0, "mục tiêu trúng đòn được cộng năng lượng")


func _test_lenh_cam() -> void:
	var boss := _unit("truong_phong_phap_che", BattleUnit.Side.PLAYER, Vector2(-3, 0))
	var weak := _unit("thu_ky_phap_che", BattleUnit.Side.ENEMY, Vector2(1, 0))         # công 17
	var strong := _unit("bao_ve_tuan_tra", BattleUnit.Side.ENEMY, Vector2(1, 1))       # công 35
	var mid := _unit("nhan_vien_marketing", BattleUnit.Side.ENEMY, Vector2(1, 2))      # công 33
	AbilityLibrary.lenh_cam(boss, _ctx([boss, weak, strong, mid]))
	_check(_near(strong.attack_speed_scale, 0.4) and _near(mid.attack_speed_scale, 0.4), "hai kẻ địch công cao nhất bị giảm 60%% tốc đánh")
	_check(_near(weak.attack_speed_scale, 1.0), "kẻ yếu hơn không bị")
	strong.tick_effects(4.1)
	_check(_near(strong.attack_speed_scale, 1.0), "hết 4 giây thì hoàn lại")
	# chỉ còn một kẻ địch: không lỗi
	var lone := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(1, 0))
	AbilityLibrary.lenh_cam(boss, _ctx([boss, lone]))
	_check(_near(lone.attack_speed_scale, 0.4), "một kẻ địch thì chỉ giảm một")
	AbilityLibrary.lenh_cam(boss, _ctx([boss]))
	_check(true, "không có kẻ địch thì không lỗi")


func _test_full_battle() -> void:
	# Mỗi quân cấp 3 thi triển chiêu ít nhất một lần trong trận thật với đội đối diện đông.
	var ids := ["ke_toan_truong", "doi_truong_bao_ve", "giam_doc_marketing", "truong_phong_phap_che"]
	var casts: Dictionary = {}
	for id: String in ids:
		for s in 6:
			var cfg := BattleConfig.from_dict(_db.config)
			var ctx := BattleContext.new(cfg, s + 1)
			var p: Array = [BattleUnit.new(_db.get_unit(id), BattleUnit.Side.PLAYER), BattleUnit.new(_db.get_unit("ke_toan_vien"), BattleUnit.Side.PLAYER)]
			var e: Array = [BattleUnit.new(_db.get_unit("luat_su"), BattleUnit.Side.ENEMY), BattleUnit.new(_db.get_unit("bao_ve_tuan_tra"), BattleUnit.Side.ENEMY), BattleUnit.new(_db.get_unit("thu_quy"), BattleUnit.Side.ENEMY)]
			FormationGrid.auto_layout(p, BattleUnit.Side.PLAYER)
			FormationGrid.auto_layout(e, BattleUnit.Side.ENEMY)
			var r := BattleRunner.new(ctx, p, e).run_to_end()
			casts[id] = int(casts.get(id, 0)) + int(r.ability_casts.get(id, 0))
			_check(r.duration > 0.0 and r.duration <= 60.5, "trận có %s kết thúc trong giới hạn" % id)
	for id: String in ids:
		_check(int(casts[id]) > 0, "%s thi triển được chiêu trong trận thật" % id)
