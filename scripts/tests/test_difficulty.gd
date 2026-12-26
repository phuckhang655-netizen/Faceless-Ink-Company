extends SceneTree
## Độ khó: Dễ giữ số liệu gốc, các cấp sau khó dần, lưu và nạp lại giữ nguyên độ khó, file cũ là Dễ.

var errs := 0
var checks := 0

func ok(c: bool, m: String) -> void:
	checks += 1
	if not c:
		errs += 1
		print("LỖI: ", m)

func _init() -> void:
	var rules := RunRules.load_from_file()
	var base_power := rules.enemy_power(1)
	var base_hp := RoomPenalty.hp_loss_amount(rules, 1, 2)
	ok(Difficulty.COUNT == 5 and Difficulty.NAMES.size() == 5 and Difficulty.DESCS.size() == 5, "đủ 5 cấp")
	var run0 := RunState.new(rules, 1)
	ok(run0.difficulty == 0 and run0.ink == rules.start_ink, "Dễ giữ mực khởi đầu gốc")
	var prev_p := base_power
	var prev_h := base_hp
	for lv in range(1, 5):
		rules.difficulty = lv
		ok(rules.enemy_power(1) > prev_p, "địch mạnh dần ở cấp %d" % lv)
		ok(RoomPenalty.hp_loss_amount(rules, 1, 2) >= prev_h, "mất máu không giảm ở cấp %d" % lv)
		ok(RunState.new(rules, 1).ink <= rules.start_ink, "mực khởi đầu không tăng")
		prev_p = rules.enemy_power(1)
		prev_h = RoomPenalty.hp_loss_amount(rules, 1, 2)
	# Lưu và nạp lại
	var db := UnitDatabase.load_from_file()
	rules.difficulty = 3
	var run := RunState.new(rules, 5)
	var d := SaveData.to_dict(run)
	rules.difficulty = 0
	var back := SaveData.from_dict(JSON.parse_string(JSON.stringify(d)), rules, db)
	ok(back != null and back.difficulty == 3 and rules.difficulty == 3, "nạp lại đúng độ khó 3")
	d.erase("difficulty")
	var old := SaveData.from_dict(JSON.parse_string(JSON.stringify(d)), rules, db)
	ok(old != null and old.difficulty == 0, "ván cũ không có trường là Dễ")
	# Cài đặt lưu độ khó
	var st := SettingsStore.new()
	st.difficulty = 4
	var path := "user://settings_diff_test.json"
	st.save(path)
	ok(SettingsStore.load_settings(path).difficulty == 4, "cài đặt nhớ độ khó")
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [checks, errs])
	quit(errs)
