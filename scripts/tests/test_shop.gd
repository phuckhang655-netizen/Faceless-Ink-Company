extends SceneTree
## Kiểm tra việc 2.6 (cửa hàng), chạy không cần màn hình:
##   godot --headless --script res://scripts/tests/test_shop.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules


func _init() -> void:
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_test_offers()
	_test_buy()
	_test_capacity()
	_test_sell()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _test_offers() -> void:
	var run := RunState.new(_rules, 8)
	var shop := Shop.new(run, _db, 2)
	_check(shop.offers.size() == 5, "bày 5 ô")
	for id: String in shop.offers:
		_check(_db.get_unit(id).cap <= 2, "%s là cấp 1 hoặc 2, không bán cấp 3" % id)
	var again := Shop.new(RunState.new(_rules, 8), _db, 2)
	_check(again.offers == shop.offers, "cùng hạt giống, cùng phòng thì cùng hàng")
	var seen: Dictionary = {}
	for s in 60:
		for id: String in Shop.new(RunState.new(_rules, s), _db, 2).offers:
			seen[id] = true
	_check(seen.size() == 8, "qua nhiều hạt giống đủ cả 8 quân xuất hiện (được %d)" % seen.size())
	_check(shop.price(-1) == -1 and shop.price(9) == -1, "giá ô ngoài phạm vi là -1")
	_check(shop.price(0) == _db.get_unit(shop.offers[0]).gia, "giá bằng giá gốc")


func _test_buy() -> void:
	var run := RunState.new(_rules, 1)
	var shop := Shop.new(run, _db, 0)
	var id: String = shop.offers[0]
	var cost := shop.price(0)
	_check(shop.buy(-1) == Shop.Result.INVALID_SLOT and shop.buy(5) == Shop.Result.INVALID_SLOT, "ô sai bị từ chối")
	_check(shop.buy(0) == Shop.Result.OK, "đủ mực thì mua được")
	_check(run.ink == 150 - cost and run.roster.size() == 1, "trừ mực và thêm quân")
	_check(run.roster[0].data.id == id and run.roster[0].side == BattleUnit.Side.PLAYER, "quân mua đúng loại, phe người chơi")
	_check(shop.offers[0] == "" and shop.price(0) == -1, "ô đã mua hết hàng")
	_check(shop.buy(0) == Shop.Result.SOLD_OUT and run.roster.size() == 1, "mua lại ô trống bị từ chối")
	var poor := RunState.new(_rules, 1)
	poor.spend_ink(poor.ink - 5)
	var s2 := Shop.new(poor, _db, 0)
	_check(s2.buy(0) == Shop.Result.NOT_ENOUGH_INK and poor.ink == 5 and poor.roster.is_empty(), "thiếu mực thì không mua, không trừ")
	var exact := RunState.new(_rules, 1)
	var s3 := Shop.new(exact, _db, 0)
	exact.spend_ink(exact.ink - s3.price(0))
	_check(s3.buy(0) == Shop.Result.OK and exact.ink == 0, "đúng bằng số mực vẫn mua được")
	run.release()
	exact.release()


func _test_capacity() -> void:
	var run := RunState.new(_rules, 3)
	run.add_ink(10000)
	_check(Shop.new(run, _db, 0).roster_capacity() == 4 + 5, "ải 1: 4 ô + 5 ghế dự bị = 9")
	var ids: Array = _db.ids()
	var bought := 0
	var last := -1
	# mỗi loại tối đa 2 quân để việc gộp quân (3 quân thành 1) không làm đội hình co lại
	for i in 12:
		var shop := Shop.new(run, _db, i)
		shop.offers = [ids[i % 8]]
		last = shop.buy(0)
		if last != Shop.Result.OK:
			break
		bought += 1
	_check(bought == 9 and run.roster.size() == 9, "mua được đúng 9 quân (được %d)" % bought)
	_check(last == Shop.Result.ROSTER_FULL, "đầy đội hình thì báo ROSTER_FULL")
	var ink := run.ink
	var shop2 := Shop.new(run, _db, 9)
	var full_slot := -1
	for i in shop2.offers.size():
		if shop2.offers[i] != "" and not shop2.would_merge(_db.get_unit(shop2.offers[i])):
			full_slot = i
			break
	if full_slot >= 0:
		_check(shop2.buy(full_slot) == Shop.Result.ROSTER_FULL and run.ink == ink, "đầy thì không trừ mực")
	run.advance_room()
	for i in 4:
		run.advance_room()  # sang ải 2
	_check(Shop.new(run, _db, 9).roster_capacity() == 10, "ải 2 có sức chứa 10")
	run.extra_field_slots = 2
	_check(Shop.new(run, _db, 9).roster_capacity() == 12, "hợp đồng quỷ thêm ô thì sức chứa tăng")
	run.release()


func _test_sell() -> void:
	var run := RunState.new(_rules, 5)
	var shop := Shop.new(run, _db, 0)
	var u := BattleUnit.new(_db.get_unit("luat_su"), BattleUnit.Side.PLAYER)
	run.add_unit(u)
	_check(shop.sell_value(u) == 56, "bán Luật sư (80) được 56")
	_check(shop.sell(u) == Shop.Result.OK and run.ink == 150 + 56 and run.roster.is_empty(), "bán xong có mực, hết quân")
	_check(shop.sell(u) == Shop.Result.NOT_OWNED and run.ink == 206, "bán lại quân đã bán bị từ chối")
	_check(shop.sell(null) == Shop.Result.NOT_OWNED, "bán null bị từ chối")
	var stranger := BattleUnit.new(_db.get_unit("ke_toan_vien"), BattleUnit.Side.PLAYER)
	_check(shop.sell(stranger) == Shop.Result.NOT_OWNED and run.ink == 206, "quân ngoài đội hình không bán được")
	var t3 := BattleUnit.new(_db.get_unit("ke_toan_truong"), BattleUnit.Side.PLAYER)
	run.add_unit(t3)
	_check(shop.sell(t3) == Shop.Result.NOT_SELLABLE and run.roster.has(t3) and run.ink == 206, "quân cấp 3 không bán được")
	run.remove_unit(t3)
	var a := BattleUnit.new(_db.get_unit("ke_toan_vien"), BattleUnit.Side.PLAYER)  # 25 -> 17.5 -> 18
	run.add_unit(a)
	_check(shop.sell_value(a) == 18, "làm tròn 17.5 thành 18")
	a.ink_value = 100
	_check(shop.sell_value(a) == 70, "bán theo vốn ink_value (100 -> 70)")
	# mua rồi bán luôn luôn lỗ 30%
	var r2 := RunState.new(_rules, 6)
	var s2 := Shop.new(r2, _db, 1)
	var price := s2.price(0)
	s2.buy(0)
	s2.sell(r2.roster[0])
	_check(r2.ink == 150 - price + roundi(price * 0.7), "mua rồi bán lại lỗ 30%")
	run.release()
	r2.release()
