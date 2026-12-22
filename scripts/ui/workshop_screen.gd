class_name WorkshopScreen
extends RefCounted
## Màn Xưởng mặt nạ (mục 8 và 17 GDD): chế, sửa bản vẽ, gắn, gỡ, bỏ mặt nạ. Logic ở MaskWorkshop.

const RESULT_TEXT := {
	MaskWorkshop.Result.NO_BLUEPRINT: "Chưa có bản vẽ này.",
	MaskWorkshop.Result.INVENTORY_FULL: "Kho mặt nạ đã đầy.",
	MaskWorkshop.Result.NOT_ENOUGH_INK: "Không đủ mực.",
	MaskWorkshop.Result.INVALID: "Không thực hiện được.",
	MaskWorkshop.Result.ALREADY_MASKED: "Quân này đã đeo mặt nạ.",
	MaskWorkshop.Result.NOT_OWNED: "Không có quân này.",
	MaskWorkshop.Result.NO_MASK: "Không có mặt nạ.",
}

var run: RunState
var catalog: MaskCatalog
var db: UnitDatabase
var on_back: Callable
var root: Control
var selected: Mask = null
var message := ""


static func build(p_root: Control, p_run: RunState, p_catalog: MaskCatalog, p_db: UnitDatabase, p_on_back: Callable) -> WorkshopScreen:
	var s := WorkshopScreen.new()
	s.root = p_root
	s.run = p_run
	s.catalog = p_catalog
	s.db = p_db
	s.on_back = p_on_back
	s._build()
	return s


func _icon(id: String) -> Control:
	var tex := ArtLibrary.mask_texture(id)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(64, 66) if tex != null else Vector2.ZERO
	return tr


func mask_text(m: Mask) -> String:
	return "%s (%s): %s" % [catalog.display_name(m.id), m.quality_name(), str(catalog.masks.get(m.id, {}).get("mo_ta", ""))]


func _report(r: int, ok_text: String) -> void:
	message = ok_text if r == MaskWorkshop.Result.OK else str(RESULT_TEXT.get(r, "Không thực hiện được."))
	_build()


func _build() -> void:
	UiKit.clear(root)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var box := UiKit.vbox(12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(1100, 0)
	scroll.add_child(box)
	var head := UiKit.hbox(20)
	head.add_child(UiKit.label("Xưởng mặt nạ", UiKit.FONT_BIG, UiKit.COLOR_ACCENT, false))
	var back := UiKit.button("Đóng xưởng", Vector2(280, 72))
	back.name = "CloseWorkshop"
	back.pressed.connect(on_back)
	head.add_child(back)
	box.add_child(head)
	if message != "":
		box.add_child(UiKit.label(message, UiKit.FONT, UiKit.COLOR_ACCENT))
	_blueprints(box)
	_inventory(box)
	_units(box)


func _blueprints(box: VBoxContainer) -> void:
	box.add_child(UiKit.label("Bản vẽ (chế tốn %d mực)" % MaskWorkshop.craft_cost(run), UiKit.FONT, Color.WHITE))
	if run.blueprint_wear.is_empty():
		box.add_child(UiKit.label("Chưa có bản vẽ nào. Nhặt ở phần thưởng, sự kiện hoặc Chợ đen.", UiKit.FONT_SMALL, Color(0.7, 0.7, 0.78)))
	for id: String in run.blueprint_wear.keys():
		var wear: int = run.blueprint_wear[id]
		var ch := MaskWorkshop.quality_chances(run, wear)
		var info := "%s\n%s\nĐộ mòn %d%%. Thường %d%%, Hiếm %d%%, Truyền thuyết %d%%." % [catalog.display_name(id), str(catalog.masks[id].get("mo_ta", "")), wear, int(ch[0]), int(ch[1]), int(ch[2])]
		if MaskWorkshop.may_break(run, id):
			info += " Có thể làm hỏng bản vẽ!"
		var p := UiKit.panel(UiKit.COLOR_PANEL, 12)
		var row := UiKit.hbox(12)
		row.add_child(_icon(id))
		var t := UiKit.label(info, UiKit.FONT_SMALL)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		var craft := UiKit.button("Chế", Vector2(160, 64))
		craft.name = "Craft_" + id
		craft.pressed.connect(func(): _craft(id))
		row.add_child(craft)
		var rep := UiKit.button("Sửa 10%", Vector2(200, 64))
		rep.name = "Repair_" + id
		rep.disabled = wear < 10
		rep.pressed.connect(func(): _report(MaskWorkshop.repair(run, id, 10), "Đã sửa 10%."))
		row.add_child(rep)
		p.add_child(row)
		box.add_child(p)


func _craft(id: String) -> void:
	var r := MaskWorkshop.craft(run, id)
	if r == MaskWorkshop.Result.OK:
		Sfx.play("craft")
		var m: Mask = run.mask_inventory.back()
		_report(r, "Chế được: %s." % mask_text(m))
	else:
		_report(r, "")


func _inventory(box: VBoxContainer) -> void:
	box.add_child(UiKit.label("Kho mặt nạ (%d/%d). Chạm mặt nạ để chọn rồi gắn lên quân." % [run.mask_inventory.size(), int(run.rules.masks["inventory_max"])], UiKit.FONT, Color.WHITE))
	for i in run.mask_inventory.size():
		var m: Mask = run.mask_inventory[i]
		var p := UiKit.panel(UiKit.COLOR_ACCENT.darkened(0.55) if m == selected else UiKit.COLOR_PANEL, 12)
		var row := UiKit.hbox(12)
		row.add_child(_icon(m.id))
		var t := UiKit.label(mask_text(m), UiKit.FONT_SMALL)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		var sel := UiKit.button("Bỏ chọn" if m == selected else "Chọn", Vector2(180, 60))
		sel.name = "SelectMask_%d" % i
		sel.pressed.connect(func():
			selected = null if m == selected else m
			message = ""
			_build()
		)
		row.add_child(sel)
		var drop := UiKit.button("Bỏ đi", Vector2(160, 60))
		drop.name = "DiscardMask_%d" % i
		drop.pressed.connect(func():
			MaskWorkshop.discard(run, m)
			if selected == m:
				selected = null
			_report(MaskWorkshop.Result.OK, "Đã bỏ mặt nạ.")
		)
		row.add_child(drop)
		p.add_child(row)
		box.add_child(p)


func _units(box: VBoxContainer) -> void:
	box.add_child(UiKit.label("Quân (gỡ mặt nạ tốn %d mực)" % int(run.rules.masks["swap_cost"]), UiKit.FONT, Color.WHITE))
	for i in run.roster.size():
		var u: BattleUnit = run.roster[i]
		var p := UiKit.panel(UiKit.COLOR_PANEL, 12)
		var row := UiKit.hbox(12)
		var txt := "%s ★%d: %s" % [u.data.ten, u.star, mask_text(u.mask) if u.mask != null else "chưa đeo mặt nạ"]
		var t := UiKit.label(txt, UiKit.FONT_SMALL)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		if u.mask != null:
			var d := UiKit.button("Gỡ", Vector2(160, 60))
			d.name = "Detach_%d" % i
			d.pressed.connect(func(): _report(MaskWorkshop.detach(run, u), "Đã gỡ mặt nạ về kho."))
			row.add_child(d)
		elif selected != null:
			var a := UiKit.button("Gắn", Vector2(160, 60))
			a.name = "Attach_%d" % i
			a.pressed.connect(func():
				var m := selected
				selected = null
				var r := MaskWorkshop.attach(run, m, u)
				if r == MaskWorkshop.Result.OK:
					Sfx.play("attach")
				_report(r, "Đã gắn mặt nạ.")
			)
			row.add_child(a)
		p.add_child(row)
		box.add_child(p)
