extends SceneTree
## Công cụ đo và chỉnh cân bằng quân, chạy không cần màn hình:
##   godot --headless --script res://tools/balance_sim.gd -- --n 1500 --seed 1
##   godot --headless --script res://tools/balance_sim.gd -- --n 1000 --seed 1 --tune 6
## Tuỳ chọn:
##   --n N        số trận mỗi đợt (mặc định 1000)
##   --seed S     hạt giống (mặc định 1)
##   --tune-tier T  chỉ chỉnh các quân cấp T (dùng cùng --tune)
##   --tune R     chỉnh chỉ số R vòng trong bộ nhớ rồi in bảng chỉ số mới (không ghi vào file)
## Mã thoát 1 nếu có quân ngoài khoảng tỉ lệ thắng cho phép (44% đến 56%), ngược lại 0.

const WIN_RATE_LOW := 0.44
const WIN_RATE_HIGH := 0.56


func _init() -> void:
	var n := 1000
	var p_seed := 1
	var tune_rounds := 0
	var tune_tier := 0
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		match args[i]:
			"--n":
				n = int(args[i + 1])
			"--seed":
				p_seed = int(args[i + 1])
			"--tune":
				tune_rounds = int(args[i + 1])
			"--tune-tier":
				tune_tier = int(args[i + 1])
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	if tune_rounds > 0:
		print("Chỉnh %d vòng, mỗi vòng %d trận..." % [tune_rounds, n])
		BalanceHarness.tune(db, tune_rounds, n, p_seed, 0.9, tune_tier)
	var report := BalanceHarness.run(db, n, p_seed + 100000)
	_print_report(db, report)
	if tune_rounds > 0:
		_print_stats(db)
	var ok := report.min_win_rate() >= WIN_RATE_LOW and report.max_win_rate() <= WIN_RATE_HIGH
	print("Kết luận: %s (khoảng cho phép %.0f%% đến %.0f%%)" % ["ĐẠT" if ok else "LỆCH", WIN_RATE_LOW * 100.0, WIN_RATE_HIGH * 100.0])
	AbilityRegistry.clear()
	quit(0 if ok else 1)


func _print_report(db: UnitDatabase, r: BalanceHarness.Report) -> void:
	print("%d trận: thời lượng trung vị %.1f giây (p25 %.1f, p75 %.1f), hết giờ %.1f%%, hòa %d" % [r.battles, r.median_duration, r.p25_duration, r.p75_duration, r.timeout_rate * 100.0, r.draws])
	for id: String in db.ids():
		var u: UnitData = db.get_unit(id)
		print("  %-26s giá %3d  thắng %.1f%%  (%d trận có mặt)" % [u.ten, u.gia, r.win_rate[id] * 100.0, r.appearances[id]])


func _print_stats(db: UnitDatabase) -> void:
	print("Chỉ số sau khi chỉnh (máu, sát thương):")
	for id: String in db.ids():
		var u: UnitData = db.get_unit(id)
		print("  %s: %d, %d" % [id, roundi(u.mau), roundi(u.sat_thuong)])
