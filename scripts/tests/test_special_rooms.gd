extends SceneTree
## Kiểm tra việc 4A (màn Máy nước, Phòng nghỉ, Sự kiện), chạy: godot --headless --script res://scripts/tests/test_special_rooms.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _cat: MaskCatalog
var _roots: Array = []


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_cat = MaskCatalog.load_from_file()
	_test_water()
	_test_rest()
	_test_event()
	_test_event_resume()
	for r in _roots:
		r.queue_free()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _press(root: Node, name: String) -> bool:
	var b := root.find_child(name, true, false)
	if b is Button and not b.disabled:
		b.pressed.emit()
		return true
	return false


## Dựng ván và đặt vị trí vào phòng loại `type` (nếu kế hoạch không có thì ép loại đó vào phòng 2 ải 1).
func _setup(tag: String, type: int) -> Array:
	var store := SaveManager.new("user://sp_%s.json" % tag, "user://sp_%s_r.json" % tag)
	store.clear_run()
	var f := GameFlow.new(_rules, _db, _cat, store)
	var root := GameRoot.new()
	_roots.append(root)
	root.setup(f)
	get_root().add_child(root)
	f.new_game("3")
	f.sign_contract(f.contract_offers()[0])
	f.run.stage = 1
	f.run.room = 2
	var spec := f.plan.get_room(f.run.room_index())
	spec.type = type
	return [f, root]


func _test_water() -> void:
	var s := _setup("w", RoomSpec.Type.WATER_MACHINE)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	f.run.ink = 1000
	f.run.hp = f.run.max_hp - 30
	f.enter_room()
	_expect(f.special is WaterMachine, "vào phòng Máy nước")
	var hp0 := f.run.hp
	var ink0 := f.run.ink
	_expect(root.find_child("Amount_5", true, false) != null, "có nút mua 5 máu")
	_expect(_press(root, "Amount_5"), "bấm mua 5 máu")
	_expect(f.run.hp == hp0 + 5 and f.run.ink < ink0, "mua cộng máu, trừ mực")
	_expect(f.special_message.contains("Đã mua"), "có thông báo mua")
	_expect(_press(root, "LeaveRoom"), "bấm rời phòng")
	_expect(f.screen == GameFlow.Screen.PATH and f.special == null, "rời phòng về đường đi")
	_expect(f.run.room == 3, "sang phòng kế")


func _test_rest() -> void:
	var s := _setup("r", RoomSpec.Type.REST)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	f.run.ink = 100
	f.enter_room()
	_expect(f.special is RestRoom, "vào Phòng nghỉ")
	var hp0 := f.run.hp
	_expect(_press(root, "Amount_5"), "bấm bán 5 máu")
	_expect(f.run.hp == hp0 - 5 and f.run.ink > 100, "bán trừ máu, cộng mực")
	_press(root, "LeaveRoom")
	_expect(f.run.room == 3, "rời phòng nghỉ sang phòng kế")


func _test_event() -> void:
	var s := _setup("e", RoomSpec.Type.EVENT)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	f.enter_room()
	_expect(f.special is EventRoom, "vào Sự kiện")
	var e: EventRoom = f.special
	_expect(root.find_child("Choice_leave", true, false) != null, "luôn có nút Bỏ đi")
	for ch: Dictionary in e.choices():
		var t := SpecialScreens.choice_info(f.run, e.event_id, str(ch["id"]))
		_expect(not str(t[0]).is_empty() and not str(t[1]).is_empty() and not str(t[1]).contains("{"), "lựa chọn %s có mô tả" % ch["id"])
	_expect(_press(root, "Choice_leave"), "bấm Bỏ đi")
	_expect(e.done and root.find_child("LeaveRoom", true, false) != null, "xong sự kiện hiện nút Tiếp tục")
	_press(root, "LeaveRoom")
	_expect(f.run.room == 3, "sự kiện xong sang phòng kế")


func _test_event_resume() -> void:
	var s := _setup("er", RoomSpec.Type.EVENT)
	var f: GameFlow = s[0]
	f.enter_room()
	var id: String = (f.special as EventRoom).event_id
	f.checkpoint()
	var store := f.store
	var g := GameFlow.new(_rules, _db, _cat, store)
	_expect(g.continue_game(), "tiếp tục ván")
	g.plan.get_room(g.run.room_index()).type = RoomSpec.Type.EVENT
	g.enter_room()
	_expect(g.special is EventRoom and (g.special as EventRoom).event_id == id, "vào lại: cùng sự kiện")
	store.clear_run()
