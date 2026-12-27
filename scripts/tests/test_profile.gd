extends SceneTree
## Kiểm tra hồ sơ nhân viên và thành tựu, chạy: godot --headless --script res://scripts/tests/test_profile.gd

var _failures := 0
var _checks := 0


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _init() -> void:
	var path := "user://tp_profile.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var p := PlayerProfile.new(path)
	_expect(p.level() == 1 and p.start_ink_bonus() == 0 and p.rank_name() == "Thực tập sinh", "hồ sơ mới")
	var r1 := p.record_run({"ending": Endings.Ending.ROBBERY, "rooms": 4, "stage": 1, "lost": 1, "difficulty": 0})
	_expect(int(r1["xp"]) == 4 * 10 + 20 and r1["new"] == ["an_tuong"], "ván đầu: kinh nghiệm và thành tựu đầu tiên")
	var r2 := p.record_run({"ending": Endings.Ending.GOOD, "rooms": 30, "stage": 5, "lost": 0, "difficulty": 4, "relics": 4, "hardest_ratio": 0.05})
	var ids: Array = r2["new"]
	for id in ["doi_luong", "khong_thua", "dia_nguc", "qua_ai_3", "suu_tam", "sat_nut"]:
		_expect(ids.has(id), "mở thành tựu " + id)
	_expect(p.level() == 1 + (40 + 20 + 30 * 10 + 100) / 150 and p.start_ink_bonus() == (p.level() - 1) * 15, "cấp theo kinh nghiệm")
	_expect(bool(r2["level_up"]), "báo lên cấp")
	var again := p.record_run({"ending": Endings.Ending.GOOD, "rooms": 30, "stage": 5, "lost": 0, "difficulty": 4})
	_expect(not (again["new"] as Array).has("doi_luong"), "thành tựu không mở lại")
	for e in [Endings.Ending.BEGGAR, Endings.Ending.STARVED, Endings.Ending.ASYLUM]:
		p.record_run({"ending": e, "rooms": 1})
	_expect(p.endings_seen.size() == 5 and p.unlocked.has("du_ket_thuc"), "đủ 5 kết thúc")
	var q := PlayerProfile.new(path)
	_expect(q.xp == p.xp and q.runs == p.runs and q.unlocked == p.unlocked and q.endings_seen.size() == 5, "lưu và đọc lại")
	var lose := PlayerProfile.new("user://tp_none.json")
	var rl := lose.record_run({"ending": Endings.Ending.GOOD, "rooms": 20, "stage": 4, "lost": 3, "hardest_ratio": 0.5})
	_expect(not (rl["new"] as Array).has("khong_thua") and not (rl["new"] as Array).has("sat_nut"), "điều kiện chặt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tp_none.json"))
	# màn hằng ngày
	_expect(PlayerProfile.daily_seed(20261227) == PlayerProfile.daily_seed(20261227) and PlayerProfile.daily_seed(20261227) != PlayerProfile.daily_seed(20261228), "seed theo ngày")
	var dp := PlayerProfile.new("user://tp_daily.json")
	var rd := dp.record_run({"ending": Endings.Ending.GOOD, "rooms": 20, "stage": 4, "lost": 2, "daily": 20261227})
	_expect(int(rd["xp"]) == (200 + 100) * 2 and (rd["new"] as Array).has("hang_ngay") and (rd["new"] as Array).has("hang_ngay_thang"), "ván hằng ngày: kinh nghiệm x2 và thành tựu")
	_expect(dp.daily_results.has("20261227"), "ghi kết quả ngày")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tp_daily.json"))
	# luồng hằng ngày
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	var store := SaveManager.new("user://tp_run.json", "user://tp_res.json")
	store.clear_run()
	var pf := store.result_path.get_basename() + "_profile.json"
	if FileAccess.file_exists(pf):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pf))
	var f := GameFlow.new(rules, db, cat, store)
	f.profile.xp = 900   # cấp cao: màn hằng ngày vẫn không có thưởng cấp bậc
	_expect(f.start_daily(20270101) and f.run.daily == 20270101 and f.run.run_seed == PlayerProfile.daily_seed(20270101), "bắt đầu màn hằng ngày")
	_expect(f.run.difficulty == PlayerProfile.DAILY_DIFFICULTY and f.run.ink == roundi(rules.start_ink * Difficulty.factor(PlayerProfile.DAILY_DIFFICULTY, "start_ink")), "độ khó cố định, không thưởng cấp bậc")
	_expect(not f.start_daily(20270101) and f.start_daily(20270102), "mỗi ngày một lần")
	var g := GameFlow.new(rules, db, cat, store)
	_expect(g.continue_game() and g.run.daily == 20270102, "ván hằng ngày lưu và đọc lại")
	f.new_game("5")
	_expect(f.run.daily == 0, "ván thường không phải hằng ngày")
	store.clear_run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pf))
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
