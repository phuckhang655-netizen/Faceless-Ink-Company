extends SceneTree
## Kiểm tra bot chơi cả ván (tất định, luôn kết thúc), chạy: godot --headless --script res://scripts/tests/test_run_bot.gd

var _failures := 0
var _checks := 0


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var config := BattleConfig.from_dict(db.config)
	var table := SynergyTable.load_from_file()
	for skill in [0, 1]:
		var a: RunBot.Outcome = RunBot.play(rules, db, config, table, 77, skill)
		var b: RunBot.Outcome = RunBot.play(rules, db, config, table, 77, skill)
		_check(a.completed == b.completed and a.died_at_room == b.died_at_room and a.rooms_won == b.rooms_won and a.final_ink == b.final_ink, "skill %d: cùng seed ra cùng kết quả" % skill)
		_check(a.completed or a.died_at_room >= 0, "skill %d: ván kết thúc bằng thắng hoặc chết" % skill)
		_check(a.battles > 0 and a.stage_log.size() == a.battles, "skill %d: ghi log đủ số trận" % skill)
	# Lưu rồi đọc lại sau mỗi phòng không được làm đổi kết quả ván.
	for seed in [77, 5, 31]:
		var store := SaveManager.new("user://bot_run.json", "user://bot_result.json")
		var plain: RunBot.Outcome = RunBot.play(rules, db, config, table, seed, 1)
		var saved: RunBot.Outcome = RunBot.play(rules, db, config, table, seed, 1, store)
		_check(saved.ending != -2, "seed %d: file lưu luôn đọc lại được" % seed)
		_check(plain.ending == saved.ending and plain.rooms_won == saved.rooms_won and plain.final_ink == saved.final_ink and plain.final_hp == saved.final_hp and plain.battles == saved.battles, "seed %d: lưu và tải mỗi phòng không đổi kết quả (%d/%d trận, mực %d/%d)" % [seed, plain.rooms_won, saved.rooms_won, plain.final_ink, saved.final_ink])
		_check(not store.has_save() and store.load_last_result().get("ending", -9) == saved.ending, "seed %d: kết thúc xóa ô lưu và ghi hồ sơ" % seed)
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
