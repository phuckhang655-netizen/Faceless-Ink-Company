extends SceneTree
## Kiểm tra người bán hàng ở chợ đen, chạy: godot --headless --script res://scripts/tests/test_shopkeeper.gd

var _failures := 0
var _checks := 0


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _init() -> void:
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	var seen := {}
	for seed in 60:
		var run := RunState.new(rules, seed)
		var a := BlackMarket.new(run, db, cat, 2)
		var b := BlackMarket.new(run, db, cat, 2)
		seen[a.shopkeeper] = true
		_expect(a.shopkeeper == b.shopkeeper and BlackMarket.KEEPERS.has(a.shopkeeper), "cùng phòng cùng người bán")
		# hàng hóa không phụ thuộc người bán (luồng ngẫu nhiên riêng)
		var ids_a: Array = []
		var ids_b: Array = []
		for s: Dictionary in a.slots:
			ids_a.append(s["id"])
		b.shopkeeper = "sau_cong_bang"
		for s: Dictionary in b.slots:
			ids_b.append(s["id"])
		_expect(ids_a == ids_b, "hàng hóa không đổi")
	_expect(seen.size() == 4, "đủ 4 người bán (%d)" % seen.size())
	var run := RunState.new(rules, 1)
	var m := BlackMarket.new(run, db, cat, 2)
	m.shopkeeper = "sau_cong_bang"
	var u0 := m.price(0)
	var bp := m.price(3)
	var sy := m.price(4)
	m.shopkeeper = "ba_re_tien"
	_expect(m.price(0) == roundi(u0 * 0.85) or absi(m.price(0) - int(u0 * 0.85)) <= 1, "Ba Rẻ Tiền: quân rẻ hơn")
	_expect(m.price(3) == roundi(bp * 1.3) and m.price(4) == sy, "Ba Rẻ Tiền: bản vẽ đắt hơn")
	m.shopkeeper = "hai_ban_ve"
	_expect(m.price(3) == roundi(bp * 0.6) and m.price(0) >= u0, "Hai Bản Vẽ: bản vẽ rẻ, quân đắt")
	m.shopkeeper = "tam_bac_si"
	_expect(m.price(4) == roundi(sy * 0.6) and m.price(3) == roundi(bp * 1.2), "Tám Bác Sĩ: ống tiêm rẻ")
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
