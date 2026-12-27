extends SceneTree
## Kiểm tra việc 3.8 đến 3.10 (phần thưởng, Chợ đen, RoomDirector), chạy:
##   godot --headless --script res://scripts/tests/test_rewards.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _config: BattleConfig
var _cat: MaskCatalog
var _table: SynergyTable


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	_cat = MaskCatalog.load_from_file()
	_table = SynergyTable.load_from_file()
	_test_reward_kinds()
	_test_fallbacks()
	_test_claim_blueprint()
	_test_claim_tier3()
	_test_tier3_rules()
	_test_through_flow()
	_test_market()
	_test_director()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _spec(type: int, stage: int = 1, index: int = 3) -> RoomSpec:
	var s := RoomSpec.new()
	s.type = type
	s.stage = stage
	s.index = index
	return s


func _test_reward_kinds() -> void:
	var run := _rs(1)
	_check(RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.BATTLE)).kind == RoomRewards.Kind.NONE, "trận thường không có thưởng")
	_check(RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.BOSS, 5)).kind == RoomRewards.Kind.NONE, "boss ải 5 không có thưởng")
	var boss := RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.BOSS, 2))
	_check(boss.kind == RoomRewards.Kind.BLUEPRINT and boss.options.size() == 3, "boss ải 2: chọn 1 trong 3 bản vẽ")
	var bp := 0
	var t3 := 0
	var n := 600
	for i in n:
		var r := _rs(500 + i)
		var rw := RoomRewards.generate(r, _cat, _db, _spec(RoomSpec.Type.ELITE, 2, 7))
		if rw.kind == RoomRewards.Kind.BLUEPRINT:
			bp += 1
			_check(rw.options.size() == 3, "3 bản vẽ")
		elif rw.kind == RoomRewards.Kind.TIER3:
			t3 += 1
			_check(rw.options.size() == 3, "3 quân cấp 3 (có 4 quân, chọn 3)")
	_check(absf(bp / float(n) - 0.7) < 0.06 and bp + t3 == n, "Elite: ~70%% bản vẽ, ~30%% quân cấp 3 (%d/%d)" % [bp, n])
	var a := RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.ELITE, 2, 7))
	var b := RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.ELITE, 2, 7))
	_check(a.kind == b.kind and a.options == b.options, "cố định theo seed phòng")


func _test_fallbacks() -> void:
	var run := _rs(2)
	for id: String in _cat.ids():
		MaskWorkshop.take_blueprint(run, _cat, id)
	var boss := RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.BOSS, 1))
	_check(boss.kind == RoomRewards.Kind.INK and boss.ink == 80, "hết bản vẽ thì nhận 80 mực")
	var ink := run.ink
	_check(RoomRewards.claim(run, _cat, _db, boss) == RoomRewards.Result.OK and run.ink == ink + 80, "nhận 80 mực")
	_check(RoomRewards.claim(run, _cat, _db, boss) == RoomRewards.Result.INVALID, "nhận lần hai bị từ chối")
	# còn 2 bản vẽ thì hiện 2
	var r2 := _rs(2)
	for id: String in _cat.ids().slice(0, 10):
		MaskWorkshop.take_blueprint(r2, _cat, id)
	var rw := RoomRewards.generate(r2, _cat, _db, _spec(RoomSpec.Type.BOSS, 1))
	_check(rw.options.size() == 2, "còn 2 bản vẽ thì hiện 2")
	# hết quân cấp 3 thì chuyển sang bản vẽ
	var r3 := _rs(2)
	for u: UnitData in _db.by_tier(3):
		r3.tier3_received.append(u.id)
	var fallback_bp := 0
	for i in 40:
		var r := _rs(900 + i)
		for u: UnitData in _db.by_tier(3):
			r.tier3_received.append(u.id)
		var x := RoomRewards.generate(r, _cat, _db, _spec(RoomSpec.Type.ELITE, 2, 5))
		_check(x.kind == RoomRewards.Kind.BLUEPRINT, "hết quân cấp 3 thì thay bằng bản vẽ")
		fallback_bp += 1
	# hết cả hai thì 80 mực
	for u: UnitData in _db.by_tier(3):
		r3.tier3_received.append(u.id)
	for id: String in _cat.ids():
		MaskWorkshop.take_blueprint(r3, _cat, id)
	_check(RoomRewards.generate(r3, _cat, _db, _spec(RoomSpec.Type.ELITE, 2, 5)).kind == RoomRewards.Kind.INK, "hết cả hai thì 80 mực")


func _test_claim_blueprint() -> void:
	var run := _rs(3)
	var rw := RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.BOSS, 1))
	_check(RoomRewards.claim(run, _cat, _db, rw, "khong_co") == RoomRewards.Result.INVALID and not rw.claimed, "chọn ngoài danh sách bị từ chối")
	var pick: String = rw.options[1]
	_check(RoomRewards.claim(run, _cat, _db, rw, pick) == RoomRewards.Result.OK and run.blueprint_wear.has(pick), "nhận bản vẽ đã chọn")
	_check(rw.claimed, "đánh dấu đã nhận")
	var rw2 := RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.BOSS, 1, 8))
	RoomRewards.decline(rw2)
	_check(rw2.claimed and run.blueprint_wear.size() == 1, "từ chối thì không nhận gì")


func _test_claim_tier3() -> void:
	var run := _rs(4)
	var rw: RoomRewards.Reward = null
	for i in 100:
		var spec := _spec(RoomSpec.Type.ELITE, 2, i)
		rw = RoomRewards.generate(run, _cat, _db, spec)
		if rw.kind == RoomRewards.Kind.TIER3:
			break
	_check(rw.kind == RoomRewards.Kind.TIER3, "thiết lập: tìm được thưởng quân cấp 3")
	var pick: String = rw.options[0]
	# đội đầy
	for i in 9:
		run.add_unit(BattleUnit.new(_db.get_unit("luat_su" if i % 2 == 0 else "thu_quy"), BattleUnit.Side.PLAYER))
	_check(RoomRewards.claim(run, _cat, _db, rw, pick) == RoomRewards.Result.NEEDS_SPACE and not rw.claimed and run.roster.size() == 9, "băng ghế đầy: cần chỗ, chưa nhận")
	run.remove_unit(run.roster[0])
	_check(RoomRewards.claim(run, _cat, _db, rw, pick) == RoomRewards.Result.OK, "có chỗ thì nhận")
	_check(run.tier3_received.has(pick) and run.roster.back().data.id == pick and run.roster.back().ink_value == _db.get_unit(pick).gia, "quân cấp 3 vào đội với vốn mực bằng giá")
	var rw2: RoomRewards.Reward = null
	for i in 100:
		rw2 = RoomRewards.generate(run, _cat, _db, _spec(RoomSpec.Type.ELITE, 2, i))
		if rw2.kind == RoomRewards.Kind.TIER3:
			break
	_check(rw2.kind != RoomRewards.Kind.TIER3 or not rw2.options.has(pick), "quân đã nhận không được đề nghị lại")


func _test_tier3_rules() -> void:
	var run := _rs(5)
	for i in 3:
		run.add_unit(BattleUnit.new(_db.get_unit("ke_toan_truong"), BattleUnit.Side.PLAYER))
	_check(UnitMerge.find_group(run).is_empty(), "quân cấp 3 không hợp nhất")
	_check(UnitMerge.merge(run, "ke_toan_truong", 1) == null, "merge quân cấp 3 trả null")
	var shop := Shop.new(run, _db, 0)
	_check(shop.sell(run.roster[0]) == Shop.Result.NOT_SELLABLE, "quân cấp 3 không bán lại")


func _test_through_flow() -> void:
	var plan := RunPlan.generate(_rules, 2024)
	var elite: RoomSpec = null
	for r: RoomSpec in plan.rooms:
		if r.type == RoomSpec.Type.ELITE:
			elite = r
			break
	var run := _rs(11)
	var strong := BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 6.0)
	run.add_unit(strong)
	var dir := RoomDirector.new(run, _db, _cat, _config, _table)
	var flow: RoomFlow = dir.open(elite)
	flow.set_field([strong])
	flow.start_battle([BattleUnit.new(_db.get_unit("thu_ky_phap_che"), BattleUnit.Side.ENEMY)])
	flow.run_battle_to_end()
	flow.settle()
	_check(flow.player_won() and flow.reward != null and flow.reward.kind != RoomRewards.Kind.NONE, "thắng Elite qua RoomDirector có phần thưởng")
	flow.release()
	# thua thì không có thưởng
	var run2 := _rs(11)
	var weak := BattleUnit.new(_db.get_unit("thu_ky_phap_che"), BattleUnit.Side.PLAYER, 0.05)
	run2.add_unit(weak)
	var f2: RoomFlow = RoomDirector.new(run2, _db, _cat, _config, _table).open(elite)
	f2.set_field([weak])
	f2.start_battle([BattleUnit.new(_db.get_unit("luat_su"), BattleUnit.Side.ENEMY, 3.0)])
	f2.run_battle_to_end()
	f2.settle()
	_check(not f2.player_won() and f2.reward == null, "thua thì không có phần thưởng")
	f2.release()


func _test_market() -> void:
	var run := _rs(6)
	run.ink = 1000
	var m := BlackMarket.new(run, _db, _cat, 2)
	m.shopkeeper = "sau_cong_bang"   # người bán có test riêng
	_check(m.slots.size() == 5, "5 ô hàng")
	var kinds := m.slots.map(func(s): return s["kind"])
	_check(kinds == [0, 0, 0, 1, 2], "3 quân, 1 bản vẽ, 1 ống tiêm")
	var u0: UnitData = _db.get_unit(m.slots[0]["id"])
	_check(m.price(0) == roundi(u0.gia * 0.7), "quân giảm 30%%")
	_check(m.price(3) == 150 and m.price(4) == 120, "bản vẽ 150, ống tiêm 120")
	var again := BlackMarket.new(run, _db, _cat, 2)
	again.shopkeeper = "sau_cong_bang"   # người bán có test riêng
	_check(again.slots[0]["id"] == m.slots[0]["id"] and again.slots[3]["id"] == m.slots[3]["id"], "cố định theo seed phòng")
	_check(m.buy(0) == BlackMarket.Result.OK and run.roster.size() == 1 and run.ink == 1000 - m.price(0), "mua quân")
	_check(m.buy(0) == BlackMarket.Result.SOLD_OUT, "mỗi ô mua một lần")
	_check(m.buy(3) == BlackMarket.Result.OK and run.blueprints_collected.size() == 1, "mua bản vẽ")
	_check(m.buy(4) == BlackMarket.Result.OK and run.syringes == 1 and run.syringes_gained_this_stage == 0, "mua ống tiêm, không tính vào giới hạn ải")
	var m2 := BlackMarket.new(run, _db, _cat, 3)
	m2.shopkeeper = "sau_cong_bang"   # người bán có test riêng
	run.syringes = 2
	_check(m2.buy(4) == BlackMarket.Result.UNAVAILABLE and run.syringes == 2, "đã giữ 2 ống thì không mua")
	_check(m.buy(9) == BlackMarket.Result.INVALID_SLOT, "ô lạ")
	var poor := _rs(6)
	poor.ink = 10
	var m3 := BlackMarket.new(poor, _db, _cat, 2)
	m3.shopkeeper = "sau_cong_bang"   # người bán có test riêng
	_check(m3.buy(3) == BlackMarket.Result.NOT_ENOUGH_INK and poor.ink == 10 and not m3.slots[3]["sold"], "thiếu mực: không đổi gì")
	var full := _rs(6)
	full.ink = 1000
	for i in 9:
		full.add_unit(BattleUnit.new(_db.get_unit("luat_su" if i % 2 == 0 else "thu_quy"), BattleUnit.Side.PLAYER))
	var m4 := BlackMarket.new(full, _db, _cat, 2)
	m4.shopkeeper = "sau_cong_bang"   # người bán có test riêng
	_check(m4.buy(0) == BlackMarket.Result.ROSTER_FULL and full.ink == 1000, "đội đầy thì không mua quân")
	# hết bản vẽ
	var none := _rs(6)
	for id: String in _cat.ids():
		MaskWorkshop.take_blueprint(none, _cat, id)
	var m5 := BlackMarket.new(none, _db, _cat, 2)
	m5.shopkeeper = "sau_cong_bang"   # người bán có test riêng
	_check(m5.buy(3) == BlackMarket.Result.SOLD_OUT, "hết bản vẽ thì ô bản vẽ trống")
	# Bảo hiểm rủi ro
	var ins := _rs(6)
	ContractManager.sign(ins, "bao_hiem")
	var m6 := BlackMarket.new(ins, _db, _cat, 2)
	m6.shopkeeper = "sau_cong_bang"   # người bán có test riêng
	var base: int = _db.get_unit(m6.slots[0]["id"]).gia
	_check(m6.price(0) == roundi(base * 1.2 * 0.7), "Bảo hiểm rủi ro cũng áp vào Chợ đen")


func _test_director() -> void:
	var run := _rs(7)
	var dir := RoomDirector.new(run, _db, _cat, _config, _table)
	var want := {
		RoomSpec.Type.WATER_MACHINE: "WaterMachine", RoomSpec.Type.EVENT: "EventRoom",
		RoomSpec.Type.SPECIAL_SHOP: "BlackMarket", RoomSpec.Type.REST: "RestRoom",
		RoomSpec.Type.BATTLE: "RoomFlow", RoomSpec.Type.ELITE: "RoomFlow", RoomSpec.Type.BOSS: "RoomFlow",
	}
	for type in want:
		var spec := _spec(type, 1, 4)
		var h: Object = dir.open(spec)
		_check(h != null and h.get_script().get_global_name() == want[type], "loại phòng %d mở đúng bộ xử lý %s" % [type, want[type]])
		if h is RoomFlow:
			h.release()


## Ván đã có đủ di vật để các kiểm tra bản vẽ và quân cấp 3 không bị di vật chen vào (di vật có test riêng).
func _rs(seed: int) -> RunState:
	var r := RunState.new(_rules, seed)
	r.relics = Relic.ids()
	return r
