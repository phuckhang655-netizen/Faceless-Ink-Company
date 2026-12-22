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
	_test_market()
	_test_workshop()
	_test_contract_view()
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


func _tap(root: Node, name: String) -> bool:
	var c := root.find_child(name, true, false)
	if c is UnitCell and (c as UnitCell).on_tap.is_valid():
		(c as UnitCell).on_tap.call()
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


func _test_market() -> void:
	var s := _setup("m", RoomSpec.Type.SPECIAL_SHOP)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	f.run.ink = 2000
	f.enter_room()
	_expect(f.special is BlackMarket, "vào Chợ đen")
	var m: BlackMarket = f.special
	_expect(m.slots.size() == 5 and root.find_child("Buy_0", true, false) != null, "5 ô hàng")
	var ink0 := f.run.ink
	var price0 := m.price(0)
	_expect(_press(root, "Buy_0"), "bấm mua ô 0")
	_expect(f.run.ink == ink0 - price0 and f.run.roster.size() == 1, "mua quân: trừ mực, thêm quân")
	_expect(f.run.layout.has(f.run.roster[0]) or f.prep == null, "quân lên lưới")
	_expect(not _press(root, "Buy_0"), "ô đã mua thì nút khóa")
	_expect(_press(root, "Buy_4"), "mua ống tiêm")
	_expect(f.run.syringes == 1, "có ống tiêm")
	# lưu và vào lại: ô đã mua vẫn hết hàng
	f.checkpoint()
	var g := GameFlow.new(_rules, _db, _cat, f.store)
	_expect(g.continue_game(), "tiếp tục ván")
	g.plan.get_room(g.run.room_index()).type = RoomSpec.Type.SPECIAL_SHOP
	g.enter_room()
	_expect(bool((g.special as BlackMarket).slots[0]["sold"]) and bool((g.special as BlackMarket).slots[4]["sold"]), "vào lại: ô đã mua vẫn hết hàng")
	f.run.ink = 0
	f.enter_room()
	f.run.ink = 0
	_press(root, "Buy_1")
	_expect(f.special_message == "Không đủ mực.", "thiếu mực báo lỗi")
	_press(root, "LeaveRoom")
	_expect(f.run.room == 3, "rời chợ đen")
	f.store.clear_run()


func _test_workshop() -> void:
	var s := _setup("ws", RoomSpec.Type.REST)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	f.run.ink = 1000
	f.enter_room()
	_expect(root.find_child("OpenWorkshop", true, false) != null, "phòng nghỉ có nút Xưởng mặt nạ")
	var id: String = _cat.ids()[0]
	MaskWorkshop.take_blueprint(f.run, _cat, id)
	f.run.add_unit(BattleUnit.new(_db.get_unit("ke_toan_vien"), BattleUnit.Side.PLAYER))
	_expect(_press(root, "OpenWorkshop"), "mở xưởng")
	_expect(root.find_child("Craft_" + id, true, false) != null and root.find_child("CloseWorkshop", true, false) != null, "xưởng hiện bản vẽ và nút chế")
	var ink0 := f.run.ink
	_press(root, "Craft_" + id)
	_expect(f.run.mask_inventory.size() == 1 and f.run.ink == ink0 - MaskWorkshop.craft_cost(f.run), "chế được mặt nạ, trừ mực")
	_expect(_press(root, "AttachMask_0"), "bấm Gắn trên mặt nạ")
	_expect(root.find_child("AttachUnit_0", true, false) != null, "hiện lưới quân để chọn")
	_expect(_tap(root, "AttachUnit_0"), "chạm quân để gắn")
	_expect(f.run.roster[0].mask != null and f.run.mask_inventory.is_empty(), "mặt nạ lên quân")
	var ink1 := f.run.ink
	_expect(_press(root, "DetachMode") and root.find_child("DetachUnit_0", true, false) != null, "chế độ gỡ hiện lưới quân")
	_tap(root, "DetachUnit_0")
	_expect(f.run.roster[0].mask == null and f.run.mask_inventory.size() == 1 and f.run.ink == ink1 - int(_rules.masks["swap_cost"]), "gỡ về kho tốn mực")
	_press(root, "DiscardMask_0")
	_expect(f.run.mask_inventory.is_empty(), "bỏ mặt nạ")
	_press(root, "CloseWorkshop")
	_expect(root.find_child("LeaveRoom", true, false) != null and root.find_child("CloseWorkshop", true, false) == null, "đóng xưởng về phòng")
	f.leave_special()
	_expect(root.find_child("OpenWorkshop", true, false) != null, "màn đường đi cũng có nút xưởng")
	f.store.clear_run()


func _test_contract_view() -> void:
	var s := _setup("cv", RoomSpec.Type.REST)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	f.enter_room()
	_expect(root.find_child("OpenContracts", true, false) != null, "có nút Hợp đồng")
	_expect(_press(root, "OpenContracts"), "mở màn hợp đồng")
	_expect(root.find_child("CloseContracts", true, false) != null, "màn hợp đồng hiện")
	var found := false
	for l in root.find_children("*", "Label", true, false):
		if (l as Label).text.contains(ContractManager.display_name(f.run.contract_id)) and f.run.contract_id != "":
			found = true
	_expect(found, "hiện tên hợp đồng đang hiệu lực")
	_press(root, "CloseContracts")
	_expect(root.find_child("CloseContracts", true, false) == null, "đóng màn hợp đồng")
	# Mở rộng biên chế: ký xong có thêm ô; sang ải sau giữ thì tốn mực, bỏ thì mất ô
	var run := f.run
	var slots0 := run.field_slots()
	run.contract_id = ""
	run.ink = 1000
	_expect(ContractManager.sign(run, "mo_rong") == ContractManager.Result.OK, "ký Mở rộng biên chế")
	_expect(run.field_slots() == slots0 + 1 and run.ink < 1000, "ký xong có thêm 1 ô và tốn mực")
	_expect(ContractsScreen.slot_summary(run).contains("mở rộng 1"), "bảng tóm tắt ô có ghi ô mở rộng")
	run.stage += 1
	var ink1 := run.ink
	var kept := ContractManager.maintain_expansion(run, 1)
	_expect(kept == 1 and run.ink == ink1 - ContractManager.expansion_keep_price(run) and run.field_slots() == run.rules.field_slots(run.stage, 0) + 1, "giữ ô sang ải sau: tốn mực, còn ô")
	run.stage += 1
	var ink2 := run.ink
	_expect(ContractManager.maintain_expansion(run, 0) == 0 and run.ink == ink2 and run.field_slots() == run.rules.field_slots(run.stage, 0), "bỏ ô: không tốn mực, mất ô")
	f.store.clear_run()
