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
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
