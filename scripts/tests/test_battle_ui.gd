extends SceneTree
## Kiểm tra việc 7 (màn trận đánh và báo cáo sau trận), chạy: godot --headless --script res://scripts/tests/test_battle_ui.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _cat: MaskCatalog
var _roots: Array = []


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_cat = MaskCatalog.load_from_file()
	_test_win_flow()
	_test_loss_flow()
	_test_syringe()
	_test_reward()
	_test_boss_and_exit()
	for r in _roots:
		r.queue_free()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)


func _setup(tag: String, room: int = 1, stage: int = 1) -> Array:
	var store := SaveManager.new("user://bu_%s.json" % tag, "user://bu_%s_r.json" % tag)
	store.clear_run()
	var f := GameFlow.new(_rules, _db, _cat, store)
	var root := GameRoot.new()
	_roots.append(root)
	root.setup(f)
	get_root().add_child(root)
	f.new_game("3")
	f.sign_contract(f.contract_offers()[0])
	f.run.stage = stage
	var want: RoomSpec = f.plan.get_room_at(stage, 1)
	if room == 5:
		want = TestSpecs.boss(f.plan, stage)
	elif room == 2:
		want = TestSpecs.find_type(f.plan, stage, RoomSpec.Type.ELITE)
	f.run.room = want.room
	f.run.choice = want.choice
	f.run.choice_pending = false
	return [f, root]


func _strong(run: RunState, db: UnitDatabase, n: int) -> void:
	var tier3: Array = db.by_tier(3)
	for i in n:
		run.add_unit(BattleUnit.new(tier3[i % tier3.size()], BattleUnit.Side.PLAYER))


func _press(root: Node, name: String) -> bool:
	var b := root.find_child(name, true, false)
	if b is Button and not b.disabled:
		b.pressed.emit()
		return true
	return false


func _view(root: Node) -> BattleView:
	var v := root.find_children("*", "BattleView", true, false)
	return v[0] if not v.is_empty() else null


func _run_view(v: BattleView) -> void:
	var guard := 0
	while not v.is_over() and guard < 4000:
		v.advance(1.0 / 20.0)
		guard += 1


func _test_win_flow() -> void:
	var s := _setup("win")
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	_strong(f.run, _db, 3)
	f.enter_room()
	_expect(root.find_child("StartBattle", true, false) != null, "phòng 1: màn chuẩn bị")
	var ink0 := f.run.ink
	_press(root, "StartBattle")
	_expect(f.phase == GameFlow.Phase.BATTLE, "bắt đầu trận")
	var v := _view(root)
	_expect(v != null and v.find_child("SpeedButton", true, false) != null and v.find_child("SkipBattle", true, false) != null, "màn trận có nút tốc độ và bỏ qua")
	_expect(v.sprite_count() == f.room_flow.runner.ctx.units.size() and v.sprite_count() > 3, "mỗi quân có sprite")
	v.clock.set_speed(2.0)
	_run_view(v)
	_expect(v.is_over() and f.phase == GameFlow.Phase.SETTLE, "trận chạy xong sang chờ tổng kết")
	_expect(root.find_child("Settle", true, false) != null, "có nút Nhận kết quả")
	_expect(f.room_flow.player_won(), "đội mạnh thắng trận 1")
	_expect(root.find_child("UseSyringe", true, false) == null, "không có ống tiêm thì không có nút")
	_press(root, "Settle")
	_expect(f.phase == GameFlow.Phase.REPORT and f.run.ink > ink0, "nhận kết quả: cộng lương và thu hồi")
	_expect(f.room_flow.report.wage == roundi(_rules.base_wage(1)), "lương trận thường ải 1")
	var cont: Button = root.find_child("ContinueAfterBattle", true, false)
	_expect(cont != null and not cont.disabled, "trận thường: Tiếp tục dùng được ngay")
	_press(root, "ContinueAfterBattle")
	_expect(f.screen == GameFlow.Screen.PATH and f.run.room == 2 and f.room_flow == null, "xong trận sang phòng kế, dọn trận")


func _test_loss_flow() -> void:
	var s := _setup("loss", 2)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	var weak := BattleUnit.new(_db.get_unit("thu_ky_phap_che"), BattleUnit.Side.PLAYER)
	weak.max_hp = 1.0
	weak.hp = 1.0
	weak.attack = 0.01
	f.run.add_unit(weak)
	f.enter_room()
	var hp0 := f.run.hp
	_press(root, "StartBattle")
	var v := _view(root)
	_expect(v != null, "trận elite")
	v.skip_to_end()
	_expect(f.phase == GameFlow.Phase.SETTLE and not f.room_flow.player_won(), "đội yếu thua")
	_expect(root.find_child("UseSyringe", true, false) == null, "thua thì không có ống tiêm")
	_press(root, "Settle")
	_expect(f.run.hp < hp0 and f.room_flow.penalty.applied, "thua mất máu")
	_expect(not weak.alive and (not f.run.roster.has(weak) or weak.injured), "quân chết bị loại (hoặc bị thương nếu có Bảo hiểm rủi ro)")
	_press(root, "ContinueAfterBattle")
	_expect(f.screen == GameFlow.Screen.PATH or f.screen == GameFlow.Screen.ENDING, "thua vẫn đi tiếp được")


func _test_syringe() -> void:
	var s := _setup("syr")
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	_strong(f.run, _db, 3)
	f.run.syringes = 1
	f.enter_room()
	_press(root, "StartBattle")
	_view(root).skip_to_end()
	_expect(root.find_child("UseSyringe", true, false) != null, "thắng và có ống: hiện nút ống tiêm")
	var hp0 := f.run.hp
	_press(root, "UseSyringe")
	_expect(f.phase == GameFlow.Phase.REPORT and f.room_flow.syringe_used and f.run.syringes == 0 and f.run.hp < hp0, "dùng ống: mất máu, hết ống")
	_expect(is_equal_approx(f.room_flow.report.recovery_ratio, 0.45), "thu hồi 45%")
	# cảnh báo khi có thể chết
	var s2 := _setup("syr2")
	var f2: GameFlow = s2[0]
	var root2: GameRoot = s2[1]
	_strong(f2.run, _db, 3)
	f2.run.syringes = 1
	f2.run.hp = 10
	f2.enter_room()
	_press(root2, "StartBattle")
	_view(root2).skip_to_end()
	var b: Button = root2.find_child("UseSyringe", true, false)
	_expect(b != null and b.text.contains("vẫn dùng"), "máu thấp: nút cảnh báo có thể chết")
	# bị cấm bởi Thỏa thuận bảo mật
	var s3 := _setup("syr3")
	var f3: GameFlow = s3[0]
	_strong(f3.run, _db, 3)
	f3.run.syringes = 1
	f3.run.syringe_banned = true
	f3.enter_room()
	f3.begin_battle()
	f3.room_flow.run_battle_to_end()
	f3.on_battle_over()
	_expect(not f3.can_use_syringe(), "Thỏa thuận bảo mật cấm ống tiêm")


func _test_reward() -> void:
	var s := _setup("rw", 2)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	_strong(f.run, _db, 3)
	f.enter_room()
	_press(root, "StartBattle")
	_view(root).skip_to_end()
	_press(root, "Settle")
	_expect(f.room_flow.player_won(), "thắng elite")
	var rw := f.pending_reward()
	_expect(rw != null, "elite thắng có phần thưởng")
	if rw == null:
		return
	var cont: Button = root.find_child("ContinueAfterBattle", true, false)
	_expect(cont.disabled, "chưa chọn thưởng thì chưa tiếp tục")
	_expect(root.find_child("DeclineReward", true, false) != null, "có nút bỏ qua thưởng")
	var picked := ""
	if rw.kind == RoomRewards.Kind.INK:
		_press(root, "ClaimInk")
	else:
		picked = rw.options[0]
		_expect(root.find_child("Reward_" + picked, true, false) != null, "mỗi lựa chọn có nút")
		_press(root, "Reward_" + picked)
	_expect(f.pending_reward() == null, "đã nhận thưởng")
	if rw.kind == RoomRewards.Kind.BLUEPRINT:
		_expect(f.run.blueprints_collected.has(picked), "nhận bản vẽ")
	_press(root, "ContinueAfterBattle")
	_expect(f.screen == GameFlow.Screen.PATH, "nhận thưởng xong tiếp tục")
	# quân cấp 3 mà đội hình đầy: yêu cầu bán bớt
	var f2 := GameFlow.new(_rules, _db, _cat, SaveManager.new("user://bu_rw2.json", "user://bu_rw2_r.json"))
	f2.new_game("3")
	f2.sign_contract(f2.contract_offers()[0])
	f2.enter_room()
	var r := RoomRewards.Reward.new()
	r.kind = RoomRewards.Kind.TIER3
	r.options = ["giam_doc_marketing"]
	f2.room_flow.reward = r
	var cheap: UnitData = _db.purchasable()[0]
	while f2.run.roster.size() < f2.run.field_slots() + f2.run.rules.bench_size:
		f2.run.add_unit(BattleUnit.new(cheap, BattleUnit.Side.PLAYER))
	_expect(f2.claim_reward("giam_doc_marketing") == RoomRewards.Result.NEEDS_SPACE and f2.reward_message != "", "đội hình đầy: báo cần bán bớt")
	_expect(f2.sell_for_reward(f2.run.roster[0]) and f2.claim_reward("giam_doc_marketing") == RoomRewards.Result.OK, "bán bớt rồi nhận được quân cấp 3")


func _test_boss_and_exit() -> void:
	var s := _setup("boss", 5)
	var f: GameFlow = s[0]
	var root: GameRoot = s[1]
	_strong(f.run, _db, 3)
	f.enter_room()
	f.prep.buy(0)
	var shop_after: Array = f.shop.offers.duplicate()
	var ink_before := f.run.ink
	_press(root, "StartBattle")
	var v := _view(root)
	_expect(v != null and v.find_child("BossRule", true, false) != null, "phòng boss hiện luật boss")
	# thoát giữa trận: file lưu giữ trạng thái chuẩn bị
	f.checkpoint()
	var g := GameFlow.new(_rules, _db, _cat, f.store)
	_expect(g.continue_game(), "tiếp tục sau khi thoát giữa trận")
	g.enter_room()
	_expect(g.phase == GameFlow.Phase.PREP and g.shop.offers == shop_after and g.run.ink == ink_before, "mở lại: pha chuẩn bị, cửa hàng và mực đúng như trước trận")
	_expect(g.run.layout.size() == 12 and g.prep.field_units().size() > 0, "đội hình đã xếp được giữ")
