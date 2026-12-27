class_name RunBot
extends RefCounted
## Bot chơi trọn một ván (25 phòng) để đo độ khó. Giả định (chưa có trong game):
##   - Có cửa hàng ở mọi phòng trước khi vào trận; phòng không có trận chỉ bỏ qua (chưa có máy nước, sự kiện...).
##   - Đã có ống tiêm (skill 1 dùng khi máu > 40) và máy nước (skill 1 mua máu khi máu <= 70); chưa có mặt nạ, hợp đồng quỷ, sự kiện, bán máu ở phòng nghỉ.
## skill: 0 = mua ngẫu nhiên cho tới hết mực; 1 = ưu tiên quân trùng (để gộp sao) và cùng phòng ban.

class Outcome:
	extends RefCounted
	var completed: bool = false
	var died_at_room: int = -1      # mã phòng (RunState.index_of) nơi hết máu, -1 nếu thắng cả ván
	var rooms_won: int = 0
	var battles: int = 0
	var final_hp: int = 0
	var final_ink: int = 0
	var wins_by_type: Dictionary = {}    # tên loại phòng -> số trận thắng
	var played_by_type: Dictionary = {}  # tên loại phòng -> số trận đã đánh
	var timeouts: int = 0
	var ending: int = -1
	var stage_log: Array = []  # mỗi trận: [ải, loại phòng, thắng?, mực trước trận, số quân sống, tổng vốn mực ra trận]


## Chọn lối rẽ. skill 0: ngẫu nhiên. skill 1: thiếu máu thì tìm chỗ hồi, khỏe thì đánh tinh nhuệ, còn lại ưu tiên trận thường.
static func _pick_room(plan: RunPlan, run: RunState, skill: int, rng: RandomNumberGenerator) -> int:
	var opts: Array = plan.options(run.stage, run.room)
	if skill < 1:
		return rng.randi_range(0, opts.size() - 1)
	var best := 0
	var best_score := -1000.0
	var hp_ratio := float(run.hp) / float(run.max_hp)
	for i in opts.size():
		var s: RoomSpec = opts[i]
		var score := 0.0
		match s.type:
			RoomSpec.Type.BATTLE:
				score = 5.0
			RoomSpec.Type.ELITE:
				score = 7.0 if hp_ratio > 0.7 else 2.0
			RoomSpec.Type.REST:
				score = 9.0 if hp_ratio < 0.6 else 3.0
			RoomSpec.Type.WATER_MACHINE:
				score = 8.0 if hp_ratio < 0.75 else 2.0
			RoomSpec.Type.EVENT:
				score = 4.0
			RoomSpec.Type.SPECIAL_SHOP:
				score = 6.0 if run.ink >= 250 else 3.0
		score += rng.randf() * 0.5
		if score > best_score:
			best_score = score
			best = i
	return best


static func play(rules: RunRules, db: UnitDatabase, config: BattleConfig, table: SynergyTable, seed: int, skill: int, store: SaveManager = null) -> Outcome:
	var out := Outcome.new()
	var session: RunSession = null
	var run: RunState
	if store != null:  # kiểm tra lưu/tải: sau mỗi phòng ghi file rồi đọc lại ván từ file
		session = RunSession.new(rules, db, store)
		run = session.new_game(seed)
	else:
		run = RunState.new(rules, seed)
	var plan := RunPlan.generate(rules, seed)
	var catalog := MaskCatalog.load_from_file()
	var brng := RandomNumberGenerator.new()
	brng.seed = seed ^ 0x5bd1e995
	while run.alive and not run.completed:
		if run.choice_pending:
			run.choice = _pick_room(plan, run, skill, brng)
			run.choice_pending = false
		var spec: RoomSpec = plan.get_room(run.room_index())
		if run.room == 1:
			_contract_phase(run, db, skill, brng)
		if skill >= 1:
			_sell_injured(run, db)
		if skill >= 1 and spec.type == RoomSpec.Type.WATER_MACHINE:
			var wm := WaterMachine.new(run, spec.index)
			var want := mini(wm.max_purchasable(), mini(run.max_hp - run.hp, (run.ink / 2) / wm.price))
			if run.hp <= 70 and want > 0:
				wm.buy(want)
		var director := RoomDirector.new(run, db, catalog, config, table)
		var handler: Object = director.open(spec)
		if skill >= 1 and not (handler is RoomFlow):
			_use_special_room(run, db, catalog, spec, handler, brng)
		_shop_phase(run, db, spec.index, skill, brng)
		if skill >= 1:
			_mask_phase(run, catalog)
		if not (handler is RoomFlow):
			if not run.alive:
				out.died_at_room = spec.index
				var eod := session.complete_room(spec, false) if session != null else Endings.check(run, spec, false, Endings.cheapest_unit_price(run, db))
				out.ending = eod.ending   # có ô lưu thì kết thúc ván đúng cách (xóa ô lưu, ghi hồ sơ)
				break
			if session != null:
				session.complete_room(spec, true)
				run = session.resume()
			else:
				run.advance_room()
			continue
		var flow: RoomFlow = handler
		var alive_units: Array = []
		for u: BattleUnit in run.roster:
			if u.alive:
				alive_units.append(u)
		alive_units.sort_custom(func(a, b): return a.ink_value > b.ink_value)
		flow.set_field(alive_units.slice(0, run.field_slots()))
		var key: String = RoomSpec.TYPE_LABEL.get(spec.type, str(spec.type))
		if flow.field.is_empty() or not flow.start_battle(EnemyGenerator.generate(rules, db, spec)):
			# không còn quân nào: coi như thua trắng
			if not Endings.is_final_boss(spec):
				run.hp = 0
			out.died_at_room = spec.index
			var eo0 := session.complete_room(spec, false) if session != null else Endings.check(run, spec, false, Endings.cheapest_unit_price(run, db))
			if eo0 != null:
				out.ending = eo0.ending
			flow.release()
			break
		var ink_before := run.ink
		var field_value := 0
		for fu: BattleUnit in flow.field:
			field_value += fu.ink_value
		flow.run_battle_to_end()
		if skill >= 1 and flow.player_won() and run.syringes > 0 and run.hp > 40:
			Syringe.use(flow)
		else:
			flow.settle()
		if skill >= 1 and flow.player_won() and flow.reward != null:
			_claim_reward(run, db, catalog, flow.reward, brng)
		out.battles += 1
		out.played_by_type[key] = int(out.played_by_type.get(key, 0)) + 1
		out.stage_log.append([spec.stage, key, flow.player_won(), ink_before, flow.field.size(), field_value])
		if flow.player_won():
			out.rooms_won += 1
			out.wins_by_type[key] = int(out.wins_by_type.get(key, 0)) + 1
		elif flow.result != null and flow.result.winner == BattleRunner.DRAW:
			out.timeouts += 1
		flow.release()
		var won_room := flow.player_won()
		var eo: Endings.Outcome
		if session != null:
			eo = session.complete_room(spec, won_room)
		else:
			eo = Endings.check(run, spec, won_room, Endings.cheapest_unit_price(run, db))
		if eo != null:
			out.ending = eo.ending
			if not run.alive or not Endings.is_final_boss(spec) or not flow.player_won():
				out.died_at_room = spec.index
			else:
				out.died_at_room = -1
			break
		if session != null:
			run = session.resume()
			if run == null:
				out.ending = -2  # không đọc lại được file lưu
				return out
		else:
			run.advance_room()
	out.completed = out.ending == Endings.Ending.GOOD or out.ending == Endings.Ending.STARVED  # thắng boss cuối
	out.final_hp = run.hp
	out.final_ink = run.ink
	run.release()
	return out


const CONTRACT_PRIORITY := ["thu_viec", "vay_nong", "bao_mat", "hoa_hong", "bao_hiem", "nhan_su", "mat_mat", "mo_rong", "tang_ca"]


static func _contract_phase(run: RunState, db: UnitDatabase, skill: int, rng: RandomNumberGenerator) -> void:
	if run.stage > 1 and run.expansion_slots > 0:
		var keep := run.expansion_slots if run.ink >= 3 * ContractManager.expansion_keep_price(run) else 0
		ContractManager.maintain_expansion(run, keep)
	var offers := ContractManager.draw_offers(run)
	var order: Array = offers.duplicate()
	if skill >= 1:
		order.sort_custom(func(a, b): return CONTRACT_PRIORITY.find(a) < CONTRACT_PRIORITY.find(b))
	else:
		for i in range(order.size() - 1, 0, -1):  # xáo bằng rng của ván (shuffle() dùng rng toàn cục nên không tất định)
			var j := rng.randi_range(0, i)
			var tmp = order[i]
			order[i] = order[j]
			order[j] = tmp
	for id: String in order:
		if ContractManager.sign(run, id) == ContractManager.Result.OK:
			return


static func _sell_injured(run: RunState, db: UnitDatabase) -> void:
	var shop := Shop.new(run, db, run.room_index())
	for u: BattleUnit in run.roster.duplicate():
		if u.injured:
			shop.sell(u)


static func _shop_phase(run: RunState, db: UnitDatabase, room_index: int, skill: int, rng: RandomNumberGenerator) -> void:
	var shop := Shop.new(run, db, room_index)
	var guard := 0
	while guard < 20:
		guard += 1
		var best := -1
		var best_score := -INF
		for slot in shop.offers.size():
			if shop.offers[slot] == "" or shop.price(slot) > run.ink:
				continue
			var data := db.get_unit(shop.offers[slot])
			var score := rng.randf()
			if skill >= 1:
				for u: BattleUnit in run.roster:
					if u.data.id == data.id:
						score += 10.0
					elif u.data.phong_ban == data.phong_ban:
						score += 2.0
			if score > best_score:
				best_score = score
				best = slot
		if best < 0:
			break
		if skill >= 1 and run.roster.size() >= shop.roster_capacity():
			# đội đầy: bán quân yếu nhất nếu quân mới thuộc cấp cao hơn
			var weakest: BattleUnit = null
			for u: BattleUnit in run.roster:
				if u.data.cap < 3 and (weakest == null or u.ink_value < weakest.ink_value):
					weakest = u
			var cand := db.get_unit(shop.offers[best])
			if weakest == null or cand.cap <= weakest.data.cap or shop.price(best) > run.ink + shop.sell_value(weakest):
				break
			shop.sell(weakest)
		if shop.buy(best) != Shop.Result.OK:
			break


## Phòng không có trận (skill 1): dùng máy nước, sự kiện, Chợ đen, phòng nghỉ theo luật đơn giản.
static func _use_special_room(run: RunState, db: UnitDatabase, catalog: MaskCatalog, spec: RoomSpec, handler: Object, rng: RandomNumberGenerator) -> void:
	if handler is WaterMachine:
		var want: int = mini(handler.max_purchasable(), mini(run.max_hp - run.hp, (run.ink / 2) / handler.price))
		if run.hp <= 70 and want > 0:
			handler.buy(want)
	elif handler is RestRoom:
		if run.hp >= 85:
			handler.sell(mini(handler.max_sellable(), run.hp - 80))
	elif handler is BlackMarket:
		if handler.price(3) <= run.ink - 50:
			handler.buy(3)
		if run.syringes < 1 and handler.price(4) <= run.ink - 50:
			handler.buy(4)
		for i in 3:
			if not handler.slots[i]["sold"] and handler.price(i) <= run.ink - 20 and run.roster.size() < run.field_slots() + run.rules.bench_size:
				handler.buy(i)
	elif handler is EventRoom:
		_resolve_event(run, handler)


static func _resolve_event(run: RunState, e: EventRoom) -> void:
	var pick := "leave"
	var unit: BattleUnit = null
	match e.event_id:
		"hop_bat_tan":
			if run.hp > 50 and e.is_available("stay"):
				pick = "stay"
		"phong_bi":
			pick = "open"
		"tu_thuoc":
			if run.hp < 80:
				pick = "drink"
			elif e.is_available("syringe"):
				pick = "syringe"
		"ca_cuoc":
			pass
		"kho_do_cu":
			if run.hp > 40 and e.is_available("search"):
				pick = "search"
		"soat_so":
			if e.is_available("audit"):
				pick = "audit"
		"guong_mau":
			var best: BattleUnit = null
			for u: BattleUnit in run.roster:
				if e.is_available("reward", u) and (best == null or u.ink_value > best.ink_value):
					best = u
			if best != null and run.ink >= 150:
				pick = "reward"
				unit = best
		"quy_den":
			if run.stage <= 3:
				pick = "take"
		"photocopy":
			var cand: BattleUnit = null
			for u: BattleUnit in run.roster:
				if e.is_available("copy", u) and (cand == null or u.ink_value > cand.ink_value):
					cand = u
			if cand != null and run.ink >= 200:
				pick = "copy"
				unit = cand
	e.choose(pick, unit)


## Chế mặt nạ khi dư mực rồi gắn cho các quân mạnh nhất chưa đeo.
static func _mask_phase(run: RunState, catalog: MaskCatalog) -> void:
	for id: String in run.blueprint_wear.keys():
		while run.ink >= MaskWorkshop.craft_cost(run) + 120 and run.mask_inventory.size() < int(run.rules.masks["inventory_max"]) \
				and run.blueprint_wear.has(id) and run.blueprint_wear[id] < 60:
			MaskWorkshop.craft(run, id)
	var units: Array = run.roster.filter(func(u): return u.alive and u.mask == null)
	units.sort_custom(func(a, b): return a.ink_value > b.ink_value)
	var masks: Array = run.mask_inventory.duplicate()
	masks.sort_custom(func(a, b): return a.quality > b.quality)
	for m: Mask in masks:
		if units.is_empty():
			break
		MaskWorkshop.attach(run, m, units.pop_front())


static func _claim_reward(run: RunState, db: UnitDatabase, catalog: MaskCatalog, rw: RoomRewards.Reward, rng: RandomNumberGenerator) -> void:
	if rw.kind == RoomRewards.Kind.NONE:
		return
	if rw.kind == RoomRewards.Kind.INK:
		RoomRewards.claim(run, catalog, db, rw)
		return
	var choice: String = rw.options[rng.randi_range(0, rw.options.size() - 1)]
	if RoomRewards.claim(run, catalog, db, rw, choice) == RoomRewards.Result.NEEDS_SPACE:
		var shop := Shop.new(run, db, run.room_index())
		var weakest: BattleUnit = null
		for u: BattleUnit in run.roster:
			if u.data.cap < 3 and (weakest == null or u.ink_value < weakest.ink_value):
				weakest = u
		if weakest != null:
			shop.sell(weakest)
			RoomRewards.claim(run, catalog, db, rw, choice)
