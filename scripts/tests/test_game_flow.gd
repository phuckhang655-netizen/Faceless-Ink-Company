extends SceneTree
## Kiểm tra việc 5.1 (luồng màn hình và khung giao diện), chạy: godot --headless --script res://scripts/tests/test_game_flow.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _cat: MaskCatalog


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_cat = MaskCatalog.load_from_file()
	_test_flow_basic()
	_test_full_run_endings()
	_test_resume()
	_test_ui()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _flow(tag: String) -> GameFlow:
	var store := SaveManager.new("user://gf_%s.json" % tag, "user://gf_%s_r.json" % tag)
	store.clear_run()
	return GameFlow.new(_rules, _db, _cat, store)


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _test_flow_basic() -> void:
	var f := _flow("basic")
	_expect(f.screen == GameFlow.Screen.MENU and not f.has_save(), "bắt đầu ở menu, chưa có ván dở")
	_expect(not f.new_game("abc") and not f.new_game("-5"), "seed sai bị từ chối")
	_expect(f.screen == GameFlow.Screen.MENU, "seed sai không rời menu")
	_expect(f.new_game("42") and f.run.run_seed == 42, "seed nhập tay được dùng")
	_expect(f.screen == GameFlow.Screen.CONTRACT and f.has_save(), "ván mới vào chọn hợp đồng và đã lưu")
	var offers := f.contract_offers()
	_expect(offers.size() == 3, "3 hợp đồng")
	_expect(f.sign_contract(offers[0]) == ContractManager.Result.OK and f.screen == GameFlow.Screen.PATH, "ký xong sang đường đi")
	var prog := f.path_progress()
	_expect(int(prog["layer"]) == 1 and int(prog["total"]) >= 5 and int(prog["total"]) <= 10, "ải có 5 đến 10 lớp, đang ở lớp 1")
	_expect(f.path_options().size() == 1 and not f.run.choice_pending, "lớp 1 chỉ có một phòng, không cần chọn")
	f.enter_room()
	_expect(f.screen == GameFlow.Screen.ROOM and f.current_spec.index == 0, "vào phòng 1")
	f.finish_room(true)
	_expect(f.screen == GameFlow.Screen.PATH and f.run.room == 2, "xong phòng sang lớp 2, không đòi hợp đồng")
	_expect(f.run.choice_pending and f.path_options().size() >= 2, "lớp 2 có nhiều lối rẽ và đang chờ chọn")
	f.enter_room()
	_expect(f.screen == GameFlow.Screen.PATH, "chưa chọn lối rẽ thì không vào được phòng")
	_expect(not f.choose_room(5), "lối rẽ không có thì từ chối")
	_expect(f.choose_room(1) and not f.run.choice_pending and f.run.choice == 1, "chọn lối rẽ 2")
	f.checkpoint()
	var g2 := GameFlow.new(_rules, _db, _cat, f.store)
	_expect(g2.continue_game() and g2.run.choice == 1 and g2.run.room == 2, "ván dở nhớ lối đã chọn")
	f.enter_room()
	_expect(f.screen == GameFlow.Screen.ROOM and f.current_spec.choice == 1 and f.current_spec.room == 2, "vào đúng phòng đã chọn")
	f.finish_room(true)
	_expect(f.new_game("") and f.run.run_seed >= 0 and f.screen == GameFlow.Screen.CONTRACT, "seed trống thì ngẫu nhiên")
	f.abandon()
	_expect(not f.has_save(), "bỏ ván dở xóa file")


## Chơi đến kết thúc bằng các nút tạm: thắng hết -> Chết đói (ví dưới nợ), hết máu sớm -> Cướp ngân hàng.
func _test_full_run_endings() -> void:
	var f := _flow("full")
	f.new_game("7")
	var steps := 0
	while f.screen != GameFlow.Screen.ENDING and steps < 200:
		steps += 1
		match f.screen:
			GameFlow.Screen.CONTRACT:
				var signed := false
				for id: String in f.contract_offers():
					if f.sign_contract(id) == ContractManager.Result.OK:
						signed = true
						break
				_expect(signed, "luôn ký được ít nhất một hợp đồng (ải %d)" % f.run.stage)
				if not signed:
					return
			GameFlow.Screen.PATH:
				if f.run.choice_pending:
					f.choose_room(0)
				f.enter_room()
			GameFlow.Screen.ROOM:
				f.finish_room(true)
	_expect(f.screen == GameFlow.Screen.ENDING and f.ending != null, "đi hết các ải tới màn kết thúc")
	_expect(f.ending.ending == Endings.Ending.GOOD or f.ending.ending == Endings.Ending.STARVED, "thắng boss cuối ra Good hoặc Chết đói")
	_expect(not f.has_save() and f.ending_record().get("ending", -1) == f.ending.ending, "kết thúc xóa ô lưu và ghi hồ sơ")
	var g := _flow("die")
	g.new_game("9")
	g.sign_contract(g.contract_offers()[0])
	g.enter_room()
	g.run.hp = 0
	g.finish_room(false)
	_expect(g.screen == GameFlow.Screen.ENDING and g.ending.ending == Endings.Ending.ROBBERY, "hết máu sớm -> Cướp ngân hàng")


func _test_resume() -> void:
	var f := _flow("resume")
	f.new_game("11")
	f.sign_contract(f.contract_offers()[1])
	f.enter_room()
	f.finish_room(true)
	f.run.ink += 123
	f.checkpoint()
	var g := GameFlow.new(_rules, _db, _cat, f.store)
	_expect(g.has_save(), "có ván dở để tiếp tục")
	_expect(g.continue_game() and g.screen == GameFlow.Screen.PATH, "tiếp tục vào đường đi")
	_expect(g.run.room == 2 and g.run.ink == f.run.ink and g.run.contract_id == f.run.contract_id, "tiếp tục đúng trạng thái")
	# ván dở đầu ải (chưa ký hợp đồng) phải quay lại màn chọn hợp đồng
	var h := _flow("resume2")
	h.new_game("12")
	var g2 := GameFlow.new(_rules, _db, _cat, h.store)
	_expect(g2.continue_game() and g2.screen == GameFlow.Screen.CONTRACT, "chưa ký thì quay lại chọn hợp đồng")
	# file hỏng
	var fh := FileAccess.open(h.store.run_path, FileAccess.WRITE)
	fh.store_string("hỏng")
	fh.close()
	var g3 := GameFlow.new(_rules, _db, _cat, h.store)
	_expect(g3.has_save() and not g3.continue_game(), "file hỏng: có file nhưng không tiếp tục được")
	g3.abandon()


func _press(root: Node, name: String) -> bool:
	var b := root.find_child(name, true, false)
	if b is Button and not b.disabled:
		b.pressed.emit()
		return true
	return false


func _test_ui() -> void:
	var f := _flow("ui")
	var root := GameRoot.new()
	root.setup(f)
	get_root().add_child(root)
	_expect(root.find_child("NewGame", true, false) != null and root.find_child("Continue", true, false) == null, "menu: có Ván mới, chưa có Tiếp tục")
	_expect(root.find_child("Settings", true, false) != null and root.find_child("Quit", true, false) != null, "menu: có Cài đặt và Thoát")
	# Cố định hạt giống (nếu để trống, ván ngẫu nhiên có thể cho cửa hàng không mua nổi ô đầu và làm test chập chờn).
	for le in root.find_children("*", "LineEdit", true, false):
		(le as LineEdit).text = "7"
	_press(root, "NewGame")
	_expect(f.screen == GameFlow.Screen.CONTRACT, "bấm Ván mới sang chọn hợp đồng")
	_expect(f.story_pending() and root.find_child("StoryContinue", true, false) != null, "đầu ải hiện cốt truyện trước")
	_press(root, "StoryContinue")
	_expect(not f.story_pending() and f.run.story_stage == 1, "xem xong cốt truyện thì ghi nhận")
	var signs := 0
	for id: String in f.contract_offers():
		if root.find_child("Sign_" + id, true, false) != null:
			signs += 1
	_expect(signs == 3, "3 thẻ hợp đồng có nút ký")
	var first: String = f.contract_offers()[0]
	_press(root, "Sign_" + first)
	_expect(f.screen == GameFlow.Screen.PATH and root.find_child("EnterRoom", true, false) != null, "ký xong thấy nút vào phòng")
	_press(root, "EnterRoom")
	_expect(root.find_child("StartBattle", true, false) != null and root.find_child("Buy_0", true, false) != null, "phòng chiến đấu hiện màn chuẩn bị có cửa hàng")
	_press(root, "Buy_0")
	var bar_ok := false
	for l in root.find_children("*", "Label", true, false):
		if (l as Label).text == "Mực: %d" % f.run.ink:
			bar_ok = true
	_expect(bar_ok, "mua quân xong thanh trên hiện đúng số mực")
	_press(root, "StartBattle")
	_expect(root.find_children("*", "BattleView", true, false).size() == 1, "bấm Bắt đầu trận sang màn trận")
	root.find_children("*", "BattleView", true, false)[0].skip_to_end()
	_press(root, "Settle")
	_press(root, "ContinueAfterBattle")
	_expect(f.run.room == 2 or f.screen == GameFlow.Screen.ENDING, "UI: xong trận phòng 1 sang phòng 2")
	if f.screen == GameFlow.Screen.PATH and f.run.choice_pending:
		var enter := root.find_child("EnterRoom", true, false) as Button
		_expect(enter != null and enter.disabled, "chưa chọn lối rẽ thì nút Vào phòng bị khóa")
		_press(root, "Pick_1")
		_expect(f.run.choice == 1 and not f.run.choice_pending, "UI: bấm Chọn lối này ghi nhận lối rẽ")
		_expect(root.find_child("Pick_1", true, false) == null, "UI: màn vẽ lại, nút chọn biến mất")
		_expect(root.find_child("PathMap", true, false) != null, "UI: màn đường đi là sơ đồ phân nhánh")
		_expect(f.run.picks.size() == f.run.room - 1, "đã ghi lối đã đi của các lớp trước")
		var back := SaveData.from_dict(JSON.parse_string(JSON.stringify(SaveData.to_dict(f.run))), _rules, _db)
		_expect(back.picks == f.run.picks, "lối đã đi qua lưu/đọc")
		enter = root.find_child("EnterRoom", true, false) as Button
		_expect(enter != null and not enter.disabled, "UI: chọn xong thì mở nút Vào phòng")
	# thanh trên hiện khi đang chơi
	_expect(root._bar.visible, "thanh trên hiện khi đang chơi")
	# menu khi có ván dở: hỏi xác nhận trước khi bỏ
	var f2 := GameFlow.new(_rules, _db, _cat, f.store)
	f.checkpoint()
	var root2 := GameRoot.new()
	root2.setup(f2)
	get_root().add_child(root2)
	_expect(root2.find_child("Continue", true, false) != null, "menu: có Tiếp tục khi có ván dở")
	_press(root2, "NewGame")
	_expect(f2.screen == GameFlow.Screen.MENU and root2.find_child("ConfirmYes", true, false).get_parent().visible, "ván mới khi có ván dở: hỏi xác nhận")
	_press(root2, "ConfirmNo")
	_expect(f2.screen == GameFlow.Screen.MENU, "chọn giữ lại thì ở menu")
	_press(root2, "ConfirmYes")
	_expect(f2.screen == GameFlow.Screen.CONTRACT, "xác nhận bỏ ván cũ thì vào ván mới")
	# cài đặt
	var root3 := GameRoot.new()
	root3.setup(_flow("ui3"))
	get_root().add_child(root3)
	_press(root3, "Settings")
	_expect(root3.find_child("Volume", true, false) != null, "màn cài đặt có thanh âm lượng")
	_press(root3, "Back")
	_expect(root3.find_child("NewGame", true, false) != null, "quay lại menu")
	# màn kết thúc
	var f4 := _flow("ui4")
	var root4 := GameRoot.new()
	root4.setup(f4)
	get_root().add_child(root4)
	f4.new_game("5")
	f4.sign_contract(f4.contract_offers()[0])
	f4.enter_room()
	f4.run.hp = 0
	f4.finish_room(false)
	_expect(root4.find_child("ReplaySeed", true, false) != null and root4.find_child("ToMenu", true, false) != null, "màn kết thúc có nút chơi lại và về menu")
	_press(root4, "ReplaySeed")
	_expect(f4.screen == GameFlow.Screen.CONTRACT and f4.run.run_seed == 5, "chơi lại đúng seed")
	for r in [root, root2, root3, root4]:
		r.queue_free()
