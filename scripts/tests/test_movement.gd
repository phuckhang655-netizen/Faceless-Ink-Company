extends SceneTree
## Kiểm tra việc 1.4 (chọn mục tiêu và di chuyển), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_movement.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _made: Array = []  # mọi quân đã tạo, để gỡ tham chiếu khi kết thúc


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	_test_reach()
	_test_targeting()
	_test_step()
	_test_two_sides_meet()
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


func _test_reach() -> void:
	_check(_near(BattleMovement.reach(_unit("ke_toan_vien", 0, Vector2.ZERO)), 0.9), "tầm với tầm đánh 1 phải là 0,9")
	_check(_near(BattleMovement.reach(_unit("thu_ky_phap_che", 0, Vector2.ZERO)), 1.9), "tầm với tầm đánh 2 phải là 1,9")
	_check(_near(BattleMovement.reach(_unit("luat_su", 0, Vector2.ZERO)), 2.9), "tầm với tầm đánh 3 phải là 2,9")


func _test_targeting() -> void:
	var me := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(-2, 0))
	var far := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(5, 0))
	var near_e := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(1, 1))
	var enemies: Array = [far, near_e]
	_check(BattleMovement.nearest_enemy(me, enemies) == near_e, "phải chọn kẻ địch gần nhất")
	near_e.hp = 0.0
	_check(BattleMovement.nearest_enemy(me, enemies) == far, "bỏ qua kẻ địch đã chết")
	far.hp = 0.0
	_check(BattleMovement.nearest_enemy(me, enemies) == null, "hết kẻ địch phải trả về null")
	_check(BattleMovement.nearest_enemy(me, []) == null, "danh sách rỗng phải trả về null")
	# Bằng khoảng cách: chọn quân đứng trước trong danh sách.
	var a := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(2, 0))
	var b := _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(-6, 0))
	var tie: Array = [a, b]
	_check(BattleMovement.nearest_enemy(me, tie) == a, "bằng khoảng cách phải chọn quân đứng trước danh sách")
	var tie_rev: Array = [b, a]
	_check(BattleMovement.nearest_enemy(me, tie_rev) == b, "thứ tự danh sách quyết định khi bằng khoảng cách")
	# Khiêu khích.
	var close := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(-1.5, 0))
	var taunter := _unit("bao_ve_tuan_tra", BattleUnit.Side.ENEMY, Vector2(8, 0))
	var pool: Array = [close, taunter]
	me.forced_target = taunter
	BattleMovement.update_target(me, pool)
	_check(me.target == taunter, "bị khiêu khích phải nhắm đúng kẻ khiêu khích dù ở xa")
	taunter.hp = 0.0
	BattleMovement.update_target(me, pool)
	_check(me.target == close, "kẻ khiêu khích chết thì quay về chọn gần nhất")


func _test_step() -> void:
	var me := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(0, 0))
	var foe := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(10, 0))
	me.target = foe
	var in_range := BattleMovement.step(me, 0.1)
	_check(not in_range, "ở xa thì chưa đủ tầm")
	_check(_near(me.position.x, 0.14) and _near(me.position.y, 0.0), "một bước 0,1 giây phải đi 0,14, thực tế %s" % str(me.position))
	# Không đi quá tầm: đặt sát ngưỡng.
	me.position = Vector2(10.0 - 0.95, 0.0)
	in_range = BattleMovement.step(me, 1.0)
	_check(in_range, "bước tiếp phải đủ tầm")
	_check(_near(foe.position.x - me.position.x, 0.9), "phải dừng đúng ở tầm 0,9, không đi quá, thực tế cách %f" % (foe.position.x - me.position.x))
	# Đã đủ tầm thì đứng yên.
	var before := me.position
	BattleMovement.step(me, 1.0)
	_check(me.position == before, "đã đủ tầm thì không di chuyển nữa")
	# Đi chéo.
	var diag := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(0, 0))
	diag.target = _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(3, 4))  # cách 5
	BattleMovement.step(diag, 1.0)
	_check(_near(diag.position.length(), 1.4) and _near(diag.position.x / diag.position.y, 0.75), "đi chéo phải đúng hướng và đúng tốc độ")
	# Làm chậm.
	var slow := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(0, 0))
	slow.target = _unit("luat_su", BattleUnit.Side.ENEMY, Vector2(10, 0))
	slow.move_speed_scale = 0.7
	BattleMovement.step(slow, 1.0)
	_check(_near(slow.position.x, 0.98), "làm chậm 30% phải đi 0,98 mỗi giây")
	# Không có mục tiêu hoặc đã chết.
	var idle := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, Vector2(1, 1))
	_check(not BattleMovement.step(idle, 1.0) and idle.position == Vector2(1, 1), "không có mục tiêu thì đứng yên")
	idle.target = foe
	idle.hp = 0.0
	BattleMovement.step(idle, 1.0)
	_check(idle.position == Vector2(1, 1), "quân đã chết không di chuyển")
	# Tầm đánh xa dừng sớm hơn.
	var ranged := _unit("luat_su", BattleUnit.Side.PLAYER, Vector2(0, 0))
	ranged.target = _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY, Vector2(6, 0))
	for i in 100:
		BattleMovement.step(ranged, 0.1)
	_check(_near(6.0 - ranged.position.x, 2.9), "quân tầm 3 phải dừng cách mục tiêu 2,9")


func _test_two_sides_meet() -> void:
	var player_grid := FormationGrid.new(BattleUnit.Side.PLAYER)
	var enemy_grid := FormationGrid.new(BattleUnit.Side.ENEMY)
	var p_tank := BattleUnit.new(_db.get_unit("ke_toan_vien"), BattleUnit.Side.PLAYER)
	var p_back := BattleUnit.new(_db.get_unit("chuyen_vien_truyen_thong"), BattleUnit.Side.PLAYER)
	var e_tank := BattleUnit.new(_db.get_unit("bao_ve_ca_dem"), BattleUnit.Side.ENEMY)
	var e_back := BattleUnit.new(_db.get_unit("luat_su"), BattleUnit.Side.ENEMY)
	_made.append_array([p_tank, p_back, e_tank, e_back])
	player_grid.place(p_tank, 0, 1)
	player_grid.place(p_back, 3, 1)
	enemy_grid.place(e_tank, 0, 1)
	enemy_grid.place(e_back, 3, 1)
	for g: FormationGrid in [player_grid, enemy_grid]:
		for u in g.units():
			var cell := g.find(u)
			u.position = g.cell_to_ground(cell.x, cell.y)
	_check(p_tank.position == Vector2(-1.5, 0.0) and e_tank.position == Vector2(1.5, 0.0), "vị trí xuất phát phải lấy từ ô lưới")
	var all: Array = player_grid.units() + enemy_grid.units()
	var t := 0.0
	var dt := 0.1
	var everyone_in_range := false
	while t < 15.0 and not everyone_in_range:
		t += dt
		everyone_in_range = true
		for u: BattleUnit in all:
			var foes: Array = enemy_grid.units() if u.side == BattleUnit.Side.PLAYER else player_grid.units()
			BattleMovement.update_target(u, foes)
			if not BattleMovement.step(u, dt):
				everyone_in_range = false
	_check(everyone_in_range, "sau tối đa 15 giây mọi quân phải vào tầm đánh")
	_check(t < 8.0, "hai bên phải gặp nhau trong vài giây, thực tế %.1f giây" % t)
	for u: BattleUnit in all:
		_check(is_finite(u.position.x) and is_finite(u.position.y), "vị trí không được là NaN hay vô cực")
		_check(BattleMovement.in_attack_range(u), "%s phải đủ tầm đánh" % u.data.ten)
