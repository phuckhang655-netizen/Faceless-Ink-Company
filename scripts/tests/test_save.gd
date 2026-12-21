extends SceneTree
## Kiểm tra việc 4.1 và 4.2 (lưu/tải ván), chạy: godot --headless --script res://scripts/tests/test_save.gd

var _failures := 0
var _checks := 0


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var run := _make_run(rules, db)
	var field: Array = [run.roster[0], run.roster[2]]
	var extra := {"shop_offers": ["a", "", "b"], "water_bought": 3}
	var d := SaveData.to_dict(run, field, extra)
	var text := JSON.stringify(d, "", false)   # đi qua JSON như khi ghi file thật
	var f: Array = []
	var ex: Dictionary = {}
	var back := SaveData.from_dict(JSON.parse_string(text), rules, db, f, ex)
	_expect(back != null, "dựng lại được")
	if back != null:
		_compare(run, back, f, ex)
	_test_file(rules, db, run)
	_test_bad(rules, db, d)
	_test_room_extra(rules, db, run)
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _make_run(rules: RunRules, db: UnitDatabase) -> RunState:
	var run := RunState.new(rules, 123456)
	run.ink = 777
	run.hp = 63
	run.stage = 3
	run.room = 4
	run.syringes = 2
	run.syringes_gained_this_stage = 1
	run.blueprint_wear = {"nu_cuoi": 20, "gian_du": 45, "bong_toi": 0}  # cố ý không theo thứ tự chữ cái
	run.blueprints_collected = ["nu_cuoi", "gian_du", "trang"]
	run.mask_inventory = [Mask.new("trang", Mask.Quality.RARE)]
	run.masks_crafted = 4
	run.contract_id = "thu_viec"
	run.signed_contracts = ["thu_viec"]
	run.seen_events = ["quy_den"]
	run.tier3_received = ["x"]
	run.next_battle_enemy_hp = 0.15
	run.craft_no_wear = true
	run.expansion_slots = 1
	run.extra_field_slots = 1
	var ids: Array = []
	for u: UnitData in db.purchasable():
		ids.append(u.id)
	ids.sort()
	for i in 4:
		var u := BattleUnit.new(db.get_unit(ids[i]), BattleUnit.Side.PLAYER)
		u.ink_value += 10 * i
		run.roster.append(u)
	run.roster[0].star = 2
	run.roster[0].max_hp *= 1.8
	run.roster[0].hp = run.roster[0].max_hp
	run.roster[0].mask = Mask.new("nu_cuoi", Mask.Quality.LEGENDARY)
	run.roster[1].injured = true
	run.roster[1].hp = 0.0
	run.roster[2].exemplary = true
	run.roster[2].attack *= 1.1
	return run


func _compare(a: RunState, b: RunState, f: Array, ex: Dictionary) -> void:
	for k in ["run_seed", "ink", "hp", "max_hp", "stage", "room", "syringes", "syringes_gained_this_stage",
			"masks_crafted", "contract_id", "expansion_slots", "extra_field_slots", "craft_no_wear", "ending",
			"syringe_banned", "completed"]:
		_expect(a.get(k) == b.get(k), "trường %s giữ nguyên" % k)
	_expect(is_equal_approx(a.next_battle_enemy_hp, b.next_battle_enemy_hp), "next_battle_enemy_hp")
	_expect(a.blueprint_wear == b.blueprint_wear and a.blueprint_wear.keys() == b.blueprint_wear.keys(), "độ mòn bản vẽ (giữ cả thứ tự khóa)")
	_expect(a.blueprints_collected == b.blueprints_collected, "bản vẽ đã nhặt")
	_expect(a.signed_contracts == b.signed_contracts and a.seen_events == b.seen_events and a.tier3_received == b.tier3_received, "danh sách đã nhận")
	_expect(b.mask_inventory.size() == 1 and b.mask_inventory[0].id == "trang" and b.mask_inventory[0].quality == Mask.Quality.RARE, "kho mặt nạ")
	_expect(a.roster.size() == b.roster.size(), "số quân")
	for i in mini(a.roster.size(), b.roster.size()):
		var x: BattleUnit = a.roster[i]
		var y: BattleUnit = b.roster[i]
		_expect(x.data.id == y.data.id and x.star == y.star and x.ink_value == y.ink_value, "quân %d: loại, sao, vốn" % i)
		_expect(is_equal_approx(x.max_hp, y.max_hp) and is_equal_approx(x.hp, y.hp) and is_equal_approx(x.attack, y.attack) and is_equal_approx(x.armor, y.armor), "quân %d: chỉ số" % i)
		_expect(x.injured == y.injured and x.exemplary == y.exemplary, "quân %d: cờ" % i)
		_expect((x.mask == null) == (y.mask == null), "quân %d: có mặt nạ" % i)
		if x.mask != null and y.mask != null:
			_expect(x.mask.id == y.mask.id and x.mask.quality == y.mask.quality, "quân %d: mặt nạ" % i)
	_expect(f.size() == 2 and f[0] == b.roster[0] and f[1] == b.roster[2], "đội hình ra trận")
	_expect(ex.get("water_bought") == 3 and ex.get("shop_offers") == ["a", "", "b"], "dữ liệu phòng")
	_expect(a.field_slots() == b.field_slots(), "số ô ra trận")


func _test_file(rules: RunRules, db: UnitDatabase, run: RunState) -> void:
	var sm := SaveManager.new("user://test_run.json", "user://test_result.json")
	sm.clear_run()
	_expect(not sm.has_save(), "chưa có file")
	_expect(sm.load_run(rules, db) == null, "không có file thì null")
	_expect(sm.save_run(run, [run.roster[1]], {"k": 1}), "ghi được")
	_expect(sm.has_save(), "có file sau khi ghi")
	_expect(sm.save_run(run), "ghi đè được")
	var f: Array = []
	var back := sm.load_run(rules, db, f)
	_expect(back != null and back.ink == 777 and back.roster.size() == 4, "đọc lại đúng")
	var o := Endings.Outcome.new()
	o.ending = Endings.Ending.ASYLUM
	o.reason = "thử"
	_expect(sm.finish_run(run, o, 20), "ghi hồ sơ kết thúc")
	_expect(not sm.has_save(), "kết thúc xóa ô lưu")
	var r := sm.load_last_result()
	_expect(int(r.get("ending", -1)) == Endings.Ending.ASYLUM and int(r.get("rooms", 0)) == 20 and int(r.get("seed", 0)) == 123456, "hồ sơ kết thúc")
	_expect(str(r.get("best_unit", "")) != "", "có quân mạnh nhất")
	# file hỏng
	var fh := FileAccess.open("user://test_run.json", FileAccess.WRITE)
	fh.store_string("{không phải json")
	fh.close()
	_expect(sm.has_save() and sm.load_run(rules, db) == null, "file hỏng: có file nhưng không đọc được")
	sm.clear_run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_result.json"))


func _test_room_extra(rules: RunRules, db: UnitDatabase, run: RunState) -> void:
	var shop := Shop.new(run, db, 5)
	var original: Array = shop.offers.duplicate()
	shop.offers[1] = ""
	var ex: Dictionary = JSON.parse_string(JSON.stringify(SaveData.room_extra(shop)))
	var shop2 := Shop.new(run, db, 5)
	_expect(shop2.offers == original, "cửa hàng sinh lại cùng hàng từ seed")
	SaveData.restore_room(shop2, ex)
	_expect(shop2.offers[1] == "" and shop2.offers[0] == original[0], "khôi phục ô đã mua")
	var wm := WaterMachine.new(run, 5)
	wm.bought = 7
	var wm2 := WaterMachine.new(run, 5)
	SaveData.restore_room(wm2, JSON.parse_string(JSON.stringify(SaveData.room_extra(wm))))
	_expect(wm2.bought == 7, "máy nước đã mua")
	var rr := RestRoom.new(run, 5)
	rr.sold = 4
	var rr2 := RestRoom.new(run, 5)
	SaveData.restore_room(rr2, JSON.parse_string(JSON.stringify(SaveData.room_extra(rr))))
	_expect(rr2.sold == 4, "phòng nghỉ đã bán")
	var cat := MaskCatalog.load_from_file()
	var bm := BlackMarket.new(run, db, cat, 5)
	bm.slots[0]["sold"] = true
	var bm2 := BlackMarket.new(run, db, cat, 5)
	SaveData.restore_room(bm2, JSON.parse_string(JSON.stringify(SaveData.room_extra(bm))))
	_expect(bm2.slots[0]["sold"] == true and bm2.slots.size() == bm.slots.size(), "Chợ đen đã mua")


func _test_bad(rules: RunRules, db: UnitDatabase, d: Dictionary) -> void:
	_expect(SaveData.from_dict(null, rules, db) == null, "null")
	var old := d.duplicate(true)
	old["version"] = 0
	_expect(SaveData.from_dict(old, rules, db) == null, "sai phiên bản")
	var ghost := d.duplicate(true)
	ghost["roster"][0]["id"] = "khong_ton_tai"
	_expect(SaveData.from_dict(ghost, rules, db) == null, "quân không còn tồn tại")
	var miss := d.duplicate(true)
	miss.erase("hp")
	_expect(SaveData.from_dict(miss, rules, db) == null, "thiếu trường bắt buộc")


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)
