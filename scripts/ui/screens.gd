class_name Screens
extends RefCounted
## Dựng từng màn hình (mục 20 GDD) vào một container trống. Logic nằm ở GameFlow; ở đây chỉ có bố cục và nút.
## Màn phòng (cửa hàng, trận đánh, sự kiện...) hiện là màn tạm, sẽ thay ở các việc tiếp theo.


static func menu(root: Control, flow: GameFlow, settings: SettingsStore, on_settings: Callable) -> void:
	var box := UiKit.vbox(18)
	box.custom_minimum_size = Vector2(760, 0)
	box.add_child(UiKit.label("FACELESS INK COMPANY", 84, UiKit.COLOR_ACCENT, false))
	box.add_child(UiKit.label("Cựu nhân viên quay lại đòi lương.", UiKit.FONT_SMALL))
	var msg := UiKit.label("", UiKit.FONT_SMALL, UiKit.COLOR_BAD)
	var seed_edit := LineEdit.new()
	seed_edit.placeholder_text = "Seed (để trống = ngẫu nhiên)"
	seed_edit.custom_minimum_size = Vector2(0, 64)
	seed_edit.add_theme_font_size_override("font_size", UiKit.FONT)
	seed_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	var confirm := UiKit.hbox()
	confirm.visible = false
	var confirm_label := UiKit.label("Bỏ ván dở để chơi ván mới?", UiKit.FONT_SMALL, UiKit.COLOR_ACCENT)

	if flow.has_save():
		var cont := UiKit.button("Tiếp tục")
		cont.name = "Continue"
		cont.pressed.connect(func():
			if not flow.continue_game():
				msg.text = "Không đọc được ván đã lưu. Hãy bắt đầu ván mới (ván cũ sẽ bị bỏ)."
		)
		box.add_child(cont)
	var start_new := func():
		if not flow.new_game(seed_edit.text):
			msg.text = "Seed phải là số nguyên không âm."
	var new_btn := UiKit.primary(UiKit.button("Ván mới"))
	new_btn.name = "NewGame"
	new_btn.pressed.connect(func():
		if flow.has_save():
			confirm.visible = true
		else:
			start_new.call()
	)
	box.add_child(new_btn)
	box.add_child(seed_edit)
	var yes := UiKit.button("Bỏ ván cũ", Vector2(200, 64))
	yes.name = "ConfirmYes"
	yes.pressed.connect(func():
		if flow.new_game(seed_edit.text):
			return
		confirm.visible = false
		msg.text = "Seed phải là số nguyên không âm."
	)
	var no := UiKit.button("Giữ lại", Vector2(200, 64))
	no.name = "ConfirmNo"
	no.pressed.connect(func(): confirm.visible = false)
	confirm.add_child(confirm_label)
	confirm.add_child(yes)
	confirm.add_child(no)
	box.add_child(confirm)
	box.add_child(msg)
	var st := UiKit.button("Cài đặt")
	st.name = "Settings"
	st.pressed.connect(on_settings)
	box.add_child(st)
	var quit := UiKit.button("Thoát")
	quit.name = "Quit"
	quit.pressed.connect(func(): root.get_tree().quit())
	box.add_child(quit)
	root.add_child(UiKit.center(box))


static func settings(root: Control, settings_store: SettingsStore, on_back: Callable) -> void:
	var box := UiKit.vbox(18)
	box.custom_minimum_size = Vector2(560, 0)
	box.add_child(UiKit.label("Cài đặt", UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	box.add_child(UiKit.label("Âm lượng tổng", UiKit.FONT))
	var slider := HSlider.new()
	slider.name = "Volume"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = settings_store.volume
	slider.custom_minimum_size = Vector2(0, 56)
	slider.value_changed.connect(func(v: float):
		settings_store.volume = v
		settings_store.apply()
		settings_store.save()
	)
	box.add_child(slider)
	var back := UiKit.button("Quay lại")
	back.name = "Back"
	back.pressed.connect(on_back)
	box.add_child(back)
	root.add_child(UiKit.center(box))


static func contract(root: Control, flow: GameFlow) -> void:
	var run := flow.run
	var box := UiKit.vbox(14)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(UiKit.label("Ải %d: chọn một hợp đồng quỷ" % run.stage, UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	box.add_child(UiKit.label(ContractsScreen.slot_summary(run), UiKit.FONT_SMALL))
	var msg := UiKit.label("", UiKit.FONT_SMALL, UiKit.COLOR_BAD)
	var kept_note := UiKit.label("", UiKit.FONT_SMALL)
	if flow.expansion_to_keep() > 0:
		var n := flow.expansion_to_keep()
		var price := flow.keep_price()
		var keep_btn := UiKit.button("Giữ %d ô mở rộng (%d mực mỗi ô)" % [n, price], Vector2(560, 64))
		keep_btn.name = "KeepExpansion"
		keep_btn.pressed.connect(func():
			var kept := flow.keep_expansion(n)
			kept_note.text = "Đã giữ %d ô mở rộng." % kept
			keep_btn.disabled = true
			skip_btn_disable(box)
		)
		var skip := UiKit.button("Bỏ ô mở rộng", Vector2(360, 64))
		skip.name = "DropExpansion"
		skip.pressed.connect(func():
			flow.keep_expansion(0)
			kept_note.text = "Đã bỏ ô mở rộng."
			keep_btn.disabled = true
			skip.disabled = true
		)
		var row := UiKit.hbox()
		row.add_child(keep_btn)
		row.add_child(skip)
		box.add_child(row)
	box.add_child(kept_note)
	var cards := UiKit.hbox(18)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var info := _contract_info()
	for id: String in flow.contract_offers():
		var d: Dictionary = info.get(id, {})
		var p := UiKit.panel()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := UiKit.vbox(12)
		v.add_child(UiKit.label(str(d.get("ten", id)), UiKit.FONT + 6, UiKit.COLOR_ACCENT))
		v.add_child(UiKit.label("Thưởng: " + str(d.get("thuong", "")), UiKit.FONT_SMALL))
		v.add_child(UiKit.label("Bất lợi: " + str(d.get("bat_loi", "")), UiKit.FONT_SMALL, UiKit.COLOR_BAD))
		var b := UiKit.button("Ký hợp đồng", Vector2(0, 72))
		b.name = "Sign_" + id
		b.pressed.connect(func():
			var r := flow.sign_contract(id)
			if r == ContractManager.Result.NOT_ENOUGH_INK:
				msg.text = "Không đủ mực để ký hợp đồng này."
			elif r == ContractManager.Result.SLOT_LIMIT:
				msg.text = "Đã hết chỗ cho ô thêm."
			elif r != ContractManager.Result.OK:
				msg.text = "Không ký được hợp đồng này."
		)
		v.add_child(b)
		p.add_child(v)
		cards.add_child(p)
	box.add_child(cards)
	box.add_child(msg)
	root.add_child(box)


static func skip_btn_disable(box: Node) -> void:
	var s := box.find_child("DropExpansion", true, false)
	if s is Button:
		s.disabled = true


static func _contract_info() -> Dictionary:
	var out: Dictionary = {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/contracts.json"))
	if typeof(parsed) == TYPE_DICTIONARY:
		for e in parsed.get("contracts", []):
			out[e["id"]] = e
	return out


static func path(root: Control, flow: GameFlow) -> void:
	var run := flow.run
	var box := UiKit.vbox(18)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(UiKit.label("Ải %d: %s" % [run.stage, flow.stage_name()], UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	if run.contract_id != "":
		box.add_child(UiKit.label("Hợp đồng: %s. %s" % [ContractManager.display_name(run.contract_id), ContractsScreen.slot_summary(run)], UiKit.FONT_SMALL))
	var strip := UiKit.hbox(12)
	strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for r: Dictionary in flow.path_rooms():
		var color := UiKit.COLOR_PANEL
		if r["state"] == "current":
			color = Color(0.30, 0.26, 0.10)
		elif r["state"] == "done":
			color = Color(0.12, 0.2, 0.14)
		var p := UiKit.panel(color)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := UiKit.vbox(8)
		v.add_child(UiKit.label("PHÒNG %d" % r["room"], UiKit.FONT_SMALL, UiKit.COLOR_ACCENT))
		v.add_child(UiKit.label(str(r["label"]), UiKit.FONT))
		if r["state"] == "done":
			v.add_child(UiKit.label("Xong", UiKit.FONT_SMALL))
		p.add_child(v)
		strip.add_child(p)
	box.add_child(strip)
	var spec: RoomSpec = flow.plan.get_room(run.room_index())
	if spec.type == RoomSpec.Type.BOSS:
		box.add_child(UiKit.label("Boss: %s. %s" % [spec.boss_name, spec.boss_rule], UiKit.FONT_SMALL, UiKit.COLOR_BAD))
	var go := UiKit.primary(UiKit.button("Vào phòng %d" % run.room, Vector2(420, 84)))
	go.name = "EnterRoom"
	go.pressed.connect(flow.enter_room)
	box.add_child(go)
	root.add_child(box)


## Màn phòng tạm: cho chơi thử luồng ván từ đầu đến cuối. Sẽ được thay bằng các màn thật.
static func room_stub(root: Control, flow: GameFlow) -> void:
	var spec := flow.current_spec
	var box := UiKit.vbox(18)
	box.custom_minimum_size = Vector2(700, 0)
	box.add_child(UiKit.label("%s (màn tạm)" % spec.label(), UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	box.add_child(UiKit.label("Màn thật của phòng này chưa làm. Dùng nút bên dưới để đi tiếp.", UiKit.FONT_SMALL))
	if spec.has_battle():
		var win := UiKit.button("Thắng (tạm)")
		win.name = "StubWin"
		win.pressed.connect(func(): flow.finish_room(true))
		box.add_child(win)
		var lose := UiKit.button("Thua và mất 30 máu (tạm)")
		lose.name = "StubLose"
		lose.pressed.connect(func():
			flow.run.lose_hp(30)
			flow.finish_room(false)
		)
		box.add_child(lose)
	else:
		var leave := UiKit.button("Rời phòng")
		leave.name = "StubLeave"
		leave.pressed.connect(func(): flow.finish_room(true))
		box.add_child(leave)
	root.add_child(UiKit.center(box))


static func ending(root: Control, flow: GameFlow, on_menu: Callable) -> void:
	var rec := flow.ending_record()
	var e := int(rec.get("ending", flow.ending.ending if flow.ending != null else 0))
	var box := UiKit.vbox(16)
	box.custom_minimum_size = Vector2(800, 0)
	box.add_child(UiKit.label(Endings.title(e), UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	box.add_child(UiKit.label(Endings.summary(e), UiKit.FONT))
	box.add_child(UiKit.label(str(rec.get("reason", "")), UiKit.FONT, UiKit.COLOR_BAD))
	var best := str(rec.get("best_unit", ""))
	var best_name := flow.db.get_unit(best).ten if best != "" and flow.db.has_unit(best) else "không có"
	box.add_child(UiKit.label("Số phòng đã qua: %d. Mực cuối: %d. Máu cuối: %d. Quân mạnh nhất: %s." % [int(rec.get("rooms", 0)), int(rec.get("ink", 0)), int(rec.get("hp", 0)), best_name], UiKit.FONT_SMALL))
	var seed_value := int(rec.get("seed", flow.last_seed))
	box.add_child(UiKit.label("Seed: %d" % seed_value, UiKit.FONT_SMALL))
	var again := UiKit.button("Chơi lại seed này")
	again.name = "ReplaySeed"
	again.pressed.connect(func(): flow.new_game(str(seed_value)))
	box.add_child(again)
	var fresh := UiKit.button("Ván mới")
	fresh.name = "NewRun"
	fresh.pressed.connect(func(): flow.new_game(""))
	box.add_child(fresh)
	var menu_btn := UiKit.button("Về menu")
	menu_btn.name = "ToMenu"
	menu_btn.pressed.connect(on_menu)
	box.add_child(menu_btn)
	root.add_child(UiKit.center(box))
