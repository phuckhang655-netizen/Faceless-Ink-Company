class_name RunBot
extends RefCounted
## Bot chơi trọn một ván (25 phòng) để đo độ khó. Giả định (chưa có trong game):
##   - Có cửa hàng ở mọi phòng trước khi vào trận; phòng không có trận chỉ bỏ qua (chưa có máy nước, sự kiện...).
##   - Đã có ống tiêm (skill 1 dùng khi máu > 40) và máy nước (skill 1 mua máu khi máu <= 70); chưa có mặt nạ, hợp đồng quỷ, sự kiện, bán máu ở phòng nghỉ.
## skill: 0 = mua ngẫu nhiên cho tới hết mực; 1 = ưu tiên quân trùng (để gộp sao) và cùng phòng ban.

class Outcome:
	extends RefCounted
	var completed: bool = false
	var died_at_room: int = -1      # chỉ số phòng 0 đến 24 nơi hết máu, -1 nếu thắng cả ván
	var rooms_won: int = 0
	var battles: int = 0
	var final_hp: int = 0
	var final_ink: int = 0
	var wins_by_type: Dictionary = {}    # tên loại phòng -> số trận thắng
	var played_by_type: Dictionary = {}  # tên loại phòng -> số trận đã đánh
	var timeouts: int = 0
	var stage_log: Array = []  # mỗi trận: [ải, loại phòng, thắng?, mực trước trận, số quân sống, tổng vốn mực ra trận]


static func play(rules: RunRules, db: UnitDatabase, config: BattleConfig, table: SynergyTable, seed: int, skill: int) -> Outcome:
	var out := Outcome.new()
	var run := RunState.new(rules, seed)
	var plan := RunPlan.generate(rules, seed)
	var brng := RandomNumberGenerator.new()
	brng.seed = seed ^ 0x5bd1e995
	while run.alive and not run.completed:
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
		_shop_phase(run, db, spec.index, skill, brng)
		var flow := RoomFlow.new(run, spec, config)
		flow.synergy_table = table
		flow.unit_db = db
		if not spec.has_battle():
			flow.complete_non_battle()
			flow.release()
			run.advance_room()
			continue
		var alive_units: Array = []
		for u: BattleUnit in run.roster:
			if u.alive:
				alive_units.append(u)
		alive_units.sort_custom(func(a, b): return a.ink_value > b.ink_value)
		flow.set_field(alive_units.slice(0, run.field_slots()))
		var key: String = RoomSpec.TYPE_LABEL.get(spec.type, str(spec.type))
		if flow.field.is_empty() or not flow.start_battle(EnemyGenerator.generate(rules, db, spec)):
			# không còn quân nào: coi như thua trắng
			run.hp = 0
			out.died_at_room = spec.index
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
		out.battles += 1
		out.played_by_type[key] = int(out.played_by_type.get(key, 0)) + 1
		out.stage_log.append([spec.stage, key, flow.player_won(), ink_before, flow.field.size(), field_value])
		if flow.player_won():
			out.rooms_won += 1
			out.wins_by_type[key] = int(out.wins_by_type.get(key, 0)) + 1
		elif flow.result != null and flow.result.winner == BattleRunner.DRAW:
			out.timeouts += 1
		flow.release()
		if not run.alive:
			out.died_at_room = spec.index
			break
		run.advance_room()
	out.completed = run.completed and run.alive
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
