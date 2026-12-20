extends SceneTree
## Kiểm tra việc 3.6 (hợp đồng quỷ), chạy:
##   godot --headless --script res://scripts/tests/test_contracts.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _config: BattleConfig
var _cat: MaskCatalog
var _plan: RunPlan


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	_cat = MaskCatalog.load_from_file()
	_plan = RunPlan.generate(_rules, 2024)
	_test_draw()
	_test_sign_basics()
	_test_instant_rewards()
	_test_expiry()
	_test_expansion()
	_test_staffing_limit()
	_test_shop_prices()
	_test_wage_and_recovery()
	_test_insurance()
	_test_battle_effects()
	_test_boss_expiry_flow()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func _unit(id: String, side: int = BattleUnit.Side.PLAYER, power: float = 1.0) -> BattleUnit:
	return BattleUnit.new(_db.get_unit(id), side, power)


func _won_flow(run: RunState, spec: RoomSpec) -> RoomFlow:
	var strong := BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 5.0)
	run.add_unit(strong)
	var flow := RoomFlow.new(run, spec, _config)
	flow.set_field([strong])
	flow.start_battle([_unit("thu_ky_phap_che", BattleUnit.Side.ENEMY)])
	flow.run_battle_to_end()
	return flow


func _room(type: int) -> RoomSpec:
	for r: RoomSpec in _plan.rooms:
		if r.type == type:
			return r
	return null


func _test_draw() -> void:
	var run := RunState.new(_rules, 1)
	var o := ContractManager.draw_offers(run)
	_check(o.size() == 3 and o[0] != o[1] and o[1] != o[2] and o[0] != o[2], "rút 3 hợp đồng khác nhau")
	_check(ContractManager.draw_offers(run) == o, "cùng ván cùng ải cho cùng bộ hợp đồng")
	for id: String in o:
		_check(ContractManager.ids().has(id), "hợp đồng rút ra hợp lệ: " + id)
	# không rút lại hợp đồng đã ký
	run.signed_contracts = ["thu_viec", "tang_ca", "bao_hiem", "bao_mat", "hoa_hong", "mat_mat"]
	var o2 := ContractManager.draw_offers(run, 4)
	var all_new := true
	for id: String in o2:
		all_new = all_new and not run.signed_contracts.has(id)
	_check(o2.size() == 3 and all_new, "không rút lại hợp đồng đã ký khi còn đủ hợp đồng mới")
	run.signed_contracts = ContractManager.ids().slice(0, 8)
	var o3 := ContractManager.draw_offers(run, 5)
	_check(o3.size() == 3 and o3[0] != o3[1] and o3[1] != o3[2] and o3[0] != o3[2], "hết hợp đồng mới thì cho phép lặp nhưng vẫn 3 cái khác nhau")
	_check(ContractManager.ids().size() == 9, "có 9 hợp đồng")
	_check(ContractManager.display_name("tang_ca") == "Tăng ca", "tên hợp đồng đọc từ data")


func _test_sign_basics() -> void:
	var run := RunState.new(_rules, 2)
	_check(ContractManager.sign(run, "khong_co") == ContractManager.Result.INVALID, "hợp đồng lạ bị từ chối")
	_check(ContractManager.sign(run, "tang_ca") == ContractManager.Result.OK and run.contract_id == "tang_ca", "ký được")
	_check(ContractManager.sign(run, "thu_viec") == ContractManager.Result.ALREADY_SIGNED and run.ink == 150, "mỗi ải chỉ ký 1 hợp đồng")
	_check(run.signed_contracts == ["tang_ca"], "ghi vào danh sách đã ký")
	_check(ContractManager.expire(run).is_empty() and run.contract_id == "", "hết hiệu lực thì xóa hợp đồng")


func _test_instant_rewards() -> void:
	var run := RunState.new(_rules, 3)
	ContractManager.sign(run, "thu_viec")
	_check(run.ink == 350, "Thử việc: +200 mực")
	var r2 := RunState.new(_rules, 3)
	ContractManager.sign(r2, "vay_nong")
	_check(r2.ink == 450, "Khoản vay nóng: +300 mực")
	var r3 := RunState.new(_rules, 3)
	ContractManager.sign(r3, "hoa_hong", _cat)
	_check(r3.blueprints_collected.size() == 1 and r3.craft_extra_cost == 30, "Phí hoa hồng: nhận 1 bản vẽ, chế tốn thêm 30")
	r3.ink = 500
	MaskWorkshop.craft(r3, r3.blueprints_collected[0])
	_check(r3.ink == 420, "chế mặt nạ tốn 80 khi có Phí hoa hồng")
	var r4 := RunState.new(_rules, 3)
	ContractManager.sign(r4, "mat_mat")
	r4.ink = 500
	MaskWorkshop.take_blueprint(r4, _cat, "trang")
	MaskWorkshop.craft(r4, "trang")
	_check(r4.blueprint_wear["trang"] == 0, "Giao kèo mất mặt: bản vẽ không mòn")
	var r5 := RunState.new(_rules, 3)
	ContractManager.sign(r5, "bao_mat")
	_check(r5.syringe_banned, "Thỏa thuận bảo mật: cấm ống tiêm")


func _test_expiry() -> void:
	var run := RunState.new(_rules, 4)
	ContractManager.sign(run, "bao_mat")
	ContractManager.expire(run)
	_check(not run.syringe_banned, "hết hợp đồng thì được dùng ống lại")
	var r2 := RunState.new(_rules, 4)
	ContractManager.sign(r2, "hoa_hong", _cat)
	ContractManager.expire(r2)
	_check(r2.craft_extra_cost == 0, "hết Phí hoa hồng: giá chế về 50")
	var r3 := RunState.new(_rules, 4)
	ContractManager.sign(r3, "mat_mat")
	ContractManager.expire(r3)
	_check(not r3.craft_no_wear, "hết Giao kèo mất mặt: bản vẽ mòn lại")
	# vay nóng: đủ tiền
	var r4 := RunState.new(_rules, 4)
	ContractManager.sign(r4, "vay_nong")
	r4.ink = 600
	var n := ContractManager.expire(r4)
	_check(r4.ink == 150 and r4.hp == 100 and n[0]["type"] == "repaid", "Khoản vay nóng: đủ mực thì trả 450")
	# vay nóng: thiếu tiền
	var r5 := RunState.new(_rules, 4)
	ContractManager.sign(r5, "vay_nong")
	r5.ink = 100
	var n5 := ContractManager.expire(r5)
	_check(r5.ink == 0 and r5.hp == 80 and n5[0]["type"] == "defaulted", "Khoản vay nóng: thiếu thì trả hết số mực và mất 20 máu")


func _test_expansion() -> void:
	var run := RunState.new(_rules, 5)
	run.stage = 2
	run.ink = 500
	_check(ContractManager.expansion_price(run) == 160 and ContractManager.expansion_keep_price(run) == 80, "ải 2: ký 160, giữ 80")
	_check(run.field_slots() == 5, "ải 2 có 5 ô")
	_check(ContractManager.sign(run, "mo_rong") == ContractManager.Result.OK and run.ink == 340, "ký Mở rộng biên chế trả 160")
	_check(run.field_slots() == 6 and run.expansion_slots == 1, "thêm 1 ô")
	ContractManager.expire(run)
	_check(run.field_slots() == 6, "hết hợp đồng mà ô mở rộng vẫn còn tới khi đầu ải sau")
	# sang ải 3, giữ ô
	run.stage = 3
	run.ink = 200
	_check(ContractManager.expansion_keep_price(run) == 120, "ải 3: giữ ô tốn 120")
	_check(ContractManager.maintain_expansion(run, 1) == 1 and run.ink == 80 and run.expansion_slots == 1, "trả 120 để giữ ô")
	run.stage = 4
	run.ink = 100  # giữ ô ải 4 tốn 160
	_check(ContractManager.maintain_expansion(run, 1) == 0 and run.expansion_slots == 0 and run.ink == 100, "không đủ mực thì mất ô")
	run.expansion_slots = 1
	_check(ContractManager.maintain_expansion(run, 0) == 0 and run.expansion_slots == 0, "chọn không giữ thì mất ô")
	# thiếu mực để ký
	var r2 := RunState.new(_rules, 5)
	r2.stage = 5
	r2.ink = 399
	_check(ContractManager.sign(r2, "mo_rong") == ContractManager.Result.NOT_ENOUGH_INK and r2.contract_id == "" and r2.signed_contracts.is_empty(), "thiếu mực không ký và không ghi nhận")


func _test_staffing_limit() -> void:
	var run := RunState.new(_rules, 6)
	run.stage = 5
	_check(run.field_slots() == 8, "ải 5 đã đủ 8 ô")
	var r2 := RunState.new(_rules, 6)
	r2.expansion_slots = 2
	ContractManager.refresh_slots(r2)
	_check(ContractManager.sign(r2, "nhan_su") == ContractManager.Result.SLOT_LIMIT and r2.contract_id == "", "đủ 2 ô thêm thì không ký Điều khoản nhân sự")
	_check(ContractManager.sign(r2, "mo_rong") == ContractManager.Result.SLOT_LIMIT, "đủ 2 ô thêm thì không ký Mở rộng")
	var r3 := RunState.new(_rules, 6)
	r3.expansion_slots = 1
	ContractManager.refresh_slots(r3)
	_check(ContractManager.sign(r3, "nhan_su") == ContractManager.Result.OK and r3.extra_field_slots == 2, "1 ô mở rộng + 1 ô nhân sự = 2")
	ContractManager.expire(r3)
	_check(r3.extra_field_slots == 1 and r3.temp_slots == 0, "hết Điều khoản nhân sự thì mất ô tạm, giữ ô mở rộng")


func _test_shop_prices() -> void:
	var run := RunState.new(_rules, 7)
	var shop := Shop.new(run, _db, 0)
	shop.offers = ["thu_ky_phap_che", "ke_toan_vien", "nhan_vien_marketing", "luat_su", ""]
	_check(shop.price(0) == 20 and shop.price(3) == 80, "giá gốc")
	ContractManager.sign(run, "bao_hiem")
	_check(shop.price(0) == 24 and shop.price(1) == 30 and shop.price(2) == 36 and shop.price(3) == 96, "Bảo hiểm rủi ro: giá mua +20%")
	run.ink = 100
	_check(shop.buy(0) == Shop.Result.OK and run.ink == 76, "mua trả giá mới")
	_check(shop.buy(3) == Shop.Result.NOT_ENOUGH_INK, "giá mới làm thiếu mực")


func _test_wage_and_recovery() -> void:
	var spec := _room(RoomSpec.Type.BATTLE)
	var base_wage := roundi(_rules.base_wage(spec.stage) * spec.wage_mult)
	var run := RunState.new(_rules, 8)
	var f := _won_flow(run, spec)
	f.settle()
	_check(f.report.wage == base_wage, "lương gốc")
	f.release()
	var r2 := RunState.new(_rules, 8)
	ContractManager.sign(r2, "tang_ca")
	var f2 := _won_flow(r2, spec)
	f2.settle()
	_check(f2.report.wage == roundi(_rules.base_wage(spec.stage) * 1.25 * spec.wage_mult), "Tăng ca: lương +25%")
	f2.release()
	var r3 := RunState.new(_rules, 8)
	ContractManager.sign(r3, "bao_mat")
	var f3 := _won_flow(r3, spec)
	f3.settle()
	_check(f3.report.recovery_ratio >= 0.25 and f3.report.recovery_ratio <= 0.35, "Thỏa thuận bảo mật: thu hồi 25-35%%")
	f3.release()
	# ống tiêm bị cấm
	var r4 := RunState.new(_rules, 8)
	r4.grant_syringe()
	ContractManager.sign(r4, "bao_mat")
	var f4 := _won_flow(r4, spec)
	_check(Syringe.use(f4) == Syringe.Result.BANNED, "Thỏa thuận bảo mật cấm dùng ống")
	f4.release()


func _test_insurance() -> void:
	var spec := _room(RoomSpec.Type.BATTLE)
	var run := RunState.new(_rules, 9)
	ContractManager.sign(run, "bao_hiem")
	var weak := _unit("thu_ky_phap_che", BattleUnit.Side.PLAYER, 0.05)
	var weak2 := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, 0.05)
	run.add_unit(weak)
	run.add_unit(weak2)
	var strong := BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 8.0)
	run.add_unit(strong)
	var flow := RoomFlow.new(run, spec, _config)
	flow.set_field([weak, weak2, strong])
	flow.start_battle([_unit("luat_su", BattleUnit.Side.ENEMY, 2.0), _unit("bao_ve_tuan_tra", BattleUnit.Side.ENEMY, 2.0)])
	flow.run_battle_to_end()
	flow.settle()
	var dead := flow.result.player_dead
	_check(dead.size() > 0, "thiết lập: có quân chết")
	var kept := true
	for u: BattleUnit in dead:
		kept = kept and run.roster.has(u) and u.injured
	_check(kept, "quân chết không bị xóa, đánh dấu bị thương")
	_check(flow.report.injured_ids.size() == dead.size(), "báo cáo ghi các quân bị thương")
	var victim: BattleUnit = dead[0]
	var shop := Shop.new(run, _db, 0)
	_check(shop.sell_value(victim) == roundi(victim.ink_value * 0.5), "bán quân bị thương được 50%% vốn")
	_check(not run.roster.is_empty() and not victim.alive, "quân bị thương hết máu, không ra trận")
	var flow2 := RoomFlow.new(run, spec, _config)
	_check(not flow2.set_field([victim]), "không đưa quân bị thương ra trận")
	var ink := run.ink
	var expect := shop.sell_value(victim)
	_check(shop.sell(victim) == Shop.Result.OK and run.ink == ink + expect and not run.roster.has(victim), "bán quân bị thương lấy 50%%")
	# gộp bỏ qua quân bị thương
	var r2 := RunState.new(_rules, 9)
	var a := _unit("ke_toan_vien")
	var b := _unit("ke_toan_vien")
	var c := _unit("ke_toan_vien")
	for x in [a, b, c]:
		r2.add_unit(x)
	c.injured = true
	_check(UnitMerge.find_group(r2).is_empty(), "quân bị thương không được gộp")
	# quân cấp 3 bị thương vẫn bán được
	var r3 := RunState.new(_rules, 9)
	var t3 := _unit("ke_toan_truong")
	r3.add_unit(t3)
	var s3 := Shop.new(r3, _db, 0)
	_check(s3.sell(t3) == Shop.Result.NOT_SELLABLE, "quân cấp 3 khỏe không bán được")
	t3.injured = true
	t3.hp = 0.0
	_check(s3.sell(t3) == Shop.Result.OK, "quân cấp 3 bị thương thì bán được")
	flow.release()
	run.release()
	flow2.release()


func _test_battle_effects() -> void:
	var spec := _room(RoomSpec.Type.BATTLE)
	# Thử việc: địch +10% máu
	var run := RunState.new(_rules, 10)
	ContractManager.sign(run, "thu_viec")
	var foe := _unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY)
	var base_hp := foe.max_hp
	var strong := BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 1.0)
	run.add_unit(strong)
	var flow := RoomFlow.new(run, spec, _config)
	flow.set_field([strong])
	flow.start_battle([foe])
	_check(_near(foe.max_hp, base_hp * 1.1) and _near(foe.hp, foe.max_hp), "Thử việc: địch +10%% máu")
	flow.run_battle_to_end()
	flow.release()
	# Tăng ca: hao máu 1%/3 giây, không giết
	# kiểm tra trực tiếp hook với quân máu thấp
	var r3 := RunState.new(_rules, 10)
	ContractManager.sign(r3, "tang_ca")
	var low := _unit("ke_toan_vien")
	low.hp = 1.0
	var high := _unit("luat_su")
	var ctx := BattleContext.new(_config, 1)
	var runner := BattleRunner.new(ctx, [low, high], [_unit("thu_ky_phap_che", BattleUnit.Side.ENEMY)])
	var hk := ContractEffects.new(r3)
	low.hp = 1.0
	var full := high.max_hp
	hk.on_step(runner, 3.0)
	_check(_near(low.hp, 1.0), "Tăng ca không giết quân (dừng ở 1 máu)")
	_check(_near(high.hp, full - full * 0.01), "Tăng ca: mất 1%% máu tối đa mỗi 3 giây")
	hk.on_step(runner, 2.0)
	_check(_near(high.hp, full * 0.99), "chưa đủ 3 giây thì chưa hao thêm")
	hk.on_step(runner, 1.0)
	_check(_near(high.hp, full * 0.98), "cộng dồn đủ 3 giây hao tiếp")
	ctx.release()
	# Giao kèo mất mặt: quân đeo mặt nạ nhận +25%
	var r4 := RunState.new(_rules, 10)
	ContractManager.sign(r4, "mat_mat")
	var masked := _unit("ke_toan_vien")
	masked.mask = Mask.new("nu_cuoi")
	var bare := _unit("luat_su")
	r4.add_unit(masked)
	r4.add_unit(bare)
	var f4 := RoomFlow.new(r4, spec, _config)
	f4.set_field([masked, bare])
	f4.start_battle([_unit("bao_ve_ca_dem", BattleUnit.Side.ENEMY)])
	_check(_near(masked.damage_taken_scale, 1.25) and _near(bare.damage_taken_scale, 1.0), "Giao kèo mất mặt: chỉ quân đeo mặt nạ nhận +25%%")
	f4.run_battle_to_end()
	_check(_near(masked.damage_taken_scale, 1.0), "hoàn lại sau trận")
	f4.release()
	r4.release()


func _test_boss_expiry_flow() -> void:
	var boss := _room(RoomSpec.Type.BOSS)
	var run := RunState.new(_rules, 11)
	ContractManager.sign(run, "vay_nong")
	run.ink = 10
	var strong := BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 5.0)
	run.add_unit(strong)
	var flow := RoomFlow.new(run, boss, _config)
	flow.set_field([strong])
	flow.start_battle([_unit("thu_ky_phap_che", BattleUnit.Side.ENEMY)])
	flow.run_battle_to_end()
	flow.settle()
	_check(run.contract_id == "", "kết toán xong boss thì hợp đồng hết hiệu lực")
	_check(flow.contract_notes.size() == 1, "báo cáo việc trả nợ")
	flow.release()
	# phòng thường không làm hết hạn
	var r2 := RunState.new(_rules, 11)
	ContractManager.sign(r2, "tang_ca")
	var f2 := _won_flow(r2, _room(RoomSpec.Type.BATTLE))
	f2.settle()
	_check(r2.contract_id == "tang_ca", "trận thường không làm hết hợp đồng")
	f2.release()
	# Điều khoản nhân sự: mỗi quân chết mất thêm 5 máu
	var r3 := RunState.new(_rules, 12)
	ContractManager.sign(r3, "nhan_su")
	var weak := _unit("thu_ky_phap_che", BattleUnit.Side.PLAYER, 0.05)
	var weak2 := _unit("ke_toan_vien", BattleUnit.Side.PLAYER, 0.05)
	var strong2 := BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 8.0)
	for x in [weak, weak2, strong2]:
		r3.add_unit(x)
	var f3 := RoomFlow.new(r3, _room(RoomSpec.Type.BATTLE), _config)
	f3.set_field([weak, weak2, strong2])
	f3.start_battle([_unit("luat_su", BattleUnit.Side.ENEMY, 2.0), _unit("bao_ve_tuan_tra", BattleUnit.Side.ENEMY, 2.0)])
	f3.run_battle_to_end()
	f3.settle()
	var deaths := f3.report.lost_unit_ids.size()
	_check(deaths > 0 and f3.staffing_hp_lost == deaths * 5, "Điều khoản nhân sự: mỗi quân chết mất thêm 5 máu")
	f3.release()
	r3.release()
