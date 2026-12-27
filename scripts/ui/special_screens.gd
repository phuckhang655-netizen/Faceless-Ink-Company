class_name SpecialScreens
extends RefCounted
## Màn các phòng không có trận (mục 20 GDD): Máy nước, Phòng nghỉ, Sự kiện. Logic ở WaterMachine, RestRoom, EventRoom.

const CHOICE_TEXT := {
	"stay": ["Ở lại họp", "Mất {hp} máu, nhận 1 bản vẽ chưa nhặt."],
	"copy": ["Photocopy 1 quân", "Trả {cost} mực, {pct}% ra thêm 1 bản sao của một quân ★1; không thì máy kẹt và mất mực."],
	"open": ["Mở phong bì", "Nhận {ink_min} đến {ink_max} mực, nhưng {fake_pct}% là phong bì giả và mất {hp} máu."],
	"syringe": ["Lấy ống tiêm", "Nhận 1 ống tiêm (theo giới hạn mỗi ải)."],
	"drink": ["Uống thuốc", "Hồi {heal} máu."],
	"bet_50": ["Cược 50", "{win_pct}% thắng thêm 50 mực, thua mất 50 mực."],
	"bet_100": ["Cược 100", "{win_pct}% thắng thêm 100 mực, thua mất 100 mực."],
	"bet_200": ["Cược 200", "{win_pct}% thắng thêm 200 mực, thua mất 200 mực."],
	"search": ["Lục kho", "Nhận 1 mặt nạ ngẫu nhiên, nhưng {fail_pct}% sập kệ và mất {hp} máu."],
	"audit": ["Soát sổ", "Nhận {base} mực cộng {per_unit} mực cho mỗi Kế toán của bạn, tối đa {cap}."],
	"release": ["Cho 1 quân nghỉ việc", "Quân rời đi, bạn nhận lại toàn bộ vốn mực của quân đó."],
	"reward": ["Thưởng 1 quân", "Trả {cost} mực, quân đó thành Nhân viên gương mẫu (+{bonus_pct}% máu và sát thương)."],
	"take": ["Lấy {ink} mực", "Nhận {ink} mực, nhưng kẻ địch ở trận kế tiếp +{enemy_pct}% máu."],
	"leave": ["Bỏ đi", "Không làm gì."],
}


static func build(root: Control, flow: GameFlow) -> void:
	if flow.special is WaterMachine:
		_water(root, flow)
	elif flow.special is RestRoom:
		_rest(root, flow)
	elif flow.special is EventRoom:
		_event(root, flow)
	elif flow.special is BlackMarket:
		_market(root, flow)


static func _frame(root: Control, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	SwipeScroll.attach(scroll)
	root.add_child(scroll)
	var box := UiKit.vbox(14)
	box.custom_minimum_size = Vector2(1100, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.add_child(UiKit.label(title, UiKit.FONT_BIG, UiKit.COLOR_ACCENT))
	return box


static func _leave_button(box: VBoxContainer, flow: GameFlow, text: String = "Rời phòng") -> void:
	var b := UiKit.button(text, Vector2(420, 80))
	b.name = "LeaveRoom"
	b.pressed.connect(flow.leave_special)
	box.add_child(b)


static func _amount_buttons(box: VBoxContainer, amounts: Array, max_amount: int, unit_cost: int, verb: String, on_press: Callable) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 12)
	var seen: Array = []
	for a in amounts + [max_amount]:
		var n := mini(int(a), max_amount)
		if n <= 0 or seen.has(n):
			continue
		seen.append(n)
		var b := UiKit.button("%s %d máu (%d mực)" % [verb, n, n * unit_cost], Vector2(360, 72))
		b.name = "Amount_%d" % n
		b.pressed.connect(func(): on_press.call(n))
		row.add_child(b)
	box.add_child(row)


static func _water(root: Control, flow: GameFlow) -> void:
	var w: WaterMachine = flow.special
	var run := flow.run
	var box := _frame(root, "Máy nước")
	box.add_child(UiKit.label("Đổi mực lấy máu: %d mực cho mỗi 1 máu. Tối đa %d máu mỗi lần ghé (đã mua %d). Máu hiện tại %d/%d." % [w.price, int(run.rules.water_machine["max_hp_per_visit"]), w.bought, run.hp, run.max_hp], UiKit.FONT))
	var most := w.max_purchasable()
	if most > 0:
		_amount_buttons(box, [5, 10], most, w.price, "Mua", flow.water_buy)
	else:
		box.add_child(UiKit.label("Không mua thêm được (đủ máu, hết hạn mức hoặc không đủ mực).", UiKit.FONT_SMALL, Color(0.7, 0.7, 0.78)))
	if flow.special_message != "":
		box.add_child(UiKit.label(flow.special_message, UiKit.FONT, UiKit.COLOR_ACCENT))
	_leave_button(box, flow)


static func _rest(root: Control, flow: GameFlow) -> void:
	var r: RestRoom = flow.special
	var run := flow.run
	var cfg := run.rules.rest_room
	var box := _frame(root, "Phòng nghỉ")
	box.add_child(UiKit.label("Bán máu lấy mực: mỗi 1 máu được %d mực. Tối đa %d máu mỗi lần ghé (đã bán %d), không để máu xuống dưới %d. Máu hiện tại %d/%d." % [r.rate, int(cfg["max_hp_per_visit"]), r.sold, int(cfg["hp_floor"]), run.hp, run.max_hp], UiKit.FONT))
	var most := r.max_sellable()
	if most > 0:
		_amount_buttons(box, [5, 10], most, r.rate, "Bán", flow.rest_sell)
	else:
		box.add_child(UiKit.label("Không bán thêm được (máu quá thấp hoặc hết hạn mức).", UiKit.FONT_SMALL, Color(0.7, 0.7, 0.78)))
	if flow.special_message != "":
		box.add_child(UiKit.label(flow.special_message, UiKit.FONT, UiKit.COLOR_ACCENT))
	_leave_button(box, flow)


static func choice_info(run: RunState, event_id: String, choice_id: String) -> Array:
	var c: Dictionary = run.rules.events.get(event_id, {})
	var info: Array = CHOICE_TEXT.get(choice_id, [choice_id, ""])
	var vars := {
		"hp": int(c.get("hp", 0)), "cost": int(c.get("cost", 0)), "pct": roundi(float(c.get("success", 0.0)) * 100.0),
		"ink_min": int(c.get("ink_min", 0)), "ink_max": int(c.get("ink_max", 0)), "fake_pct": roundi(float(c.get("fake", 0.0)) * 100.0),
		"heal": int(c.get("heal", 0)), "win_pct": roundi(float(c.get("win", 0.0)) * 100.0), "fail_pct": roundi(float(c.get("fail", 0.0)) * 100.0),
		"base": int(c.get("base", 0)), "per_unit": int(c.get("per_unit", 0)), "cap": int(c.get("cap", 0)),
		"bonus_pct": roundi(float(c.get("bonus", 0.0)) * 100.0), "ink": int(c.get("ink", 0)), "enemy_pct": roundi(float(c.get("enemy_hp", 0.0)) * 100.0),
	}
	var out: Array = []
	for part in info:
		out.append(str(part).format(vars))
	return out


static func note_text(flow: GameFlow, n: Dictionary) -> String:
	match str(n.get("type", "")):
		"leave":
			return "Bạn bỏ đi."
		"hp":
			return "Máu %+d." % int(n["amount"])
		"ink":
			return "Mực %+d." % int(n["amount"])
		"blueprint", "mask":
			return "Nhận %s: %s." % ["bản vẽ" if n["type"] == "blueprint" else "mặt nạ", flow.catalog.display_name(str(n["id"]))]
		"copied":
			return "Máy chạy tốt: thêm một bản sao %s." % flow.db.get_unit(str(n["id"])).ten
		"jam":
			return "Máy photocopy bị kẹt, không ra gì."
		"fake":
			return "Phong bì giả!"
		"syringe":
			return "Nhận 1 ống tiêm (hoặc đổi thành mực nếu đã đủ)."
		"bet_won":
			return "Thắng cược: +%d mực." % int(n["amount"])
		"bet_lost":
			return "Thua cược: %d mực." % int(n["amount"])
		"collapse":
			return "Kệ đổ sập!"
		"exemplary":
			return "Quân được thưởng thành Nhân viên gương mẫu."
	return ""


static func _event(root: Control, flow: GameFlow) -> void:
	var e: EventRoom = flow.special
	var run := flow.run
	var box := _frame(root, EventRoom.display_name(e.event_id))
	if e.done:
		for n: Dictionary in e.notes:
			var t := note_text(flow, n)
			if t != "":
				box.add_child(UiKit.label(t, UiKit.FONT, UiKit.COLOR_ACCENT))
		if e.notes.is_empty():
			box.add_child(UiKit.label("Bạn đã xử lý xong sự kiện này.", UiKit.FONT))
		_leave_button(box, flow, "Tiếp tục")
		return
	if flow.special_message != "":
		box.add_child(UiKit.label(flow.special_message, UiKit.FONT_SMALL, UiKit.COLOR_BAD))
	for ch: Dictionary in e.choices():
		var id: String = ch["id"]
		var text := choice_info(run, e.event_id, id)
		var p := UiKit.panel(UiKit.COLOR_PANEL, 14)
		var row := UiKit.hbox(14)
		var desc := UiKit.label(text[1], UiKit.FONT_SMALL)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := UiKit.button(text[0], Vector2(360, 64))
		b.name = "Choice_" + id
		b.disabled = not bool(ch["available"])
		if bool(ch["needs_unit"]):
			b.pressed.connect(func():
				flow.special_message = ""
				_pick_unit(root, flow, id)
			)
		else:
			b.pressed.connect(func(): flow.event_choose(id))
		row.add_child(b)
		row.add_child(desc)
		p.add_child(row)
		box.add_child(p)


## Chọn quân cho lựa chọn cần quân: dựng lại màn với danh sách quân hợp lệ.
static func _pick_unit(root: Control, flow: GameFlow, choice_id: String) -> void:
	UiKit.clear(root)
	var e: EventRoom = flow.special
	var box := _frame(root, EventRoom.display_name(e.event_id))
	box.add_child(UiKit.label("Chọn quân: " + str(choice_info(flow.run, e.event_id, choice_id)[0]), UiKit.FONT, UiKit.COLOR_ACCENT))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 12)
	for u: BattleUnit in flow.run.roster:
		if e.is_available(choice_id, u):
			var b := UiKit.button("%s ★%d (vốn %d)" % [u.data.ten, u.star, u.ink_value], Vector2(0, 72))
			b.name = "Unit_%d" % flow.run.roster.find(u)
			b.pressed.connect(func(): flow.event_choose(choice_id, u))
			row.add_child(b)
	box.add_child(row)
	var back := UiKit.button("Quay lại", Vector2(320, 64))
	back.name = "PickBack"
	back.pressed.connect(func(): flow.event_choose("__none__"))
	box.add_child(back)


static func _market(root: Control, flow: GameFlow) -> void:
	var m: BlackMarket = flow.special
	var box := _frame(root, "Chợ đen")
	box.add_child(UiKit.label("%s: \"%s\"" % [BlackMarket.KEEPERS[m.shopkeeper]["ten"], BlackMarket.KEEPERS[m.shopkeeper]["loi"]], UiKit.FONT_SMALL, UiKit.COLOR_ACCENT))
	box.add_child(UiKit.label("Hàng mỗi ô chỉ mua một lần, không làm mới. Quân giảm %d%% giá." % roundi(float(flow.run.rules.black_market["unit_discount"]) * 100.0), UiKit.FONT_SMALL, Color(0.7, 0.7, 0.78)))
	for i in m.slots.size():
		var s: Dictionary = m.slots[i]
		var name := ""
		var info := ""
		match int(s["kind"]):
			BlackMarket.SlotKind.UNIT:
				var u := flow.db.get_unit(str(s["id"]))
				name = "Quân: %s" % u.ten
			BlackMarket.SlotKind.BLUEPRINT:
				name = "Bản vẽ: %s" % (flow.catalog.display_name(str(s["id"])) if str(s["id"]) != "" else "(hết bản vẽ mới)")
				if str(s["id"]) != "":
					info = str(flow.catalog.masks[s["id"]].get("mo_ta", ""))
			BlackMarket.SlotKind.SYRINGE:
				name = "Ống tiêm"
				info = "Hồi máu từ quân địch đã chết, đổi lại bị nhiễm độc."
		var p := UiKit.panel(UiKit.COLOR_PANEL, 14)
		var row := UiKit.hbox(14)
		var text := UiKit.label(name + ("\n" + info if info != "" else ""), UiKit.FONT_SMALL)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var b := UiKit.button("Hết hàng" if s["sold"] else "Mua (%d mực)" % m.price(i), Vector2(320, 64))
		b.name = "Buy_%d" % i
		b.disabled = bool(s["sold"])
		b.pressed.connect(func(): flow.market_buy(i))
		row.add_child(b)
		p.add_child(row)
		box.add_child(p)
	if flow.special_message != "":
		box.add_child(UiKit.label(flow.special_message, UiKit.FONT, UiKit.COLOR_ACCENT))
	_leave_button(box, flow)
