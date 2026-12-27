class_name BattleReport
extends RefCounted
## Màn sau trận (mục 20 GDD): chọn ống tiêm hay nhận kết quả, bảng kết toán, chọn phần thưởng.


static func build(root: Control, flow: GameFlow) -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	SwipeScroll.attach(scroll)
	var box := UiKit.vbox(14)
	box.custom_minimum_size = Vector2(1100, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var rf := flow.room_flow
	var won := rf.player_won()
	var title := "Thắng trận!" if won else ("Hòa (hết giờ), tính là không thắng" if rf.result.winner == BattleRunner.DRAW else "Thua trận")
	box.add_child(UiKit.label(title, UiKit.FONT_BIG, UiKit.COLOR_ACCENT if won else UiKit.COLOR_BAD))
	if flow.phase == GameFlow.Phase.SETTLE:
		_build_choice(box, flow)
	else:
		_build_report(box, flow)


static func _build_choice(box: VBoxContainer, flow: GameFlow) -> void:
	var run := flow.run
	var rf := flow.room_flow
	box.add_child(UiKit.label("Quân sống sót: %d. Quân mất: %d. Thời gian: %.0f giây." % [rf.result.player_survivors.size(), rf.result.player_dead.size(), rf.result.duration], UiKit.FONT))
	var go := UiKit.button("Nhận kết quả", Vector2(420, 80))
	go.name = "Settle"
	go.pressed.connect(flow.settle_battle)
	box.add_child(go)
	if flow.can_use_syringe():
		var range := Syringe.hp_loss_range(run)
		var panel := UiKit.panel()
		var v := UiKit.vbox(10)
		v.add_child(UiKit.label("Ống tiêm (còn %d): thu hồi %d%% vốn mực quân địch chết thay cho mức thường, đổi lại mất %d đến %d máu." % [run.syringes, roundi(float(run.rules.syringe["recovery"]) * 100.0), range.x, range.y], UiKit.FONT_SMALL))
		var syringe_btn := UiKit.button("Dùng ống tiêm", Vector2(420, 72))
		syringe_btn.name = "UseSyringe"
		if Syringe.may_kill(run):
			v.add_child(UiKit.label("CẢNH BÁO: máu hiện tại là %d, dùng ống có thể làm bạn chết." % run.hp, UiKit.FONT_SMALL, UiKit.COLOR_BAD))
			syringe_btn.text = "Tôi hiểu, vẫn dùng ống tiêm"
		syringe_btn.pressed.connect(flow.use_syringe)
		v.add_child(syringe_btn)
		panel.add_child(v)
		box.add_child(panel)


static func _unit_names(flow: GameFlow, ids: Array) -> String:
	var parts: PackedStringArray = []
	for id in ids:
		parts.append(flow.db.get_unit(str(id)).ten if flow.db.has_unit(str(id)) else str(id))
	return ", ".join(parts)


static func _build_report(box: VBoxContainer, flow: GameFlow) -> void:
	var run := flow.run
	var rf := flow.room_flow
	var rep := rf.report
	var lines: Array = []   # {text, color}
	if rep.won:
		lines.append(["Lương phòng: +%d mực" % rep.wage, Color.WHITE])
		lines.append(["Thu hồi mực từ quân địch chết (%d vốn × %d%%): +%d mực" % [rep.enemy_dead_value, roundi(rep.recovery_ratio * 100.0), rep.recovery], Color.WHITE])
		if rf.tax_refunded > 0:
			lines.append(["Thuế boss đã hoàn lại: +%d mực" % rf.tax_refunded, Color.WHITE])
		elif rf.tax_paid > 0:
			lines.append(["Thuế boss: -%d mực" % rf.tax_paid, UiKit.COLOR_BAD])
	elif rf.penalty != null and rf.penalty.applied:
		lines.append(["Mất máu: -%d (còn %d)" % [rf.penalty.hp_lost, rf.penalty.hp_after], UiKit.COLOR_BAD])
		if rf.penalty.ink_loss_triggered:
			lines.append(["Mất mực: -%d (%d%% ví)" % [rf.penalty.ink_lost, roundi(rf.penalty.ink_loss_ratio * 100.0)], UiKit.COLOR_BAD])
		if rf.tax_paid > 0:
			lines.append(["Thuế boss đã mất: -%d mực" % rf.tax_paid, UiKit.COLOR_BAD])
	if rf.syringe_used:
		lines.append(["Dùng ống tiêm: -%d máu" % rf.syringe_hp_lost, UiKit.COLOR_BAD])
	if not rep.lost_unit_ids.is_empty():
		var injured := not rep.injured_ids.is_empty()
		lines.append(["%s: %s (vốn %d mực)" % ["Quân bị thương" if injured else "Quân mất", _unit_names(flow, rep.lost_unit_ids), rep.lost_value], UiKit.COLOR_BAD])
	if rf.staffing_hp_lost > 0:
		lines.append(["Điều khoản nhân sự: -%d máu" % rf.staffing_hp_lost, UiKit.COLOR_BAD])
	if rf.syringe_dropped:
		lines.append(["Nhặt được 1 ống tiêm (đang có %d)" % run.syringes, UiKit.COLOR_ACCENT])
	for n: Dictionary in rf.contract_notes:
		match str(n.get("type", "")):
			"repaid":
				lines.append(["Trả khoản vay nóng: -%d mực" % int(n["ink"]), Color.WHITE])
			"defaulted":
				lines.append(["Không đủ trả khoản vay nóng: mất hết %d mực và %d máu" % [int(n["ink"]), int(n["hp"])], UiKit.COLOR_BAD])
	lines.append(["Mực: %d → %d. Máu hiện tại: %d/%d." % [rep.ink_before, run.ink, run.hp, run.max_hp], UiKit.COLOR_ACCENT])
	var table := UiKit.panel()
	var tv := UiKit.vbox(8)
	for l in lines:
		tv.add_child(UiKit.label(str(l[0]), UiKit.FONT_SMALL, l[1]))
	table.add_child(tv)
	box.add_child(table)
	if not run.alive:
		box.add_child(UiKit.label("Bạn đã hết máu.", UiKit.FONT, UiKit.COLOR_BAD))
	var reward := flow.pending_reward()
	if reward != null and run.alive:
		_build_reward(box, flow, reward)
	var cont := UiKit.button("Tiếp tục", Vector2(420, 80))
	cont.name = "ContinueAfterBattle"
	cont.disabled = reward != null and run.alive
	cont.pressed.connect(flow.continue_after_battle)
	box.add_child(cont)


static func _build_reward(box: VBoxContainer, flow: GameFlow, reward: RoomRewards.Reward) -> void:
	var panel := UiKit.panel(Color(0.2, 0.18, 0.1))
	var v := UiKit.vbox(10)
	match reward.kind:
		RoomRewards.Kind.BLUEPRINT:
			v.add_child(UiKit.label("Phần thưởng: chọn 1 bản vẽ mặt nạ", UiKit.FONT, UiKit.COLOR_ACCENT))
		RoomRewards.Kind.RELIC:
			v.add_child(UiKit.label("Phần thưởng: chọn 1 di vật (có tác dụng đến hết ván)", UiKit.FONT, UiKit.COLOR_ACCENT))
		RoomRewards.Kind.TIER3:
			v.add_child(UiKit.label("Phần thưởng: chọn 1 quân cấp 3", UiKit.FONT, UiKit.COLOR_ACCENT))
		_:
			v.add_child(UiKit.label("Phần thưởng: %d mực" % reward.ink, UiKit.FONT, UiKit.COLOR_ACCENT))
	if reward.kind == RoomRewards.Kind.INK:
		var take := UiKit.button("Nhận %d mực" % reward.ink, Vector2(420, 72))
		take.name = "ClaimInk"
		take.pressed.connect(func(): flow.claim_reward(""))
		v.add_child(take)
	else:
		var row := UiKit.hbox(12)
		for id: String in reward.options:
			var b := UiKit.button(_option_text(flow, reward.kind, id), Vector2(0, 150))
			b.name = "Reward_" + id
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 20)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.pressed.connect(func(): flow.claim_reward(id))
			row.add_child(b)
		v.add_child(row)
	if flow.reward_message != "":
		v.add_child(UiKit.label(flow.reward_message, UiKit.FONT_SMALL, UiKit.COLOR_BAD))
		var sell_row := HFlowContainer.new()
		sell_row.add_theme_constant_override("h_separation", 10)
		sell_row.add_theme_constant_override("v_separation", 10)
		for u: BattleUnit in flow.run.roster:
			if u.data.cap < 3 or u.injured:
				var sb := UiKit.button("Bán %s ★%d (+%d)" % [u.data.ten, u.star, flow.shop.sell_value(u)], Vector2(0, 56))
				sb.add_theme_font_size_override("font_size", 18)
				sb.pressed.connect(func(): flow.sell_for_reward(u))
				sell_row.add_child(sb)
		v.add_child(sell_row)
	var skip := UiKit.button("Bỏ qua phần thưởng", Vector2(420, 64))
	skip.name = "DeclineReward"
	skip.pressed.connect(flow.decline_reward)
	v.add_child(skip)
	panel.add_child(v)
	box.add_child(panel)


static func _option_text(flow: GameFlow, kind: int, id: String) -> String:
	if kind == RoomRewards.Kind.RELIC:
		return Relic.describe(id)
	if kind == RoomRewards.Kind.BLUEPRINT:
		var d: Dictionary = flow.catalog.masks.get(id, {})
		return "%s\n%s" % [str(d.get("ten", id)), str(d.get("mo_ta", ""))]
	var u := flow.db.get_unit(id)
	return "%s (%s, %s)\nMáu %d, sát thương %d" % [u.ten, u.phong_ban, u.vai_tro, roundi(u.mau), roundi(u.sat_thuong)]
