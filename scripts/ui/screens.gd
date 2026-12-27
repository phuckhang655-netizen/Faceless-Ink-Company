class_name Screens
extends RefCounted
## Dựng từng màn hình (mục 20 GDD) vào một container trống. Logic nằm ở GameFlow; ở đây chỉ có bố cục và nút.
## Màn phòng (cửa hàng, trận đánh, sự kiện...) hiện là màn tạm, sẽ thay ở các việc tiếp theo.


static func menu(root: Control, flow: GameFlow, settings: SettingsStore, on_settings: Callable, on_howto: Callable = Callable(), on_history: Callable = Callable()) -> void:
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
	var pending_daily := [false]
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
	new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var play_row := UiKit.hbox(10)
	play_row.add_child(new_btn)
	var daily_btn := UiKit.button("Màn hằng ngày" if flow.profile.daily_available(PlayerProfile.today()) else "Hằng ngày: đã chơi")
	daily_btn.name = "Daily"
	daily_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_btn.disabled = not flow.profile.daily_available(PlayerProfile.today())
	daily_btn.pressed.connect(func():
		if flow.has_save():
			pending_daily[0] = true
			confirm.visible = true
		elif not flow.start_daily():
			msg.text = "Hôm nay bạn đã chơi màn hằng ngày rồi."
	)
	play_row.add_child(daily_btn)
	box.add_child(play_row)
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
		if pending_daily[0]:
			pending_daily[0] = false
			if flow.start_daily():
				return
			confirm.visible = false
			msg.text = "Hôm nay bạn đã chơi màn hằng ngày rồi."
			return
		if flow.new_game(seed_edit.text, settings.difficulty):
			return
		confirm.visible = false
		msg.text = "Seed phải là số nguyên không âm."
	)
	var no := UiKit.button("Giữ lại", Vector2(200, 64))
	no.name = "ConfirmNo"
	no.pressed.connect(func():
		pending_daily[0] = false
		confirm.visible = false
	)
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
	if on_history.is_valid():
		var his := UiKit.button("Hồ sơ", Vector2(0, 64))
		his.name = "History"
		his.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		his.pressed.connect(on_history)
		row.add_child(his)
	var quit := UiKit.button("Thoát", Vector2(0, 64))
	quit.name = "Quit"
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func(): root.get_tree().quit())
	row.add_child(quit)
	box.add_child(row)
	root.add_child(UiKit.center(box))


const ROOM_HINT := {
	RoomSpec.Type.BATTLE: "Đánh một trận. Thắng thì thu lại một phần vốn quân địch.",
	RoomSpec.Type.ELITE: "Địch đông hơn và có quân mang tiền tố (hung hãn, thép, nhanh nhẹn, gai góc, lanh lẹ). Lương cao gấp rưỡi, dễ rơi bản vẽ và ống tiêm.",
	RoomSpec.Type.BOSS: "Trận cuối của ải, có luật riêng.",
	RoomSpec.Type.WATER_MACHINE: "Mua máu tối đa bằng mực.",
	RoomSpec.Type.EVENT: "Một sự kiện bất ngờ, có lợi hoặc có hại.",
	RoomSpec.Type.SPECIAL_SHOP: "Chợ đen: quân giảm giá, bản vẽ, ống tiêm.",
	RoomSpec.Type.REST: "Nghỉ ngơi: hồi máu hoặc bán quân lấy mực.",
}

const HOWTO := [
	["Mục tiêu", "Bạn là cựu nhân viên quay lại đòi 2000 mực lương. Vượt 5 ải, mỗi ải 5 đến 10 phòng, để lấy lại tiền công."],
	["Mực in", "Tiền của game. Dùng mua quân, làm mới cửa hàng, chế mặt nạ. Quân chết là mất vốn; thắng trận thu lại một phần vốn của quân địch chết."],
	["Sắp quân", "Chạm quân để xem, kéo thả để đổi chỗ. Bên phải là hàng trước, bên trái là hàng sau. Hàng chờ chứa quân dự bị."],
	["Ghép sao", "Ba quân ★1 giống nhau tự ghép thành ★2 (rồi ★3). Hàng chờ đầy vẫn mua được quân nếu mua xong sẽ ghép."],
	["Hiệp lực", "Quân cùng phòng ban đứng chung sẽ có thưởng. Xem mục Hiệp lực ở màn sắp quân."],
	["Bản tính", "Mỗi quân vào đội mang một trong bảy tội: Kiêu ngạo, Tham lam, Dục vọng, Đố kỵ, Phàm ăn, Thịnh nộ, Lười biếng. Mỗi tính vừa có lợi vừa có hại, bấm vào quân để xem. Gộp sao thì quân mới quay lại một tính ngẫu nhiên."],
	["Di vật", "Thắng phòng tinh nhuệ (đôi khi) và boss ải 2, 4 có thể cho di vật: vật phẩm có tác dụng đến hết ván, như tăng lương, tăng thu hồi mực hoặc tăng chỉ số cả đội."],
	["Phòng", "Mỗi ải là một chuỗi 5 đến 10 lớp. Từ lớp 2 bạn chọn 1 trong 2-3 lối rẽ: trận thường, tinh nhuệ, sự kiện, máy nước, cửa hàng đặc biệt hoặc phòng nghỉ. Lớp đầu là trận thường, lớp cuối là boss, ngay trước boss luôn có phòng nghỉ."],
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
	if not run.relics.is_empty():
		var names: Array = []
		for id in run.relics:
			names.append(Relic.name_of(str(id)))
		box.add_child(UiKit.label("Di vật: " + ", ".join(names), UiKit.FONT_SMALL, Color(0.8, 0.77, 0.7)))
	# Thanh tiến độ: mỗi lớp một chấm.
	var prog := flow.path_progress()
	var dots := UiKit.hbox(6)
	for i in range(1, int(prog["total"]) + 1):
		var dot := UiKit.label("●" if i <= int(prog["layer"]) else "○", UiKit.FONT_SMALL, UiKit.COLOR_ACCENT if i == int(prog["layer"]) else Color(0.6, 0.58, 0.52), false)
		dots.add_child(dot)
	dots.add_child(UiKit.label("  Lớp %d/%d" % [prog["layer"], prog["total"]], UiKit.FONT_SMALL, Color.WHITE, false))
	box.add_child(dots)
	var pending := run.choice_pending
	if pending:
		box.add_child(UiKit.label("Chọn một lối rẽ:", UiKit.FONT_SMALL, Color.WHITE))
	var strip := UiKit.hbox(14)
	strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for spec: RoomSpec in flow.path_options():
		var chosen := (not pending) and spec.choice == run.choice
		var tag := Color(0.55, 0.52, 0.46)
		match spec.type:
			RoomSpec.Type.ELITE:
				tag = Color(0.62, 0.28, 0.22)
			RoomSpec.Type.BOSS:
				tag = Color(0.75, 0.15, 0.15)
			RoomSpec.Type.BATTLE:
				tag = Color(0.55, 0.52, 0.46)
			_:
				tag = Color(0.32, 0.50, 0.40)
		var p := UiKit.panel(Color(0.30, 0.25, 0.12) if chosen else Color(0.14, 0.13, 0.12), 0)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := UiKit.vbox(0)
		var band := UiKit.panel(tag, 8)
		band.add_child(UiKit.label("LỐI %d" % (spec.choice + 1) if pending or spec.type != RoomSpec.Type.BOSS else "BOSS", UiKit.FONT_SMALL, UiKit.COLOR_INK, false))
		var f := UiKit.display_font()
		if f != null:
			(band.get_child(0) as Label).add_theme_font_override("font", f)
		v.add_child(band)
		var body := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			body.add_theme_constant_override("margin_" + side, 14)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var inner := UiKit.vbox(8)
		var title := UiKit.label(spec.label(), 34, Color.WHITE)
		if f != null:
			title.add_theme_font_override("font", f)
		inner.add_child(title)
		inner.add_child(UiKit.label(ROOM_HINT.get(spec.type, ""), UiKit.FONT_SMALL, Color(0.78, 0.75, 0.68)))
		if pending:
			var pick := UiKit.button("Chọn lối này", Vector2(0, 64))
			pick.name = "Pick_%d" % spec.choice
			var c := spec.choice
			pick.pressed.connect(func(): flow.choose_room(c))
			inner.add_child(pick)
		elif chosen and flow.path_options().size() > 1:
			inner.add_child(UiKit.label("✔ Đã chọn", UiKit.FONT_SMALL, UiKit.COLOR_ACCENT))
		body.add_child(inner)
		v.add_child(body)
		p.add_child(v)
		strip.add_child(p)
	box.add_child(strip)
	var spec: RoomSpec = flow.plan.get_room(run.room_index())
	if spec.type == RoomSpec.Type.BOSS and not pending:
		box.add_child(UiKit.label("Boss: %s. %s" % [spec.boss_name, spec.boss_rule], UiKit.FONT_SMALL, UiKit.COLOR_BAD))
	var go := UiKit.primary(UiKit.button("Vào phòng", Vector2(420, 84)))
	go.name = "EnterRoom"
	go.disabled = pending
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
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	SwipeScroll.attach(scroll)
	root.add_child(scroll)
	var wrap := CenterContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(wrap)
	var box := UiKit.vbox(12)
	box.custom_minimum_size = Vector2(800, 0)
	wrap.add_child(box)
	box.add_child(UiKit.label(Endings.title(e), UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	box.add_child(UiKit.label(Endings.summary(e), UiKit.FONT))
	box.add_child(UiKit.label(str(rec.get("reason", "")), UiKit.FONT, UiKit.COLOR_BAD))
	if int(rec.get("daily", 0)) > 0:
		box.add_child(UiKit.label("Màn hằng ngày %d (kinh nghiệm nhân đôi)" % int(rec["daily"]), UiKit.FONT_SMALL, UiKit.COLOR_ACCENT))
	var best := str(rec.get("best_unit", ""))
	var best_name := flow.db.get_unit(best).ten if best != "" and flow.db.has_unit(best) else "không có"
	box.add_child(UiKit.label("Số phòng đã qua: %d. Mực cuối: %d. Máu cuối: %d. Quân mạnh nhất: %s." % [int(rec.get("rooms", 0)), int(rec.get("ink", 0)), int(rec.get("hp", 0)), best_name], UiKit.FONT_SMALL))
	for line in summary_lines(rec, flow.db):
		box.add_child(UiKit.label(line, UiKit.FONT_SMALL))
	var gain := flow.last_profile_gain
	if not gain.is_empty():
		box.add_child(UiKit.label("Kinh nghiệm +%d%s." % [int(gain["xp"]), " — LÊN CHỨC: " + flow.profile.rank_name() if bool(gain["level_up"]) else ""], UiKit.FONT_SMALL, UiKit.COLOR_ACCENT))
		for id in gain["new"]:
			box.add_child(UiKit.label("Thành tựu mới: %s" % String(PlayerProfile.ACHIEVEMENTS[id][0]), UiKit.FONT_SMALL, UiKit.COLOR_ACCENT))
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
	pass


## Các dòng thống kê của một ván (dùng cho màn kết thúc và lịch sử).
static func summary_lines(rec: Dictionary, db: UnitDatabase) -> Array:
	var lines: Array = []
	var won := int(rec.get("won", 0))
	var lost := int(rec.get("lost", 0))
	if won + lost > 0:
		lines.append("Trận thắng: %d. Trận thua: %d." % [won, lost])
	if int(rec.get("hardest_stage", 0)) > 0 and float(rec.get("hardest_ratio", 2.0)) <= 1.0:
		var t := int(rec.get("hardest_type", 0))
		var name_of := {RoomSpec.Type.ELITE: "tinh nhuệ", RoomSpec.Type.BOSS: "boss"}
		lines.append("Trận thắng sát nút nhất: ải %d, lớp %d (%s), chỉ còn %d%% máu." % [int(rec["hardest_stage"]), int(rec["hardest_layer"]), String(name_of.get(t, "thường")), int(round(float(rec["hardest_ratio"]) * 100.0))])
	var top: Array = rec.get("top_damage", [])
	if not top.is_empty():
		var parts: Array = []
		for r: Dictionary in top:
			var id := str(r.get("id", ""))
			parts.append("%s %d" % [db.get_unit(id).ten if db.has_unit(id) else id, int(r.get("damage", 0))])
		lines.append("Sát thương gây ra: " + ", ".join(parts) + ".")
	return lines


static func history(root: Control, flow: GameFlow, on_back: Callable) -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	SwipeScroll.attach(scroll)
	root.add_child(scroll)
	var box := UiKit.vbox(12)
	box.custom_minimum_size = Vector2(1100, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.add_child(UiKit.label("Lịch sử ván", UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	var h := flow.store.load_history()
	if h.is_empty():
		box.add_child(UiKit.label("Chưa có ván nào kết thúc.", UiKit.FONT))
	for rec: Dictionary in h:
		var p := UiKit.panel(UiKit.COLOR_PANEL, 14)
		var v := UiKit.vbox(4)
		var e := int(rec.get("ending", 0))
		v.add_child(UiKit.label("%s · %s" % [Endings.title(e), Difficulty.level_name(int(rec.get("difficulty", 0)))], 26, UiKit.COLOR_ACCENT))
		v.add_child(UiKit.label("%d phòng, mực cuối %d, seed %d." % [int(rec.get("rooms", 0)), int(rec.get("ink", 0)), int(rec.get("seed", 0))], 22))
		for line in summary_lines(rec, flow.db):
			v.add_child(UiKit.label(line, 20, Color(0.8, 0.77, 0.7)))
		p.add_child(v)
		box.add_child(p)
	var back := UiKit.button("Quay lại", Vector2(420, 72))
	back.name = "Back"
	back.pressed.connect(on_back)
	box.add_child(back)


static func profile(root: Control, flow: GameFlow, on_back: Callable, on_history: Callable) -> void:
	var p := flow.profile
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	SwipeScroll.attach(scroll)
	root.add_child(scroll)
	var box := UiKit.vbox(12)
	box.custom_minimum_size = Vector2(1100, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.add_child(UiKit.label("Hồ sơ nhân viên", UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	var head := UiKit.panel(UiKit.COLOR_PANEL, 14)
	var hv := UiKit.vbox(4)
	hv.add_child(UiKit.label("%s (cấp %d)" % [p.rank_name(), p.level()], 28, UiKit.COLOR_ACCENT))
	var nxt := "Đã đạt cấp tối đa." if p.xp_to_next() == 0 else "Còn %d kinh nghiệm để lên cấp." % p.xp_to_next()
	hv.add_child(UiKit.label("Kinh nghiệm %d. %s Mỗi cấp +%d mực khởi đầu (hiện +%d)." % [p.xp, nxt, PlayerProfile.START_INK_PER_LEVEL, p.start_ink_bonus()], 22))
	hv.add_child(UiKit.label("Số ván: %d. Good ending: %d. Kỷ lục: %d phòng. Kết thúc đã xem: %d/5." % [p.runs, p.good_runs, p.best_rooms, p.endings_seen.size()], 22))
	var best_daily := 0
	for k in p.daily_results:
		best_daily = maxi(best_daily, int(p.daily_results[k]["rooms"]))
	hv.add_child(UiKit.label("Màn hằng ngày: đã chơi %d ngày, tốt nhất %d phòng." % [p.daily_results.size(), best_daily], 22))
	head.add_child(hv)
	box.add_child(head)
	box.add_child(UiKit.label("Thành tựu (%d/%d)" % [p.unlocked.size(), PlayerProfile.ACHIEVEMENTS.size()], 28, UiKit.COLOR_ACCENT))
	for id in PlayerProfile.ACHIEVEMENTS:
		var done := p.unlocked.has(id)
		var row := UiKit.panel(UiKit.COLOR_PANEL if done else Color(0.1, 0.095, 0.09), 10)
		var v := UiKit.vbox(2)
		v.add_child(UiKit.label(("✔ " if done else "○ ") + String(PlayerProfile.ACHIEVEMENTS[id][0]), 24, UiKit.COLOR_ACCENT if done else Color(0.6, 0.58, 0.52)))
		v.add_child(UiKit.label(String(PlayerProfile.ACHIEVEMENTS[id][1]), 20, Color(0.85, 0.82, 0.75) if done else Color(0.5, 0.48, 0.44)))
		row.add_child(v)
		box.add_child(row)
	var his := UiKit.button("Lịch sử ván", Vector2(420, 72))
	his.name = "OpenHistory"
	his.pressed.connect(on_history)
	box.add_child(his)
	var back := UiKit.button("Quay lại", Vector2(420, 72))
	back.name = "Back"
	back.pressed.connect(on_back)
	box.add_child(back)


static func story(root: Control, flow: GameFlow, on_continue: Callable) -> void:
	var box := UiKit.vbox(18)
	box.custom_minimum_size = Vector2(900, 0)
	box.add_child(UiKit.label("Ải %d: %s" % [flow.run.stage, flow.stage_name()], UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	box.add_child(UiKit.label(StoryText.title(flow.run.stage), 30, Color(0.85, 0.82, 0.75)))
	for line in StoryText.paragraphs(flow.run.stage):
		var l := UiKit.label(String(line), 24, Color(0.93, 0.9, 0.82))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(900, 0)
		box.add_child(l)
	var go := UiKit.button("Bước vào", Vector2(420, 76))
	go.name = "StoryContinue"
	UiKit.primary(go)
	go.pressed.connect(on_continue)
	box.add_child(go)
	root.add_child(UiKit.center(box))
