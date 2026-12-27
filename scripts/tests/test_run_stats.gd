extends SceneTree
## Kiểm tra thống kê cuối ván (RunStats, lịch sử), chạy: godot --headless --script res://scripts/tests/test_run_stats.gd

var _failures := 0
var _checks := 0


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	var store := SaveManager.new("user://rs_run.json", "user://rs_res.json")
	store.clear_run()
	if FileAccess.file_exists(store.history_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(store.history_path()))
	var f := GameFlow.new(rules, db, cat, store)
	f.new_game("21")
	f.sign_contract(f.contract_offers()[0])
	var tier3: Array = db.by_tier(3)
	for i in 3:
		f.run.add_unit(BattleUnit.new(tier3[i], BattleUnit.Side.PLAYER))
	f.enter_room()
	_expect(f.begin_battle(), "bắt đầu trận")
	f.room_flow.run_battle_to_end()
	f.on_battle_over()
	f.settle_battle()
	var s := f.run.stats
	_expect(int(s.get("won", 0)) + int(s.get("lost", 0)) == 1, "đếm đúng một trận")
	var total := 0.0
	for id in s.get("damage", {}):
		total += float(s["damage"][id])
	_expect(total > 0.0, "có ghi sát thương gây ra (%.0f)" % total)
	_expect(RunStats.top_damage(s, 3).size() >= 1, "có danh sách sát thương")
	# lưu rồi đọc lại giữ nguyên thống kê
	var back := SaveData.from_dict(JSON.parse_string(JSON.stringify(SaveData.to_dict(f.run))), rules, db)
	_expect(back != null and int(back.stats.get("won", 0)) == int(s.get("won", 0)) and back.stats.has("damage"), "thống kê qua lưu/đọc")
	# cốt truyện: đủ 5 ải, trạng thái đã xem qua lưu/đọc
	for st in range(1, 6):
		_expect(StoryText.has_story(st) and StoryText.paragraphs(st).size() == 3 and StoryText.title(st) != "", "ải %d có cốt truyện" % st)
	_expect(not StoryText.has_story(6), "ải 6 không có")
	f.mark_story_seen()
	var back2 := SaveData.from_dict(JSON.parse_string(JSON.stringify(SaveData.to_dict(f.run))), rules, db)
	_expect(back2.story_stage == f.run.stage and not f.story_pending(), "đã xem cốt truyện qua lưu/đọc")
	# kết thúc ván ghi lịch sử
	f.run.hp = 0
	f.finish_room(false)
	var rec := f.ending_record()
	_expect(rec.has("top_damage") and int(rec.get("won", -1)) + int(rec.get("lost", -1)) == 1, "hồ sơ kết thúc có thống kê")
	_expect(store.load_history().size() == 1, "lịch sử có 1 ván")
	for i in 25:
		store._append_history({"ending": 1, "seed": i})
	_expect(store.load_history().size() == RunStats.KEEP_HISTORY and int(store.load_history()[0]["seed"]) == 24, "lịch sử giữ 20 ván mới nhất")
	_expect(Screens.summary_lines(rec, db).size() >= 1, "có dòng tổng kết")
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
