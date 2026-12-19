extends SceneTree
## Kiểm tra việc 1.11 (công cụ đo cân bằng), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_balance.gd
## Khoảng kiểm ở đây rộng hơn khoảng mục tiêu (44% đến 56%) vì mẫu nhỏ nên nhiễu nhiều;
## đo kỹ thì dùng tools/balance_sim.gd với --n lớn.

var _failures := 0
var _checks := 0


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	_test_same_seed_same_report(db)
	_test_report_sanity(db)
	_test_tune_moves_stats(db)
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _test_same_seed_same_report(db: UnitDatabase) -> void:
	var a := BalanceHarness.run(db, 60, 5)
	var b := BalanceHarness.run(db, 60, 5)
	_check(a.wins == b.wins, "cùng hạt giống phải ra cùng số trận thắng")
	_check(is_equal_approx(a.median_duration, b.median_duration), "cùng hạt giống phải ra cùng thời lượng")
	var c := BalanceHarness.run(db, 60, 6)
	_check(a.wins != c.wins or a.median_duration != c.median_duration, "khác hạt giống thì kết quả khác")


func _test_report_sanity(db: UnitDatabase) -> void:
	var r := BalanceHarness.run(db, 400, 11)
	_check(r.battles == 400, "số trận ghi nhận đúng")
	_check(r.appearances.size() == db.ids().size(), "mọi quân đều có số liệu")
	for id: String in db.ids():
		_check(r.appearances[id] > 0, "%s có xuất hiện trong mẫu" % id)
		_check(r.wins[id] <= r.appearances[id], "%s: thắng không vượt số trận có mặt" % id)
		_check(r.win_rate[id] >= 0.35 and r.win_rate[id] <= 0.65, "%s: tỉ lệ thắng %.2f nằm trong khoảng rộng 35%% đến 65%%" % [id, r.win_rate[id]])
	_check(r.median_duration >= 15.0 and r.median_duration <= 45.0, "thời lượng trung vị %.1f giây hợp lý" % r.median_duration)
	_check(r.p25_duration <= r.median_duration and r.median_duration <= r.p75_duration, "p25 ≤ trung vị ≤ p75")
	_check(r.timeout_rate < 0.15, "hết giờ %.1f%% dưới 15%%" % (r.timeout_rate * 100.0))
	_check(r.min_win_rate() <= r.max_win_rate(), "min ≤ max")


func _test_tune_moves_stats(db: UnitDatabase) -> void:
	var before: Dictionary = {}
	for id: String in db.ids():
		before[id] = db.get_unit(id).mau
	BalanceHarness.tune(db, 1, 120, 3)
	var changed := false
	for id: String in db.ids():
		var ratio: float = db.get_unit(id).mau / before[id]
		_check(ratio >= 0.969 and ratio <= 1.0393, "%s: một vòng chỉnh đổi máu tối đa khoảng 3%% (tỉ lệ %.3f)" % [id, ratio])
		if not is_equal_approx(ratio, 1.0):
			changed = true
	_check(changed, "chỉnh phải làm đổi ít nhất một chỉ số")
