extends SceneTree
## Kiểm tra việc 1.10 (nút tăng tốc ×2), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_battle_clock.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _config: BattleConfig
var _made: Array = []


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_test_clock_basics()
	_test_clock_limits()
	_test_same_result_any_speed()
	_test_driver()
	_test_button()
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


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) < eps


func _runner(p_seed: int) -> BattleRunner:
	var p_ids := ["ke_toan_vien", "thu_quy", "nhan_vien_marketing", "bao_ve_ca_dem"]
	var e_ids := ["bao_ve_tuan_tra", "chuyen_vien_truyen_thong", "luat_su", "thu_ky_phap_che"]
	var teams: Array = []
	for side in 2:
		var ids: Array = p_ids if side == 0 else e_ids
		var grid := FormationGrid.new(side)
		var units: Array = []
		for i in ids.size():
			var u := BattleUnit.new(_db.get_unit(ids[i]), side)
			grid.place(u, floori(float(i) / 3.0), i % 3)
			units.append(u)
			_made.append(u)
		grid.place_units_on_ground()
		teams.append(units)
	return BattleRunner.new(BattleContext.new(_config, p_seed), teams[0], teams[1])


func _test_clock_basics() -> void:
	var c := BattleClock.new()
	_check(_near(c.speed, 1.0) and c.label() == "x1", "mặc định tốc độ x1")
	_check(c.advance(0.05) == 0, "chưa đủ một bước thì chưa chạy")
	_check(c.advance(0.05) == 1, "dồn đủ 0,1 giây thì chạy một bước")
	_check(c.advance(0.25) == 2, "0,25 giây chạy 2 bước")
	_check(c.advance(0.05) == 1, "phần dư 0,05 được giữ lại và cộng với 0,05 mới")
	_check(c.advance(0.0) == 0 and c.advance(-1.0) == 0, "thời gian bằng 0 hoặc âm thì không chạy")
	_check(c.toggle() == 2.0 and c.label() == "x2", "toggle sang x2")
	_check(c.advance(0.05) == 1, "ở x2, 0,05 giây thật chạy một bước")
	_check(c.advance(0.1) == 2, "ở x2, 0,1 giây thật chạy hai bước")
	_check(c.toggle() == 4.0 and c.label() == "x4", "toggle sang x4")
	_check(c.advance(0.025) == 1, "ở x4, 0,025 giây thật chạy một bước")
	_check(c.toggle() == 1.0 and c.label() == "x1", "toggle quay về x1")
	c.toggle_pause()
	_check(c.advance(1.0) == 0, "tạm dừng thì không chạy bước nào")
	c.toggle_pause()
	_check(c.advance(0.1) == 1, "hết tạm dừng chạy lại bình thường")
	_check(c.set_speed(2.0) and _near(c.speed, 2.0), "set_speed giá trị hợp lệ")
	_check(not c.set_speed(3.0) and not c.set_speed(0.0) and not c.set_speed(-2.0) and _near(c.speed, 2.0), "giá trị không hợp lệ bị từ chối, tốc độ giữ nguyên")
	# Đổi tốc độ giữa chừng không làm mất phần dư.
	var d := BattleClock.new()
	d.advance(0.05)
	d.toggle()
	_check(d.advance(0.025) == 1, "0,05 dư + 0,025 x 2 = 0,1 thì chạy một bước")
	d.advance(0.025)  # dồn 0,05 giây mô phỏng ở x2
	d.reset()
	_check(_near(d.speed, 2.0), "reset giữ nguyên tốc độ")
	_check(d.advance(0.025) == 0, "reset xoá phần dư: 0,025 giây thật ở x2 mới chỉ được 0,05, chưa đủ một bước")
	_check(d.advance(0.025) == 1, "dồn tiếp đủ 0,1 giây mô phỏng thì chạy một bước")


func _test_clock_limits() -> void:
	var c := BattleClock.new()
	_check(c.advance(10.0) == BattleClock.MAX_STEPS_PER_FRAME, "khung hình quá dài bị chặn ở mức tối đa")
	_check(c.advance(0.0) == 0 and c.advance(0.05) == 0, "phần thừa bị bỏ, không chạy bù ở khung sau")
	_check(c.advance(0.05) == 1, "sau đó đồng hồ chạy bình thường")
	# 60 khung hình/giây ở x1 và x2: tổng số bước sau 1 giây thật.
	for spd in [1.0, 2.0]:
		var k := BattleClock.new()
		k.set_speed(spd)
		var steps := 0
		for i in 60:
			steps += k.advance(1.0 / 60.0)
		var expected := int(10.0 * spd)
		_check(absi(steps - expected) <= 1, "x%d: 1 giây thật phải chạy khoảng %d bước, thực tế %d" % [int(spd), expected, steps])


## Chạy cùng một trận với các tốc độ và nhịp khung hình khác nhau: kết quả phải giống hệt.
func _drive(p_seed: int, schedule: Callable) -> Dictionary:
	var runner := _runner(p_seed)
	var clock := BattleClock.new()
	runner.start()
	var real := 0.0
	var frame := 0
	while not runner.finished and frame < 20000:
		var s: Array = schedule.call(frame)  # [delta, speed]
		clock.set_speed(s[1])
		real += s[0]
		for i in clock.advance(s[0]):
			runner.step()
			if runner.finished:
				break
		frame += 1
	var r := runner.result
	return {"winner": r.winner, "duration": r.duration, "php": r.player_hp_left, "ehp": r.enemy_hp_left, "real": real, "dead": r.player_dead.size() + r.enemy_dead.size()}


func _test_same_result_any_speed() -> void:
	var a := _drive(7, func(_f: int) -> Array: return [1.0 / 60.0, 1.0])
	var b := _drive(7, func(_f: int) -> Array: return [1.0 / 60.0, 2.0])
	var c := _drive(7, func(f: int) -> Array: return [0.033 if f % 3 == 0 else 0.017, 2.0 if (f / 40) % 2 == 0 else 1.0])
	var d := _drive(7, func(_f: int) -> Array: return [0.4, 2.0])  # khung hình dài, nhiều bước mỗi khung
	for other: Dictionary in [b, c, d]:
		_check(other["winner"] == a["winner"] and _near(other["duration"], a["duration"]), "mọi tốc độ và nhịp khung hình phải cùng bên thắng và thời lượng")
		_check(_near(other["php"], a["php"]) and _near(other["ehp"], a["ehp"]) and other["dead"] == a["dead"], "mọi tốc độ phải cùng máu còn lại và số quân chết")
	_check(_near(a["real"], a["duration"], 0.2), "x1: thời gian thật xấp xỉ thời lượng trận, thực tế %.2f so với %.2f" % [a["real"], a["duration"]])
	_check(_near(b["real"], a["duration"] / 2.0, 0.2), "x2: thời gian thật xấp xỉ một nửa, thực tế %.2f" % b["real"])


func _test_driver() -> void:
	var driver := BattleDriver.new()
	var got: Array = []
	driver.battle_finished.connect(func(res: BattleRunner.BattleResult) -> void: got.append(res))
	var runner := _runner(7)
	driver.tick(1.0)
	_check(got.is_empty(), "chưa start thì tick không làm gì")
	driver.start(runner)
	_check(got.is_empty() and not runner.finished, "start không kết thúc trận có đủ quân")
	driver.paused = true
	driver.tick(1.0)
	_check(_near(runner.ctx.time, 0.0), "tạm dừng thì trận không tiến")
	driver.paused = false
	driver.tick(0.1)
	_check(_near(runner.ctx.time, 0.1), "tick 0,1 giây ở x1 chạy một bước")
	driver.clock.toggle()
	driver.tick(0.1)
	_check(_near(runner.ctx.time, 0.3), "tick 0,1 giây ở x2 chạy hai bước")
	var guard := 0
	while got.is_empty() and guard < 5000:
		driver.tick(0.1)
		guard += 1
	_check(got.size() == 1 and got[0] == runner.result, "hết trận phải phát tín hiệu đúng một lần kèm kết quả")
	var count_before := got.size()
	for i in 20:
		driver.tick(0.1)
	_check(got.size() == count_before, "sau khi kết thúc không phát tín hiệu lần nữa")
	# Trận kết thúc ngay khi bắt đầu (một phe không có quân).
	var d2 := BattleDriver.new()
	var got2: Array = []
	d2.battle_finished.connect(func(res: BattleRunner.BattleResult) -> void: got2.append(res))
	d2.start(BattleRunner.new(BattleContext.new(_config, 1), [], []))
	_check(got2.size() == 1 and got2[0].winner == BattleRunner.DRAW, "trận rỗng phải phát tín hiệu ngay trong start")
	driver.free()
	d2.free()


func _test_button() -> void:
	var clock := BattleClock.new()
	var button := SpeedButton.new()
	button.bind(clock)
	_check(button.text == "x1", "nút ban đầu hiện x1")
	button.pressed.emit()
	_check(_near(clock.speed, 2.0) and button.text == "x2", "bấm nút thì sang x2 và đổi nhãn")
	button.pressed.emit()
	_check(_near(clock.speed, 4.0) and button.text == "x4", "bấm lần nữa sang x4")
	button.pressed.emit()
	_check(_near(clock.speed, 1.0) and button.text == "x1", "bấm lần ba thì quay về x1")
	button.bind(clock)  # bind lần hai không được nối tín hiệu hai lần
	button.pressed.emit()
	_check(_near(clock.speed, 2.0), "bind hai lần không được làm một cú bấm đổi tốc độ hai lần")
	_check(button.custom_minimum_size.x >= 120.0 and button.custom_minimum_size.y >= 64.0, "nút phải đủ lớn để chạm trên điện thoại")
	button.free()
