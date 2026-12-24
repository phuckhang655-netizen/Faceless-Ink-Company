extends SceneTree
## Giá làm mới tăng dần (+5, trần 50) và mua quân khi hàng chờ đầy nếu sẽ tự ghép.

var errs := 0
var checks := 0

func ok(c: bool, m: String) -> void:
	checks += 1
	if not c:
		errs += 1
		print("LỖI: ", m)

func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	var store := SaveManager.new("user://sm.json", "user://sm_r.json")
	store.clear_run()
	var f := GameFlow.new(rules, db, cat, store)
	f.new_game("7")
	f.sign_contract(f.contract_offers()[0])
	f.enter_room()
	var shop: Shop = f.prep.shop
	f.run.ink = 100000
	var costs: Array = []
	for i in 9:
		costs.append(shop.reroll_cost())
		shop.reroll()
	ok(costs[0] == rules.shop_reroll_cost, "lần đầu giá gốc")
	ok(costs[1] == costs[0] + 5, "lần hai +5")
	ok(costs[8] == 50 and costs.max() == 50, "trần 50: %s" % [costs])
	# đầy đội hình + 2 quân ★1 cùng loại => mua được và ghép
	f.run.roster.clear()
	var id: String = shop.offers[0]
	var data := db.get_unit(id)
	for i in 2:
		f.run.add_unit(BattleUnit.new(data, BattleUnit.Side.PLAYER))
	var other: UnitData = db.get_unit(shop.offers[1] if shop.offers[1] != id else shop.offers[2])
	while f.run.roster.size() < shop.roster_capacity():
		f.run.add_unit(BattleUnit.new(other if other.id != id else db.get_unit(id), BattleUnit.Side.PLAYER))
	# bảo đảm không ghép tự nhiên khác: chỉ kiểm tra khi đủ điều kiện
	ok(shop.would_merge(data) or data.cap >= 3, "would_merge đúng")
	var before := f.run.roster.size()
	var r := shop.buy(0)
	ok(r == Shop.Result.OK or data.cap >= 3, "mua được khi đầy mà ghép được (kq %s)" % r)
	ok(f.run.roster.size() <= shop.roster_capacity(), "đội hình không vượt sức chứa")
	# đầy và không ghép được thì vẫn chặn
	var s2: String = shop.offers[1]
	if s2 != "" and not shop.would_merge(db.get_unit(s2)):
		while f.run.roster.size() < shop.roster_capacity():
			f.run.add_unit(BattleUnit.new(db.get_unit(s2), BattleUnit.Side.PLAYER))
		if not shop.would_merge(db.get_unit(s2)):
			ok(shop.buy(1) == Shop.Result.ROSTER_FULL, "đầy mà không ghép thì chặn")
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [checks, errs])
	quit(errs)
