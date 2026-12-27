extends Node
## Chụp ảnh các màn hình chính để kiểm tra bố cục. Chạy:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . res://tools/screenshot.tscn
## Ảnh lưu ở /tmp/shots. Không dùng trong game.
func _ready() -> void:
	var store := SaveManager.new("user://shot.json", "user://shot_r.json")
	store.clear_run()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var f := GameFlow.new(rules, db, cat, store)
	var root := GameRoot.new()
	root.setup(f)
	add_child(root)
	await _snap("menu")
	root._in_howto = true
	root._refresh()
	await _snap("howto")
	root._in_howto = false
	root._in_settings = true
	root._refresh()
	await _snap("settings")
	root._in_settings = false
	root._refresh()
	f.new_game("3")
	await _snap("story")
	f.mark_story_seen()
	root._refresh()
	await _snap("contract")
	f.sign_contract(f.contract_offers()[0])
	await _snap("path")
	f.run.advance_room()
	f.run.advance_room()
	root._refresh()
	await _snap("path2")
	f.choose_room(0)
	await _snap("path3")
	f.run.room = 1
	f.run.picks.clear()
	f.run.choice = 0
	f.run.choice_pending = false
	root._refresh()
	f.enter_room()
	f.run.ink = 600
	f.prep.buy(0); f.prep.buy(1)
	for uid in ["bao_ve_tuan_tra", "ke_toan_vien", "thu_ky_phap_che"]:
		f.run.add_unit(BattleUnit.new(db.get_unit(uid), BattleUnit.Side.PLAYER))
	f.prep.auto_arrange()
	f.prep.select(f.prep.field_units()[0])
	var mk: Mask = Mask.new()
	mk.id = cat.ids()[0]
	f.prep.field_units()[1].mask = mk
	f.screen_changed.emit(f.screen)
	await _snap("prep")
	f.begin_battle()
	for i in 80:
		await get_tree().process_frame
	await _snap("battle")
	root.find_child("OrderButton", true, false).pressed.emit()
	await _snap("order")
	root.find_child("OrderMenu", true, false).visible = false
	for u: BattleUnit in f.room_flow.runner.ctx.units:
		u.energy = f.room_flow.runner.ctx.config.energy_max
	for i in 12:
		await get_tree().process_frame
	await _snap("ultimate")
	var v: BattleView = root.find_children("*", "BattleView", true, false)[0]
	v.skip_to_end()
	await _snap("settle")
	f.settle_battle()
	await _snap("report")
	# phòng đặc biệt và xưởng
	for t in [["water", RoomSpec.Type.WATER_MACHINE], ["rest", RoomSpec.Type.REST], ["event", RoomSpec.Type.EVENT], ["market", RoomSpec.Type.SPECIAL_SHOP]]:
		f.run.room = 4
		f.plan.get_room(f.run.room_index()).type = t[1]
		f.run.hp = 60
		f.run.ink = 800
		f.enter_room()
		await _snap(t[0])
	MaskWorkshop.take_blueprint(f.run, cat, cat.ids()[0])
	MaskWorkshop.take_blueprint(f.run, cat, cat.ids()[1])
	MaskWorkshop.craft(f.run, cat.ids()[0])
	root.open_workshop()
	await _snap("workshop")
	var m: Mask = f.run.mask_inventory[0]
	root.close_workshop()
	root.open_contracts()
	await _snap("contracts")
	root.close_contracts()
	f.run.hp = 0
	f.finish_room(false)
	await _snap("ending")
	root._in_history = true
	root._refresh()
	await _snap("history")
	root._in_history = false
	root._in_profile = true
	root._refresh()
	await _snap("profile")
	get_tree().quit()

func _snap(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % name)
