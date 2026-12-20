extends SceneTree
## Kiểm tra việc 3.4 (bản vẽ, chế, sửa, gắn mặt nạ), chạy:
##   godot --headless --script res://scripts/tests/test_masks.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _cat: MaskCatalog


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_cat = MaskCatalog.load_from_file()
	_test_catalog()
	_test_blueprints()
	_test_craft()
	_test_quality_distribution()
	_test_wear_and_break()
	_test_repair()
	_test_attach()
	_test_sell_and_merge()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _unit(id: String = "ke_toan_vien") -> BattleUnit:
	return BattleUnit.new(_db.get_unit(id), BattleUnit.Side.PLAYER)


func _test_catalog() -> void:
	_check(_cat.ids().size() == 12, "có 12 loại mặt nạ")
	_check(_cat.display_name("ke_trom") == "Kẻ trộm", "tên mặt nạ")
	var sums_ok := true
	for band in _rules.masks["quality_bands"]:
		var t := 0
		for c in band["chance"]:
			t += int(c)
		sums_ok = sums_ok and t == 100
	_check(sums_ok and _rules.masks["quality_bands"].size() == 4, "4 dải xác suất, mỗi dải tổng 100")


func _test_blueprints() -> void:
	var run := RunState.new(_rules, 1)
	_check(MaskWorkshop.uncollected(run, _cat).size() == 12, "ban đầu chưa nhặt bản vẽ nào")
	var offer := MaskWorkshop.offer_blueprints(run, _cat, 4)
	_check(offer.size() == 3 and offer[0] != offer[1] and offer[1] != offer[2] and offer[0] != offer[2], "đề nghị 3 bản vẽ khác nhau")
	_check(MaskWorkshop.offer_blueprints(run, _cat, 4) == offer, "đề nghị cố định theo phòng")
	_check(MaskWorkshop.take_blueprint(run, _cat, offer[0]) and run.blueprint_wear[offer[0]] == 0, "nhận bản vẽ, độ mòn 0")
	_check(not MaskWorkshop.take_blueprint(run, _cat, offer[0]), "mỗi loại chỉ nhặt 1 lần")
	_check(not MaskWorkshop.take_blueprint(run, _cat, "khong_co"), "bản vẽ lạ bị từ chối")
	_check(not MaskWorkshop.offer_blueprints(run, _cat, 4).has(offer[0]), "bản vẽ đã nhặt không còn được đề nghị")
	for id: String in _cat.ids():
		MaskWorkshop.take_blueprint(run, _cat, id)
	_check(MaskWorkshop.offer_blueprints(run, _cat, 9).is_empty(), "nhặt hết thì không còn gì để đề nghị")


func _test_craft() -> void:
	var run := RunState.new(_rules, 2)
	_check(MaskWorkshop.craft(run, "nu_cuoi") == MaskWorkshop.Result.NO_BLUEPRINT, "chưa có bản vẽ thì không chế")
	MaskWorkshop.take_blueprint(run, _cat, "nu_cuoi")
	run.ink = 49
	_check(MaskWorkshop.craft(run, "nu_cuoi") == MaskWorkshop.Result.NOT_ENOUGH_INK and run.mask_inventory.is_empty() and run.blueprint_wear["nu_cuoi"] == 0, "thiếu mực: không chế, không mòn")
	run.ink = 500
	_check(MaskWorkshop.craft(run, "nu_cuoi") == MaskWorkshop.Result.OK, "chế được")
	_check(run.ink == 450 and run.mask_inventory.size() == 1 and run.mask_inventory[0].id == "nu_cuoi", "tốn 50 mực, mặt nạ vào kho đúng loại")
	var q: int = run.mask_inventory[0].quality
	_check(run.blueprint_wear["nu_cuoi"] == [10, 20, 35][q], "bản vẽ mòn theo chất lượng")
	# kho đầy
	var run2 := RunState.new(_rules, 3)
	run2.ink = 5000
	for id in ["nu_cuoi", "nuoc_mat", "gian_du", "so_hai", "ngu_gat", "ke_trom", "quan_chuc"]:
		MaskWorkshop.take_blueprint(run2, _cat, id)
	var made := 0
	for id in ["nu_cuoi", "nuoc_mat", "gian_du", "so_hai", "ngu_gat", "ke_trom"]:
		if MaskWorkshop.craft(run2, id) == MaskWorkshop.Result.OK:
			made += 1
	_check(made == 6 and run2.mask_inventory.size() == 6, "kho chứa đủ 6 mặt nạ")
	var ink := run2.ink
	_check(MaskWorkshop.craft(run2, "quan_chuc") == MaskWorkshop.Result.INVENTORY_FULL and run2.ink == ink, "kho đầy thì không chế, không mất mực")
	# tất định
	var a := RunState.new(_rules, 4)
	var b := RunState.new(_rules, 4)
	for r in [a, b]:
		r.ink = 1000
		MaskWorkshop.take_blueprint(r, _cat, "guong")
		MaskWorkshop.craft(r, "guong")
	_check(a.mask_inventory[0].quality == b.mask_inventory[0].quality, "cùng seed cùng chất lượng")
	# hợp đồng
	var c := RunState.new(_rules, 5)
	c.ink = 1000
	c.craft_extra_cost = 30
	MaskWorkshop.take_blueprint(c, _cat, "guong")
	MaskWorkshop.craft(c, "guong")
	_check(c.ink == 920, "Phí hoa hồng: chế tốn 80")
	var d := RunState.new(_rules, 5)
	d.ink = 1000
	d.craft_no_wear = true
	MaskWorkshop.take_blueprint(d, _cat, "guong")
	MaskWorkshop.craft(d, "guong")
	_check(d.blueprint_wear["guong"] == 0, "Giao kèo mất mặt: không mòn")


func _test_quality_distribution() -> void:
	var counts := [0, 0, 0]
	var n := 1500
	for i in n:
		var run := RunState.new(_rules, 1000 + i)
		run.ink = 100
		MaskWorkshop.take_blueprint(run, _cat, "trang")
		MaskWorkshop.craft(run, "trang")
		counts[run.mask_inventory[0].quality] += 1
	_check(absf(counts[0] / float(n) - 0.50) < 0.05, "bản vẽ mới: ~50%% Thường (%d)" % counts[0])
	_check(absf(counts[1] / float(n) - 0.35) < 0.05, "bản vẽ mới: ~35%% Hiếm (%d)" % counts[1])
	_check(absf(counts[2] / float(n) - 0.15) < 0.05, "bản vẽ mới: ~15%% Truyền thuyết (%d)" % counts[2])
	var run := RunState.new(_rules, 1)
	_check(_ints(MaskWorkshop.quality_chances(run, 0)) == [50, 35, 15] and _ints(MaskWorkshop.quality_chances(run, 25)) == [50, 35, 15], "dải 0-25%")
	_check(_ints(MaskWorkshop.quality_chances(run, 26)) == [65, 28, 7] and _ints(MaskWorkshop.quality_chances(run, 50)) == [65, 28, 7], "dải 26-50%")
	_check(_ints(MaskWorkshop.quality_chances(run, 51)) == [80, 18, 2] and _ints(MaskWorkshop.quality_chances(run, 75)) == [80, 18, 2], "dải 51-75%")
	_check(_ints(MaskWorkshop.quality_chances(run, 76)) == [92, 8, 0] and _ints(MaskWorkshop.quality_chances(run, 99)) == [92, 8, 0], "dải 76-99%")


func _test_wear_and_break() -> void:
	var run := RunState.new(_rules, 6)
	run.ink = 1000
	MaskWorkshop.take_blueprint(run, _cat, "bong_toi")
	_check(not MaskWorkshop.may_break(run, "bong_toi"), "bản vẽ mới không có nguy cơ hỏng")
	run.blueprint_wear["bong_toi"] = 90
	_check(MaskWorkshop.may_break(run, "bong_toi"), "mòn 90%%: chế Thường (+10) hỏng được, có cảnh báo")
	run.blueprint_wear["bong_toi"] = 95
	_check(MaskWorkshop.craft(run, "bong_toi") == MaskWorkshop.Result.OK, "chế ở độ mòn 95")
	_check(not run.blueprint_wear.has("bong_toi") and run.blueprints_collected.has("bong_toi"), "đạt 100%% thì bản vẽ mất khỏi ván")
	_check(run.mask_inventory.size() == 1, "mặt nạ của lần chế cuối vẫn được tạo")
	_check(not MaskWorkshop.take_blueprint(run, _cat, "bong_toi"), "bản vẽ hỏng không nhặt lại được")
	_check(MaskWorkshop.craft(run, "bong_toi") == MaskWorkshop.Result.NO_BLUEPRINT, "hết bản vẽ thì không chế nữa")


func _test_repair() -> void:
	var run := RunState.new(_rules, 7)
	run.ink = 100
	MaskWorkshop.take_blueprint(run, _cat, "guong")
	run.blueprint_wear["guong"] = 40
	_check(MaskWorkshop.repair(run, "guong", 20) == MaskWorkshop.Result.OK and run.blueprint_wear["guong"] == 20 and run.ink == 88, "sửa 20%%: 12 mực")
	_check(MaskWorkshop.repair(run, "guong", 25) == MaskWorkshop.Result.INVALID, "sửa không phải bội của 10 bị từ chối")
	_check(MaskWorkshop.repair(run, "guong", 30) == MaskWorkshop.Result.INVALID, "sửa quá độ mòn bị từ chối")
	run.ink = 5
	_check(MaskWorkshop.repair(run, "guong", 10) == MaskWorkshop.Result.NOT_ENOUGH_INK and run.blueprint_wear["guong"] == 20, "thiếu mực: không sửa")
	_check(MaskWorkshop.repair(run, "khong", 10) == MaskWorkshop.Result.NO_BLUEPRINT, "không có bản vẽ")


func _test_attach() -> void:
	var run := RunState.new(_rules, 8)
	run.ink = 100
	var u1 := _unit()
	var u2 := _unit("luat_su")
	run.add_unit(u1)
	run.add_unit(u2)
	var m := Mask.new("gian_du", Mask.Quality.RARE)
	run.mask_inventory.append(m)
	_check(MaskWorkshop.attach(run, m, u1) == MaskWorkshop.Result.OK and u1.mask == m and run.ink == 100 and run.mask_inventory.is_empty(), "gắn lần đầu miễn phí")
	var m2 := Mask.new("trang")
	run.mask_inventory.append(m2)
	_check(MaskWorkshop.attach(run, m2, u1) == MaskWorkshop.Result.ALREADY_MASKED and run.mask_inventory.size() == 1, "quân đã đeo thì từ chối")
	_check(MaskWorkshop.attach(run, Mask.new("trang"), u2) == MaskWorkshop.Result.NO_MASK, "mặt nạ ngoài kho bị từ chối")
	_check(MaskWorkshop.attach(run, m2, _unit()) == MaskWorkshop.Result.NOT_OWNED, "quân ngoài đội bị từ chối")
	_check(MaskWorkshop.move(run, u1, u2) == MaskWorkshop.Result.OK and u2.mask == m and u1.mask == null and run.ink == 90, "chuyển sang quân khác tốn 10")
	_check(MaskWorkshop.move(run, u1, u2) == MaskWorkshop.Result.NO_MASK, "quân nguồn không còn mặt nạ")
	_check(MaskWorkshop.detach(run, u2) == MaskWorkshop.Result.OK and u2.mask == null and run.mask_inventory.has(m) and run.ink == 80, "gỡ về kho tốn 10")
	_check(MaskWorkshop.detach(run, u2) == MaskWorkshop.Result.NO_MASK, "không có gì để gỡ")
	run.ink = 5
	MaskWorkshop.attach(run, m, u1)
	_check(MaskWorkshop.detach(run, u1) == MaskWorkshop.Result.NOT_ENOUGH_INK and u1.mask == m, "thiếu mực không gỡ được")
	_check(MaskWorkshop.discard(run, m2) and not run.mask_inventory.has(m2), "bỏ mặt nạ miễn phí")
	run.ink = 100
	# kho đầy thì không gỡ
	for i in 6:
		run.mask_inventory.append(Mask.new("trang"))
	_check(MaskWorkshop.detach(run, u1) == MaskWorkshop.Result.INVENTORY_FULL and u1.mask == m and run.ink == 100, "kho đầy thì không gỡ")
	run.release()


func _test_sell_and_merge() -> void:
	var run := RunState.new(_rules, 9)
	var shop := Shop.new(run, _db, 0)
	var u := _unit("luat_su")
	u.mask = Mask.new("guong", Mask.Quality.LEGENDARY)
	run.add_unit(u)
	var m := u.mask
	shop.sell(u)
	_check(run.mask_inventory.has(m), "bán quân đeo mặt nạ: mặt nạ về kho")
	# kho đầy thì mất
	var run2 := RunState.new(_rules, 9)
	var shop2 := Shop.new(run2, _db, 0)
	for i in 6:
		run2.mask_inventory.append(Mask.new("trang"))
	var v := _unit("luat_su")
	v.mask = Mask.new("guong")
	run2.add_unit(v)
	shop2.sell(v)
	_check(run2.mask_inventory.size() == 6, "kho đầy thì mặt nạ mất khi bán quân")
	# gộp: giữ mặt nạ tốt nhất, còn lại về kho
	var run3 := RunState.new(_rules, 10)
	var a := _unit()
	var b := _unit()
	var c := _unit()
	a.mask = Mask.new("nu_cuoi", Mask.Quality.NORMAL)
	b.mask = Mask.new("guong", Mask.Quality.RARE)
	c.mask = Mask.new("trang", Mask.Quality.NORMAL)
	var best := b.mask
	for x in [a, b, c]:
		run3.add_unit(x)
	var merged := UnitMerge.merge(run3, "ke_toan_vien", 1)
	_check(merged != null and merged.mask == best, "quân gộp giữ mặt nạ chất lượng cao nhất")
	_check(run3.mask_inventory.size() == 2, "hai mặt nạ còn lại về kho")
	# bằng chất lượng: lấy quân đứng trước
	var run4 := RunState.new(_rules, 11)
	var p := _unit()
	var q := _unit()
	var r := _unit()
	p.mask = Mask.new("nu_cuoi")
	q.mask = Mask.new("guong")
	var first := p.mask
	for x in [p, q, r]:
		run4.add_unit(x)
	var merged2 := UnitMerge.merge(run4, "ke_toan_vien", 1)
	_check(merged2.mask == first, "bằng chất lượng: lấy mặt nạ quân đứng trước")
	run.release()
	run2.release()
	run3.release()
	run4.release()


func _ints(a: Array) -> Array:
	var out: Array = []
	for x in a:
		out.append(int(x))
	return out
