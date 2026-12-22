class_name ContractsScreen
extends RefCounted
## Màn xem hợp đồng (mở từ nút "Hợp đồng" ở thanh trên): hợp đồng đang hiệu lực, số ô ra trận và các hợp đồng đã ký.


static func _info(id: String) -> Dictionary:
	return Screens._contract_info().get(id, {})


static func _card(id: String, current: bool, extra: String = "") -> Control:
	var d := _info(id)
	var p := UiKit.panel(UiKit.COLOR_PANEL if current else Color(0.12, 0.12, 0.16), 12)
	var v := UiKit.vbox(4)
	v.add_child(UiKit.label(str(d.get("ten", id)) + ("  (đang hiệu lực)" if current else ""), 22, UiKit.COLOR_ACCENT if current else Color.WHITE))
	v.add_child(UiKit.label("Thưởng: " + str(d.get("thuong", "")), 18))
	v.add_child(UiKit.label("Bất lợi: " + str(d.get("bat_loi", "")), 18, UiKit.COLOR_BAD))
	if extra != "":
		v.add_child(UiKit.label(extra, 18, UiKit.COLOR_ACCENT))
	p.add_child(v)
	return p


## Ghi chú trạng thái riêng của từng hợp đồng đang hiệu lực.
static func status_note(run: RunState, id: String) -> String:
	match id:
		"mo_rong":
			return "Đang có %d ô mở rộng." % run.expansion_slots
		"nhan_su":
			return "Đang có %d ô thêm tạm thời (mất khi hết ải)." % run.temp_slots
		"vay_nong":
			return "Cuối ải phải trả %d mực, thiếu thì mất %d máu." % [int(ContractManager.cfg(run, id)["repay"]), int(ContractManager.cfg(run, id)["hp_penalty"])]
		"bao_mat":
			return "Ống tiêm bị khóa đến hết ải."
	return ""


static func slot_summary(run: RunState) -> String:
	var base := run.rules.field_slots(run.stage, 0)
	var s := "Ô ra trận: %d (cơ bản %d" % [run.field_slots(), base]
	if run.expansion_slots > 0:
		s += ", mở rộng %d" % run.expansion_slots
	if run.temp_slots > 0:
		s += ", tạm %d" % run.temp_slots
	s += ")."
	if run.expansion_slots > 0:
		s += " Sang ải sau muốn giữ ô mở rộng phải trả %d mực mỗi ô." % ContractManager.expansion_keep_price(run)
	return s


static func build(root: Control, flow: GameFlow, on_back: Callable) -> void:
	var run := flow.run
	var page := UiKit.vbox(8)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	var head := UiKit.hbox(16)
	head.add_child(UiKit.label("Hợp đồng", 34, UiKit.COLOR_ACCENT, false))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var back := UiKit.button("Đóng", Vector2(200, 56))
	back.name = "CloseContracts"
	back.pressed.connect(on_back)
	head.add_child(back)
	page.add_child(head)
	page.add_child(UiKit.label(slot_summary(run), 18))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 30
	page.add_child(sc)
	var list := UiKit.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	if run.contract_id != "":
		list.add_child(_card(run.contract_id, true, status_note(run, run.contract_id)))
	else:
		list.add_child(UiKit.label("Chưa có hợp đồng nào đang hiệu lực.", 18, Color(0.7, 0.7, 0.78)))
	var past: Array = []
	for id: String in run.signed_contracts:
		if id != run.contract_id or past.has(id):
			past.append(id)
	if not past.is_empty():
		list.add_child(UiKit.label("Đã ký ở các ải trước", 20, Color.WHITE))
		for id: String in past:
			list.add_child(_card(id, false))
