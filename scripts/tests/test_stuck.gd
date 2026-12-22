extends SceneTree
## Kiểm tra làm mới cửa hàng và kết thúc ván khi hết quân mà không đủ mực mua thêm.

var _failures := 0
var _checks := 0


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	var store := SaveManager.new("user://st.json", "user://st_r.json")
	store.clear_run()
	var f := GameFlow.new(rules, db, cat, store)
	f.new_game("5")
	f.sign_contract(f.contract_offers()[0])
	f.enter_room()
	var shop: Shop = f.prep.shop
	var before := shop.offers.duplicate()
	var ink := f.run.ink
	f.prep.reroll()
	_expect(f.run.ink == ink - rules.shop_reroll_cost, "làm mới trừ mực")
	_expect(shop.offers.size() == rules.shop_offer_size and shop.rerolls == 1, "làm mới ra hàng mới")
	var again := Shop.new(f.run, db, f.current_spec.index)
	_expect(again.offers == before, "mở lại phòng vẫn ra hàng gốc")
	f.run.ink = 1
	f.prep.reroll()
	_expect(shop.rerolls == 1 and f.run.ink == 1, "thiếu mực thì không làm mới")
	# hết quân và hết mực: ván kết thúc
	var spec := f.current_spec
	var min_price := Endings.cheapest_unit_price(f.run, db)
	_expect(min_price > 1, "có giá quân rẻ nhất")
	f.run.roster.clear()
	f.run.ink = min_price - 1
	var o := Endings.check(f.run, spec, false, min_price)
	_expect(o != null and o.ending == Endings.Ending.ROBBERY, "hết quân hết mực thì kết thúc ván")
	f.run.ink = min_price
	f.run.ending = -1
	_expect(Endings.check(f.run, spec, false, min_price) == null, "đủ mực mua quân thì ván tiếp tục")
	store.clear_run()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)
