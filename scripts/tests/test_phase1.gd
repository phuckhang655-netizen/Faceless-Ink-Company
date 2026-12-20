extends SceneTree
## Kiểm tra nhanh các việc 1.1 đến 1.3, chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_phase1.gd
## Thoát với mã 0 nếu đạt, mã 1 nếu có lỗi.

var _failures := 0
var _checks := 0


func _init() -> void:
	_test_database()
	_test_battle_unit()
	_test_grid()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _near(a: float, b: float) -> bool:
	return is_equal_approx(a, b)


func _test_database() -> void:
	var db := UnitDatabase.load_from_file()
	_check(db.units.size() == 12, "phải nạp đủ 12 quân, thực tế %d" % db.units.size())
	_check(db.has_unit("ke_toan_vien"), "thiếu ke_toan_vien")
	var kt := db.get_unit("ke_toan_vien")
	_check(kt != null and kt.mau == 395.0, "máu Kế toán viên phải là 395")
	_check(kt != null and kt.tam_danh == 1 and _near(kt.giap, 0.15), "tầm/giáp Kế toán viên sai")
	_check(db.by_tier(1).size() == 4, "phải có 4 quân cấp 1")
	_check(db.by_tier(2).size() == 4, "phải có 4 quân cấp 2")
	_check(db.by_tier(3).size() == 4, "phải có 4 quân cấp 3")
	_check(db.purchasable().size() == 8, "chỉ 8 quân cấp 1 và 2 mua được, cấp 3 không bán")
	_check(int(db.config.get("energy_max", 0)) == 100, "energy_max phải là 100")
	_check(db.get_unit("khong_ton_tai") == null, "id lạ phải trả về null")
	var bad := UnitData.from_dict({"id": "x"})
	_check(bad == null, "dữ liệu thiếu trường phải trả về null")


func _test_battle_unit() -> void:
	var db := UnitDatabase.load_from_file()
	var data := db.get_unit("ke_toan_vien")  # giáp 15%
	var u := BattleUnit.new(data, BattleUnit.Side.PLAYER)
	_check(_near(u.hp, 395.0) and u.alive, "quân mới phải đầy máu và còn sống")
	var dealt := u.take_damage(100.0)
	_check(_near(dealt, 85.0), "100 sát thương qua giáp 15%% phải còn 85, thực tế %f" % dealt)
	_check(_near(u.hp, 310.0), "máu sau khi nhận đòn phải là 310")
	var healed := u.heal(1000.0)
	_check(_near(healed, 85.0) and _near(u.hp, 395.0), "hồi máu không được vượt máu tối đa")
	u.take_damage(100000.0)
	_check(not u.alive and _near(u.hp, 0.0), "quân hết máu phải chết")
	_check(_near(u.take_damage(50.0), 0.0), "quân đã chết không nhận thêm sát thương")
	_check(_near(u.heal(50.0), 0.0), "quân đã chết không hồi máu được")
	var scaled := BattleUnit.new(data, BattleUnit.Side.ENEMY, 2.0)
	_check(_near(scaled.max_hp, 790.0) and _near(scaled.attack, 30.0), "hệ số sức mạnh x2 phải nhân đôi máu và sát thương")


func _test_grid() -> void:
	var db := UnitDatabase.load_from_file()
	var grid := FormationGrid.new(BattleUnit.Side.PLAYER)
	var a := BattleUnit.new(db.get_unit("ke_toan_vien"), BattleUnit.Side.PLAYER)
	var b := BattleUnit.new(db.get_unit("luat_su"), BattleUnit.Side.PLAYER)
	_check(grid.place(a, 0, 1), "đặt quân vào ô trống phải được")
	_check(not grid.place(b, 0, 1), "không được đặt vào ô đã có quân")
	_check(not grid.place(b, 4, 0) and not grid.place(b, 0, 3) and not grid.place(b, -1, 0), "ô ngoài lưới phải bị từ chối")
	_check(not grid.place(a, 3, 2), "một quân không được đặt hai ô")
	_check(grid.place(b, 3, 2), "đặt quân thứ hai")
	_check(grid.count() == 2, "lưới phải có 2 quân")
	_check(grid.find(a) == Vector2i(0, 1) and grid.find(b) == Vector2i(3, 2), "find phải trả đúng ô")
	_check(grid.get_unit(0, 1) == a, "get_unit trả sai quân")
	_check(grid.remove_at(0, 1) == a and grid.count() == 1, "remove_at phải lấy đúng quân ra")
	_check(grid.find(a) == Vector2i(-1, -1), "quân đã gỡ không còn trong lưới")
	var enemy_grid := FormationGrid.new(BattleUnit.Side.ENEMY)
	var wp := grid.cell_to_world(0, 1)
	var we := enemy_grid.cell_to_world(0, 1)
	_check(wp.x < 0.0 and we.x > 0.0, "phe người chơi bên trái, phe địch bên phải")
	_check(_near(wp.z, 0.0), "cột giữa phải ở z = 0")
	_check(absf(grid.cell_to_world(3, 0).x) > absf(grid.cell_to_world(0, 0).x), "hàng sau phải xa giữa sân hơn hàng trước")
	grid.clear()
	_check(grid.count() == 0, "clear phải xoá hết quân")
