class_name Screens
extends RefCounted
## Dựng từng màn hình (mục 20 GDD) vào một container trống. Logic nằm ở GameFlow; ở đây chỉ có bố cục và nút.
## Màn phòng (cửa hàng, trận đánh, sự kiện...) hiện là màn tạm, sẽ thay ở các việc tiếp theo.


static func menu(root: Control, flow: GameFlow, settings: SettingsStore, on_settings: Callable, on_howto: Callable = Callable()) -> void:
	var box := UiKit.vbox(18)
	box.custom_minimum_size = Vector2(760, 0)
	box.add_child(UiKit.label("FACELESS INK COMPANY", 72, UiKit.COLOR_ACCENT, false))
	box.add_child(UiKit.label("Cựu nhân viên quay lại đòi lương.", UiKit.FONT_SMALL))
	var msg := UiKit.label("", UiKit.FONT_SMALL, UiKit.COLOR_BAD)
	var seed_edit := LineEdit.new()
	seed_edit.placeholder_text = "Seed (để trống = ngẫu nhiên)"
	seed_edit.custom_minimum_size = Vector2(0, 64)
	seed_edit.add_theme_font_size_override("font_size", UiKit.FONT)
	seed_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	var confirm := UiKit.hbox(12)
	confirm.alignment = BoxContainer.ALIGNMENT_BEGIN
	confirm.visible = false
	var confirm_label := UiKit.label("Bỏ ván dở để chơi ván mới?", UiKit.FONT_SMALL, UiKit.COLOR_ACCENT, false)

	if flow.has_save():
		var cont := UiKit.button("Tiếp tục")
		cont.name = "Continue"
		cont.pressed.connect(func():
			if not flow.continue_game():
				msg.text = "Không đọc được ván đã lưu. Hãy bắt đầu ván mới (ván cũ sẽ bị bỏ)."
		)
		box.add_child(cont)
	var start_new := func():
		if not flow.new_game(seed_edit.text, settings.difficulty):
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
	var diff_btn := UiKit.button("")
	diff_btn.name = "Difficulty"
	var diff_desc := UiKit.label("", UiKit.FONT_SMALL, Color(0.75, 0.72, 0.65))
	var refresh_diff := func():
		diff_btn.text = "Độ khó: %s" % Difficulty.level_name(settings.difficulty)
		diff_btn.add_theme_color_override("font_color", Color(0.04, 0.04, 0.04))
		diff_desc.text = Difficulty.DESCS[settings.difficulty]
		diff_desc.add_theme_color_override("font_color", Difficulty.COLORS[settings.difficulty])
	refresh_diff.call()
	diff_btn.pressed.connect(func():
		settings.difficulty = (settings.difficulty + 1) % Difficulty.COUNT
		settings.save()
		refresh_diff.call()
	)
	box.add_child(diff_btn)
	box.add_child(diff_desc)
	box.add_child(seed_edit)
	var yes := UiKit.button("Bỏ ván cũ", Vector2(200, 64))
	yes.name = "ConfirmYes"
	yes.pressed.connect(func():
		if flow.new_game(seed_edit.text, settings.difficulty):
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
	var row := UiKit.hbox(10)
	var st := UiKit.button("Cài đặt", Vector2(0, 64))
	st.name = "Settings"
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.pressed.connect(on_settings)
	row.add_child(st)
	if on_howto.is_valid():
		var how := UiKit.button("Cách chơi", Vector2(0, 64))
		how.name = "HowTo"
		how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		how.pressed.connect(on_howto)
		row.add_child(how)
	var quit := UiKit.button("Thoát", Vector2(0, 64))
	quit.name = "Quit"
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func(): root.get_tree().quit())
	row.add_child(quit)
	box.add_child(row)
	root.add_child(UiKit.center(box))


const HOWTO := [
	["Mục tiêu", "Bạn là cựu nhân viên quay lại đòi 2000 mực lương. Vượt 5 ải, mỗi ải 5 phòng, để lấy lại tiền công."],
	["Mực in", "Tiền của game. Dùng mua quân, làm mới cửa hàng, chế mặt nạ. Quân chết là mất vốn; thắng trận thu lại một phần vốn của quân địch chết."],
	["Sắp quân", "Chạm quân để xem, kéo thả để đổi chỗ. Bên phải là hàng trước, bên trái là hàng sau. Hàng chờ chứa quân dự bị."],
	["Ghép sao", "Ba quân ★1 giống nhau tự ghép thành ★2 (rồi ★3). Hàng chờ đầy vẫn mua được quân nếu mua xong sẽ ghép."],
	["Hiệp lực", "Quân cùng phòng ban đứng chung sẽ có thưởng. Xem mục Hiệp lực ở màn sắp quân."],
	["Phòng", "Phòng 1 trận thường, 2 tinh nhuệ, 3 máy nước/sự kiện/cửa hàng đặc biệt, 4 trận thường hoặc phòng nghỉ, 5 là boss."],
	["Máu và ống tiêm", "Thua trận thì mất máu. Hết máu là kết thúc ván. Ống tiêm hồi lại 45% vốn quân chết nhưng gây nhiễm độc."],
	["Mặt nạ", "Chế từ bản vẽ trong Xưởng, gắn vào quân để tăng sức mạnh. Mặt nạ bị mòn dần khi dùng."],
	["Hợp đồng quỷ", "Đầu mỗi ải chọn 1 trong 3 hợp đồng. Có thưởng nhưng cũng có bất lợi, hãy cân nhắc."],
]


static func howto(root: Control, on_back: Callable) -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	SwipeScroll.attach(scroll)
	root.add_child(scroll)
	var box := UiKit.vbox(12)
	box.custom_minimum_size = Vector2(1100, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.add_child(UiKit.label("Cách chơi", UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	for e: Array in HOWTO:
		var p := UiKit.panel(UiKit.COLOR_PANEL, 14)
		var v := UiKit.vbox(4)
		v.add_child(UiKit.label(String(e[0]), 26, UiKit.COLOR_ACCENT))
		v.add_child(UiKit.label(String(e[1]), 22))
		p.add_child(v)
		box.add_child(p)
	var back := UiKit.button("Quay lại", Vector2(420, 72))
	back.name = "Back"
	back.pressed.connect(on_back)
	box.add_child(back)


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
	slider.custom_minimum_size = Vector2(560, 56)
	slider.value_changed.connect(func(v: float):
		settings_store.volume = v
		settings_store.apply()
		settings_store.save()
	)
	box.add_child(slider)
	var scale_label := UiKit.label("Tỉ lệ giao diện: %d%%" % roundi(settings_store.ui_scale * 100.0), UiKit.FONT)
	box.add_child(scale_label)
	var scale_slider := HSlider.new()
	scale_slider.name = "UiScale"
	scale_slider.min_value = SettingsStore.UI_SCALE_MIN
	scale_slider.max_value = SettingsStore.UI_SCALE_MAX
	scale_slider.step = 0.05
	scale_slider.value = settings_store.ui_scale
	scale_slider.custom_minimum_size = Vector2(560, 56)
	# Chỉ áp dụng khi thả tay để màn cài đặt không giật khi đang kéo.
	scale_slider.value_changed.connect(func(v: float): scale_label.text = "Tỉ lệ giao diện: %d%%" % roundi(v * 100.0))
	scale_slider.drag_ended.connect(func(changed: bool):
		if changed:
			settings_store.ui_scale = scale_slider.value
			settings_store.apply()
			settings_store.save()
	)
	box.add_child(scale_slider)
	var reset := UiKit.button("Đặt lại 100%", Vector2(280, 64))
	reset.name = "ResetScale"
	reset.pressed.connect(func():
		scale_slider.value = 1.0
		settings_store.ui_scale = 1.0
		settings_store.apply()
		settings_store.save()
	)
	box.add_child(reset)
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
		var spec: RoomSpec = r["spec"]
		var color := Color(0.14, 0.13, 0.12)
		var tag := Color(0.42, 0.39, 0.33)
		if not r["hidden"]:
			match spec.type:
				RoomSpec.Type.ELITE:
					tag = Color(0.62, 0.28, 0.22)
				RoomSpec.Type.BOSS:
					tag = Color(0.75, 0.15, 0.15)
				RoomSpec.Type.BATTLE:
					tag = Color(0.55, 0.52, 0.46)
				_:
					tag = Color(0.32, 0.50, 0.40)
		if r["state"] == "current":
			color = Color(0.30, 0.25, 0.12)
		elif r["state"] == "done":
			color = Color(0.09, 0.12, 0.09)
		var p := UiKit.panel(color, 0)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := UiKit.vbox(0)
		var band := UiKit.panel(tag, 8)
		band.add_child(UiKit.label("PHÒNG %d" % r["room"], UiKit.FONT_SMALL, UiKit.COLOR_INK, false))
		var band_label: Label = band.get_child(0)
		var f := UiKit.display_font()
		if f != null:
			band_label.add_theme_font_override("font", f)
		v.add_child(band)
		var body := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			body.add_theme_constant_override("margin_" + side, 14)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var inner := UiKit.vbox(8)
		var title := UiKit.label(str(r["label"]), 34, Color.WHITE)
		if f != null:
			title.add_theme_font_override("font", f)
		inner.add_child(title)
		if r["state"] == "done":
			inner.add_child(UiKit.label("✔ Xong", UiKit.FONT_SMALL, UiKit.COLOR_ACCENT))
		elif r["state"] == "current":
			inner.add_child(UiKit.label("Bạn đang ở đây", UiKit.FONT_SMALL, UiKit.COLOR_ACCENT))
		body.add_child(inner)
		v.add_child(body)
		p.add_child(v)
		if r["state"] == "done":
			p.modulate = Color(1, 1, 1, 0.65)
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
	again.pressed.connect(func(): flow.new_game(str(seed_value), flow.last_difficulty))
	box.add_child(again)
	var fresh := UiKit.button("Ván mới")
	fresh.name = "NewRun"
	fresh.pressed.connect(func(): flow.new_game("", flow.last_difficulty))
	box.add_child(fresh)
	var menu_btn := UiKit.button("Về menu")
	menu_btn.name = "ToMenu"
	menu_btn.pressed.connect(on_menu)
	box.add_child(menu_btn)
	root.add_child(UiKit.center(box))
