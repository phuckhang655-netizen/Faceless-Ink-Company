extends SceneTree
## Kiểm tra việc 2.7 (gộp quân ★2/★3), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_unit_merge.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_test_rules()
	_test_basic_merge()
	_test_no_merge()
	_test_cascade()
	_test_max_star()
	_test_shop_auto_merge()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _add(run: RunState, id: String, n: int = 1) -> Array:
	var out: Array = []
	for i in n:
		var u := BattleUnit.new(_db.get_unit(id), BattleUnit.Side.PLAYER)
		run.add_unit(u)
		out.append(u)
	return out


func _test_rules() -> void:
	_check(_rules.max_star() == 3, "có 3 mức sao")
	_check(is_equal_approx(_rules.star_multiplier(1), 1.0) and is_equal_approx(_rules.star_multiplier(2), 1.8), "★1 ×1, ★2 ×1.8")
	_check(is_equal_approx(_rules.star_multiplier(3), 3.24), "★3 ×3.24")
	_check(is_equal_approx(_rules.star_multiplier(9), 3.24) and is_equal_approx(_rules.star_multiplier(0), 1.0), "sao ngoài phạm vi bị ép")
	_check(BattleUnit.new(_db.get_unit("luat_su"), 0).star == 1, "quân mới là ★1")


func _test_basic_merge() -> void:
	var run := RunState.new(_rules, 1)
	var other: BattleUnit = _add(run, "luat_su")[0]
	var trio := _add(run, "ke_toan_vien", 3)
	var tail: BattleUnit = _add(run, "thu_quy")[0]
	_check(UnitMerge.find_group(run) == ["ke_toan_vien", 1], "tìm thấy nhóm Kế toán ★1")
	var m := UnitMerge.merge(run, "ke_toan_vien", 1)
	_check(m != null and m.star == 2, "gộp ra quân ★2")
	_check(run.roster.size() == 3, "3 quân thành 1: còn 3 quân trong đội")
	_check(run.roster == [other, m, tail], "quân mới đứng ở vị trí quân đầu nhóm")
	_check(absf(m.max_hp - 395.0 * 1.8) < 0.01 and absf(m.hp - m.max_hp) < 0.01, "máu ×1.8 và đầy máu")
	_check(absf(m.attack - 15.0 * 1.8) < 0.01, "sát thương ×1.8")
	_check(absf(m.armor - 0.15) < 0.0001 and is_equal_approx(m.attack_speed, 0.8) and m.attack_range == 1, "giáp, tốc đánh, tầm đánh giữ nguyên")
	_check(m.ink_value == 75, "vốn = tổng 3 quân (25×3)")
	_check(not run.roster.has(trio[0]) and not run.roster.has(trio[2]), "quân thành phần đã bị loại")
	_check(m.side == BattleUnit.Side.PLAYER, "giữ phe người chơi")
	_check(UnitMerge.find_group(run).is_empty(), "hết nhóm gộp được")
	run.release()


func _test_no_merge() -> void:
	var run := RunState.new(_rules, 1)
	_add(run, "ke_toan_vien", 2)
	_add(run, "luat_su", 2)
	_check(UnitMerge.find_group(run).is_empty(), "mỗi loại 2 quân thì chưa gộp")
	_check(UnitMerge.merge(run, "ke_toan_vien", 1) == null and run.roster.size() == 4, "merge thiếu quân trả về null, không đổi gì")
	_check(UnitMerge.auto_merge(run).is_empty(), "auto_merge không làm gì")
	var s2: BattleUnit = _add(run, "ke_toan_vien")[0]
	s2.star = 2
	_check(UnitMerge.find_group(run).is_empty(), "khác sao thì không gộp chung")
	_check(UnitMerge.merge(run, "ke_toan_vien", 0) == null, "sao không hợp lệ bị từ chối")
	run.release()


func _test_cascade() -> void:
	var run := RunState.new(_rules, 1)
	_add(run, "thu_quy", 9)
	var merges := UnitMerge.auto_merge(run)
	_check(merges.size() == 4, "9 quân: 3 lần gộp ★2 rồi 1 lần gộp ★3 (được %d)" % merges.size())
	_check(run.roster.size() == 1 and run.roster[0].star == 3, "còn 1 quân ★3")
	var u: BattleUnit = run.roster[0]
	_check(absf(u.max_hp - 540.0 * 3.24) < 0.05, "máu ★3 = 540×3.24")
	_check(u.ink_value == 55 * 9, "vốn ★3 = 9 quân gốc (495)")
	_check(merges[3]["star"] == 3 and merges[0]["star"] == 2, "ghi lại thứ tự gộp")
	run.release()
	# 4 quân: chỉ gộp 3, còn 1 lẻ
	var r2 := RunState.new(_rules, 1)
	_add(r2, "luat_su", 4)
	UnitMerge.auto_merge(r2)
	_check(r2.roster.size() == 2, "4 quân gộp còn 2 (1 ★2 + 1 lẻ)")
	r2.release()


func _test_max_star() -> void:
	var run := RunState.new(_rules, 1)
	for u: BattleUnit in _add(run, "luat_su", 3):
		u.star = 3
	_check(UnitMerge.find_group(run).is_empty(), "3 quân ★3 không gộp thêm")
	_check(UnitMerge.merge(run, "luat_su", 3) == null and run.roster.size() == 3, "không có ★4")
	run.release()


func _test_shop_auto_merge() -> void:
	var run := RunState.new(_rules, 12)
	run.add_ink(5000)
	_add(run, "thu_ky_phap_che", 2)
	var shop := Shop.new(run, _db, 0)
	shop.offers = ["thu_ky_phap_che", "luat_su", "", "", ""]
	_check(shop.buy(1) == Shop.Result.OK and shop.last_merges.is_empty(), "mua quân khác loại: không gộp")
	_check(run.roster.size() == 3, "đội có 3 quân")
	shop.offers[0] = "thu_ky_phap_che"
	_check(shop.buy(0) == Shop.Result.OK, "mua quân thứ 3 cùng loại")
	_check(shop.last_merges.size() == 1 and shop.last_merges[0]["star"] == 2, "mua xong tự gộp ★2")
	_check(run.roster.size() == 2, "đội hình chỉ còn 2 quân")
	_check(shop.buy(0) == Shop.Result.SOLD_OUT and shop.last_merges.is_empty(), "lần mua hỏng xóa danh sách gộp")
	var merged: BattleUnit = run.roster[0]
	var shop2 := Shop.new(run, _db, 1)
	_check(shop2.sell_value(merged) == roundi(60 * 0.7), "bán quân gộp theo tổng vốn (60 → 42)")
	run.release()
