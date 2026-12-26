extends SceneTree
## Kiểm tra việc 2.1 (trạng thái ván và luật chạy), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_run_state.gd

var _failures := 0
var _checks := 0


func _init() -> void:
	var rules := RunRules.load_from_file()
	_test_rules(rules)
	_test_resources(rules)
	_test_progression(rules)
	_test_seeds(rules)
	_test_roster(rules)
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _test_rules(rules: RunRules) -> void:
	_check(rules.valid, "file luật nạp hợp lệ")
	_check(rules.start_ink == 150 and rules.max_hp == 100 and rules.wage_debt == 2000, "hằng số khởi đầu đúng GDD")
	_check(rules.stages.size() == 5, "có 5 ải")
	var wages := [100, 150, 230, 320, 450]
	var hp_base := [8, 10, 12, 15, 18]
	var chance := [0.20, 0.30, 0.40, 0.50, 0.60]
	var cap := [0.15, 0.20, 0.25, 0.30, 0.30]
	var power := [0.9, 1.1, 1.25, 1.3, 1.3]
	for i in 5:
		var s := rules.stage(i + 1)
		_check(rules.base_wage(i + 1) == wages[i], "lương ải %d" % (i + 1))
		_check(int(s["lose_hp_base"]) == hp_base[i], "máu mất ải %d" % (i + 1))
		_check(is_equal_approx(float(s["ink_loss_chance"]), chance[i]), "xác suất mất mực ải %d" % (i + 1))
		_check(is_equal_approx(float(s["ink_loss_max"]), cap[i]), "trần mất mực ải %d" % (i + 1))
		_check(is_equal_approx(rules.enemy_power(i + 1), power[i]), "hệ số quân địch ải %d" % (i + 1))
		_check(String(s["name"]) != "" and String(s["boss"]) != "" and String(s["boss_rule"]) != "", "ải %d có tên, boss và luật boss" % (i + 1))
	var w3 := 0.0
	for k: String in rules.room3_weights:
		w3 += float(rules.room3_weights[k])
	_check(is_equal_approx(w3, 100.0), "trọng số phòng 3 cộng đủ 100")
	var w4 := 0.0
	for k: String in rules.room4_weights:
		w4 += float(rules.room4_weights[k])
	_check(is_equal_approx(w4, 100.0), "trọng số phòng 4 cộng đủ 100")
	# số ô ra trận: 4, 5, 6, 7, 8
	for i in 5:
		_check(rules.field_slots(i + 1) == 4 + i, "ô ra trận ải %d" % (i + 1))
	_check(rules.field_slots(5, 3) == 8, "ô ra trận không vượt tối đa 8 dù có hợp đồng")
	_check(rules.field_slots(1, 2) == 6, "hợp đồng quỷ cộng thêm ô")
	_check(rules.stage(99).get("name") == rules.stage(5)["name"], "ải ngoài phạm vi bị ép về ải 5")
	var bad := RunRules.from_dict({})
	_check(not bad.valid, "luật thiếu dữ liệu bị đánh dấu không hợp lệ")


func _test_resources(rules: RunRules) -> void:
	var s := RunState.new(rules, 1)
	_check(s.ink == 150 and s.hp == 100 and s.max_hp == 100, "khởi đầu 150 mực, 100 máu")
	_check(s.alive, "mới vào ván còn sống")
	s.add_ink(50)
	_check(s.ink == 200, "cộng mực")
	s.add_ink(-30)
	_check(s.ink == 200, "cộng số âm bị bỏ qua")
	_check(s.spend_ink(80) and s.ink == 120, "tiêu mực khi đủ")
	_check(not s.spend_ink(121) and s.ink == 120, "không đủ mực thì không trừ")
	_check(not s.spend_ink(-5) and s.ink == 120, "tiêu số âm bị từ chối")
	_check(s.spend_ink(120) and s.ink == 0, "tiêu hết sạch được")
	_check(s.lose_hp(30) == 30 and s.hp == 70, "mất máu")
	_check(s.heal(10) == 10 and s.hp == 80, "hồi máu")
	_check(s.heal(500) == 20 and s.hp == 100, "hồi máu không vượt tối đa")
	_check(s.lose_hp(500) == 100 and s.hp == 0 and not s.alive, "mất máu không âm, hết máu thì chết")
	_check(s.lose_hp(5) == 0, "đã chết thì không mất thêm")


func _test_progression(rules: RunRules) -> void:
	var s := RunState.new(rules, 1)
	_check(s.stage == 1 and s.room == 1 and s.room_index() == 0, "bắt đầu ở ải 1 phòng 1")
	_check(s.field_slots() == 4, "ải 1 có 4 ô")
	var visited := 1
	var last_index := 0
	var expect_total := 0
	for st in range(1, 6):
		expect_total += RunPlan.layer_count(rules, 1, st)
	while s.advance_room():
		visited += 1
		_check(s.room_index() > last_index, "mã phòng luôn tăng (đang ở %d)" % s.room_index())
		last_index = s.room_index()
	_check(visited == expect_total, "đi qua đúng %d lớp (được %d)" % [expect_total, visited])
	_check(s.rooms_done() == expect_total, "rooms_done đếm đủ")
	_check(s.stage == 5 and s.room == RunPlan.layer_count(rules, 1, 5) and s.completed, "hết ván ở lớp cuối ải 5, đánh dấu hoàn thành")
	_check(not s.advance_room(), "hết ván rồi thì không đi tiếp")
	_check(s.field_slots() == 8, "ải 5 có 8 ô")
	var t := RunState.new(rules, 1)
	for i in RunPlan.layer_count(rules, 1, 1):
		t.advance_room()
	_check(t.stage == 2 and t.room == 1, "hết lớp cuối sang ải 2 lớp 1")
	_check(t.field_slots() == 5, "ải 2 có 5 ô")


func _test_seeds(rules: RunRules) -> void:
	var a := RunState.new(rules, 12345)
	var b := RunState.new(rules, 12345)
	var seen: Dictionary = {}
	for i in 25:
		var sa := a.room_seed(i)
		_check(sa == b.room_seed(i), "cùng hạt giống ván thì cùng hạt giống phòng %d" % i)
		_check(sa >= 0 and sa <= 0x7FFFFFFF, "hạt giống phòng %d nằm trong khoảng không âm" % i)
		seen[sa] = true
	_check(seen.size() == 25, "25 phòng có 25 hạt giống khác nhau")
	_check(a.room_seed(3) != a.room_seed(3, 1), "muối khác thì hạt giống khác")
	_check(a.room_seed(3) != RunState.new(rules, 54321).room_seed(3), "ván khác thì hạt giống phòng khác")
	# hạt giống phòng không phụ thuộc lịch sử
	var before := a.room_rng(7).randi()
	a.add_ink(10)
	a.lose_hp(20)
	for i in 3:
		a.advance_room()
	_check(a.room_rng(7).randi() == before, "giá trị ngẫu nhiên phòng 7 không đổi dù trạng thái ván đổi")
	_check(a.room_seed() == a.room_seed(a.room_index()), "không truyền chỉ số thì lấy phòng hiện tại")
	# hạt giống lớn không gây tràn
	var big := RunState.new(rules, 0x7FFFFFFFFFFF)
	for i in 25:
		var sd := big.room_seed(i)
		_check(sd >= 0 and sd <= 0x7FFFFFFF, "hạt giống ván rất lớn vẫn hợp lệ ở phòng %d" % i)


func _test_roster(rules: RunRules) -> void:
	AbilityRegistry.clear()
	var db := UnitDatabase.load_from_file()
	var s := RunState.new(rules, 1)
	var u := BattleUnit.new(db.get_unit("ke_toan_vien"), BattleUnit.Side.PLAYER)
	s.add_unit(u)
	s.add_unit(u)
	_check(s.roster.size() == 1, "thêm trùng một quân không tạo bản sao")
	_check(not s.remove_unit(BattleUnit.new(db.get_unit("luat_su"), BattleUnit.Side.PLAYER)), "xóa quân không thuộc đội trả về false")
	_check(s.remove_unit(u) and s.roster.is_empty(), "xóa quân thuộc đội")
	s.extra_field_slots = 2
	_check(s.field_slots() == 6, "ô thêm từ hợp đồng được tính")
	s.add_unit(u)
	s.release()
	_check(s.roster.is_empty(), "release dọn danh sách")
