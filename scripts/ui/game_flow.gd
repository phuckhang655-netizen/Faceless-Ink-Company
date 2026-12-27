class_name GameFlow
extends RefCounted
## Luồng màn hình của cả ván (mục 20 GDD), không chứa giao diện nên chạy và kiểm tra được không cần màn hình.
## Menu -> (Chọn hợp đồng ở phòng 1 mỗi ải) -> Đường đi -> Phòng -> ... -> Kết thúc -> Menu.
## Mọi điểm chuyển đều tự lưu qua RunSession.

signal screen_changed(screen: int)
signal ink_changed   # mực đổi giữa chừng (ví dụ ra lệnh sếp), thanh trên cần vẽ lại

enum Screen { MENU, CONTRACT, PATH, ROOM, ENDING }

var rules: RunRules
var db: UnitDatabase
var catalog: MaskCatalog
var store: SaveManager
var session: RunSession
var plan: RunPlan = null
var screen: int = Screen.MENU
var current_spec: RoomSpec = null
var ending: Endings.Outcome = null
var last_seed: int = -1
var table: SynergyTable
## Phòng chiến đấu đang mở: cửa hàng, mô hình xếp đội hình, và đã bấm Bắt đầu trận chưa.
var shop: Shop = null
var prep: PrepModel = null
var battle_started: bool = false
## Trận của phòng hiện tại: RoomFlow và giai đoạn (chuẩn bị, đang đánh, chờ tổng kết, báo cáo).
enum Phase { PREP, BATTLE, SETTLE, REPORT }
var room_flow: RoomFlow = null
var phase: int = Phase.PREP
var reward_message: String = ""
## Phòng đặc biệt đang mở (WaterMachine, RestRoom hoặc EventRoom); null nếu không phải. Chợ đen chưa có màn riêng.
var special: Object = null
var special_message: String = ""
var _pending_extra: Dictionary = {}   # dữ liệu phòng đọc từ file lưu, áp khi vào lại đúng phòng


func _init(p_rules: RunRules, p_db: UnitDatabase, p_catalog: MaskCatalog, p_store: SaveManager) -> void:
	rules = p_rules
	db = p_db
	catalog = p_catalog
	store = p_store
	session = RunSession.new(rules, db, store)
	table = SynergyTable.load_from_file()
	profile = PlayerProfile.new(store.result_path.get_basename() + "_profile.json")


var run: RunState:
	get:
		return session.run


func has_save() -> bool:
	return store.has_save()


## Ván mới. `seed_text` là chuỗi người chơi nhập ("" = ngẫu nhiên). Trả về false nếu chuỗi không phải số nguyên không âm.
var last_difficulty: int = 0
var profile: PlayerProfile
var last_profile_gain: Dictionary = {}   # kết quả record_run của ván vừa xong, cho màn kết thúc


func new_game(seed_text: String = "", difficulty: int = 0, rank_bonus: bool = true) -> bool:
	var s := -1
	var t := seed_text.strip_edges()
	if t != "":
		if not t.is_valid_int() or t.to_int() < 0:
			return false
		s = t.to_int() & 0x7FFFFFFF
	last_difficulty = Difficulty.clamp_level(difficulty)
	session.new_game(s, last_difficulty)
	if rank_bonus:
		run.ink += profile.start_ink_bonus()   # thưởng cấp bậc
	session.checkpoint()
	last_seed = run.run_seed
	_after_load()
	return true


## Màn hằng ngày: seed cố định theo ngày, độ khó Khó, không có thưởng cấp bậc, mỗi ngày chơi một lần. `date` mặc định là hôm nay.
func start_daily(date: int = -1) -> bool:
	var d := PlayerProfile.today() if date < 0 else date
	if not profile.daily_available(d):
		return false
	if not new_game(str(PlayerProfile.daily_seed(d)), PlayerProfile.DAILY_DIFFICULTY, false):
		return false
	run.daily = d
	profile.daily_started = d
	profile.save_file()
	session.checkpoint()
	return true


## Tiếp tục ván dở. false nếu không có hoặc file hỏng (giao diện hỏi bỏ ván cũ).
func continue_game() -> bool:
	_pending_extra = {}
	if session.resume([], _pending_extra) == null:
		return false
	last_seed = run.run_seed
	last_difficulty = run.difficulty
	_after_load()
	return true


## Bỏ ván dở (sau khi người chơi xác nhận).
func abandon() -> void:
	store.clear_run()


func _after_load() -> void:
	ending = null
	plan = RunPlan.generate(rules, run.run_seed)
	_go(Screen.CONTRACT if needs_contract() else Screen.PATH)


func needs_contract() -> bool:
	return run != null and run.room == 1 and run.contract_id == ""


# ---------- Chọn hợp đồng ----------

func contract_offers() -> Array:
	return ContractManager.draw_offers(run)


## Đầu ải 2 trở đi: số ô mở rộng đang giữ và giá giữ mỗi ô (0 nếu không có).
func expansion_to_keep() -> int:
	return run.expansion_slots if run.stage > 1 else 0


func keep_price() -> int:
	return ContractManager.expansion_keep_price(run)


## Quyết định giữ bao nhiêu ô mở rộng (trả phí). Gọi một lần, trước khi ký.
func keep_expansion(count: int) -> int:
	return ContractManager.maintain_expansion(run, count)


func sign_contract(id: String) -> int:
	var r := ContractManager.sign(run, id, catalog)
	if r == ContractManager.Result.OK:
		session.checkpoint()
		_go(Screen.PATH)
	return r


# ---------- Đường đi ----------

## Tiến độ ải hiện tại: {stage, layer (lớp đang đứng), total (số lớp của ải)}.
func path_progress() -> Dictionary:
	var spec := plan.get_room_at(run.stage, run.room)
	return {"stage": run.stage, "layer": run.room, "total": spec.layers}


## Các lối rẽ của lớp hiện tại (RoomSpec). Lớp chỉ có một phòng thì mảng có 1 phần tử.
func path_options() -> Array:
	return plan.options(run.stage, run.room)


## Người chơi chọn lối rẽ `c` của lớp hiện tại.
func choose_room(c: int) -> bool:
	if run == null or not run.choice_pending or plan.get_room_at(run.stage, run.room, c) == null:
		return false
	run.choice = c
	run.choice_pending = false
	checkpoint()
	screen_changed.emit(screen)   # vẽ lại màn đường đi: hiện lối đã chọn và mở nút Vào phòng
	return true


## Đoạn cốt truyện của ải hiện tại chưa xem (chỉ hiện ở màn hợp đồng hoặc đường đi).
func story_pending() -> bool:
	return run != null and (screen == Screen.CONTRACT or screen == Screen.PATH) and run.story_stage < run.stage and StoryText.has_story(run.stage)


func mark_story_seen() -> void:
	if run != null:
		run.story_stage = maxi(run.story_stage, run.stage)
		session.checkpoint()


func stage_name() -> String:
	return plan.get_room_at(run.stage, 1).stage_name


func enter_room() -> void:
	if run.choice_pending:
		return
	current_spec = plan.get_room(run.room_index())
	battle_started = false
	phase = Phase.PREP
	reward_message = ""
	shop = null
	prep = null
	_release_room_flow()
	special = null
	special_message = ""
	if not current_spec.has_battle():
		_open_special()
	if current_spec.has_battle():
		var handler: Object = RoomDirector.new(run, db, catalog, BattleConfig.from_dict(db.config), table).open(current_spec)
		room_flow = handler as RoomFlow
		shop = Shop.new(run, db, current_spec.index)
		if int(_pending_extra.get("room", -1)) == current_spec.index:
			SaveData.restore_room(shop, _pending_extra)
		prep = PrepModel.new(run, db, shop, table)
	_pending_extra = {}
	_go(Screen.ROOM)


func _open_special() -> void:
	var t := current_spec.type
	var here := int(_pending_extra.get("room", -1)) == current_spec.index
	if t == RoomSpec.Type.EVENT:
		var forced := str(_pending_extra.get("event_id", "")) if here else ""
		special = EventRoom.new(run, catalog, current_spec.index, forced)
	elif t == RoomSpec.Type.WATER_MACHINE:
		special = WaterMachine.new(run, current_spec.index)
	elif t == RoomSpec.Type.REST:
		special = RestRoom.new(run, current_spec.index)
	elif t == RoomSpec.Type.SPECIAL_SHOP:
		special = BlackMarket.new(run, db, catalog, current_spec.index)
	if special != null and here:
		SaveData.restore_room(special, _pending_extra)


## Máy nước: mua `amount` máu. Trả về thông báo cho giao diện.
func water_buy(amount: int) -> void:
	var w := special as WaterMachine
	var cost := amount * w.price
	special_message = "Đã mua %d máu (-%d mực)." % [amount, cost] if w.buy(amount) == WaterMachine.Result.OK else "Không mua được."
	_go(Screen.ROOM)


## Phòng nghỉ: bán `amount` máu lấy mực.
func rest_sell(amount: int) -> void:
	var r := special as RestRoom
	special_message = "Đã bán %d máu (+%d mực)." % [amount, amount * r.rate] if r.sell(amount) == RestRoom.Result.OK else "Không bán được."
	_go(Screen.ROOM)


## Chợ đen: mua ô `slot`.
func market_buy(slot: int) -> void:
	var m := special as BlackMarket
	var r := m.buy(slot)
	match r:
		BlackMarket.Result.OK:
			Formation.sync(run)
			Sfx.play("buy")
			special_message = "Đã mua."
		BlackMarket.Result.NOT_ENOUGH_INK:
			special_message = "Không đủ mực."
		BlackMarket.Result.ROSTER_FULL:
			special_message = "Đội đã đầy, hãy bán bớt quân."
		BlackMarket.Result.UNAVAILABLE:
			special_message = "Bạn đang giữ tối đa ống tiêm."
		_:
			special_message = "Ô này hết hàng."
	_go(Screen.ROOM)


## Sự kiện: chọn một lựa chọn (quân `unit` nếu lựa chọn cần quân).
func event_choose(choice_id: String, unit: BattleUnit = null) -> bool:
	var e := special as EventRoom
	var ok := e.choose(choice_id, unit) == EventRoom.Result.OK
	if ok:
		Formation.sync(run)
	_go(Screen.ROOM)
	return ok


## Rời phòng đặc biệt (sau khi dùng hoặc bỏ qua).
func leave_special() -> void:
	finish_room(true)


## Bấm Bắt đầu trận ở màn chuẩn bị: lưu trạng thái chuẩn bị, dựng quân địch và vào trận.
## Trả về false nếu không bắt đầu được (chưa có quân ra trận).
func begin_battle() -> bool:
	if room_flow == null or prep == null or not prep.can_start():
		return false
	if not room_flow.set_field(Formation.field_units(run)):
		return false
	session.checkpoint([], _room_extra())   # trước khi trận có thể thu thuế hay đổi gì; thoát giữa trận thì mở lại ở chuẩn bị
	var enemies := EnemyGenerator.generate(rules, db, current_spec)
	FormationGrid.auto_layout(enemies, BattleUnit.Side.ENEMY)
	Formation.build_grid(run)
	if not room_flow.start_battle(enemies, false):
		return false
	battle_started = true
	phase = Phase.BATTLE
	_go(Screen.ROOM)
	return true


## Trận vừa kết thúc (BattleView gọi): chờ người chơi quyết định dùng ống tiêm hay nhận kết quả.
func on_battle_over() -> void:
	phase = Phase.SETTLE
	_go(Screen.ROOM)


func can_use_syringe() -> bool:
	return phase == Phase.SETTLE and room_flow.player_won() and run.syringes > 0 and not run.syringe_banned


func use_syringe() -> bool:
	if not can_use_syringe():
		return false
	var ok := Syringe.use(room_flow) == Syringe.Result.OK
	if ok:
		phase = Phase.REPORT
		_go(Screen.ROOM)
	return ok


func settle_battle() -> void:
	if phase != Phase.SETTLE:
		return
	room_flow.settle()
	phase = Phase.REPORT
	_go(Screen.ROOM)


## Phần thưởng đang chờ chọn (chưa nhận, có thứ để nhận).
func pending_reward() -> RoomRewards.Reward:
	var r := room_flow.reward if room_flow != null else null
	if r != null and r.kind != RoomRewards.Kind.NONE and not r.claimed:
		return r
	return null


func claim_reward(choice_id: String = "") -> int:
	var r := pending_reward()
	if r == null:
		return RoomRewards.Result.INVALID
	var res := RoomRewards.claim(run, catalog, db, r, choice_id)
	if res == RoomRewards.Result.NEEDS_SPACE:
		reward_message = "Đội hình đã đầy. Hãy bán bớt một quân rồi chọn lại, hoặc bỏ qua phần thưởng."
	else:
		reward_message = ""
	_go(Screen.ROOM)
	return res


func decline_reward() -> void:
	var r := pending_reward()
	if r != null:
		RoomRewards.decline(r)
	reward_message = ""
	_go(Screen.ROOM)


## Bán một quân để lấy chỗ nhận thưởng (quân cấp 3 hoặc bị thương theo luật cửa hàng).
func sell_for_reward(unit: BattleUnit) -> bool:
	if shop == null:
		return false
	var ok := shop.sell(unit) == Shop.Result.OK
	if ok:
		Formation.sync(run)
		reward_message = ""
	_go(Screen.ROOM)
	return ok


## Rời màn báo cáo sau khi nhận thưởng: sang phòng kế hoặc kết thúc ván.
func continue_after_battle() -> void:
	if phase != Phase.REPORT or pending_reward() != null:
		return
	var won := room_flow.player_won()
	finish_room(won)


func _room_extra() -> Dictionary:
	var extra: Dictionary = {}
	var handler: Object = shop if shop != null else special
	if handler != null and current_spec != null:
		extra = SaveData.room_extra(handler)
		extra["room"] = current_spec.index
	return extra


func _release_room_flow() -> void:
	if room_flow != null:
		room_flow.release()
		room_flow = null


## Phòng hiện tại đã xong hẳn (sau tổng kết và nhận thưởng). `won`: thắng trận (phòng không đánh nhau tính là true).
func finish_room(won: bool = true) -> void:
	special = null
	shop = null
	prep = null
	_release_room_flow()
	var eo := session.complete_room(current_spec, won)
	if eo != null:
		ending = eo
		last_profile_gain = profile.record_run(store.load_last_result())
		_go(Screen.ENDING)
		return
	_go(Screen.CONTRACT if needs_contract() else Screen.PATH)


## Hồ sơ ván vừa kết thúc (kết thúc, lý do, seed, số phòng, mực, quân mạnh nhất).
func ending_record() -> Dictionary:
	return store.load_last_result()


func to_menu() -> void:
	_go(Screen.MENU)


## Lưu ngay (khi thoát hoặc đưa app xuống nền). Chỉ lưu khi đang giữa ván.
func checkpoint() -> void:
	if run == null or screen == Screen.MENU or screen == Screen.ENDING:
		return
	# Từ khi vào trận, điểm lưu cuối cùng là lúc bấm Bắt đầu: tổng kết chưa xong thì không lưu thêm (tránh tính kết quả hai lần).
	if screen == Screen.ROOM and phase != Phase.PREP:
		return
	session.checkpoint([], _room_extra() if screen == Screen.ROOM else {})


func _go(s: int) -> void:
	screen = s
	screen_changed.emit(s)
