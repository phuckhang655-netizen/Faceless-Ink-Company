class_name RoomFlow
extends RefCounted
## Máy trạng thái của một phòng: CHUẨN BỊ -> TRẬN -> TỔNG KẾT -> XONG.
## Phòng không có trận (máy nước, sự kiện...) đi thẳng từ CHUẨN BỊ sang XONG bằng complete_non_battle().
##
## Cách dùng với phòng có trận:
##   var flow := RoomFlow.new(run, spec, battle_config)
##   flow.set_field(units)                 # chọn quân ra trận từ đội hình đang có
##   flow.start_battle(enemy_units)        # hạt giống trận lấy từ hạt giống phòng
##   while flow.update(1.0 / 60.0): pass   # hoặc flow.run_battle_to_end()
##   flow.settle()                         # áp dụng kết quả vào ván, chỉ có tác dụng một lần
##   run.advance_room()                    # người gọi tự sang phòng kế
## Quân địch do người gọi dựng (việc 2.9 sẽ sinh theo ải).
## Trận hòa khi hết giờ được xem là người chơi không thắng.

enum State { PREPARE, BATTLE, SETTLEMENT, DONE }

var run: RunState
var spec: RoomSpec
var config: BattleConfig
var state: int = State.PREPARE  # giá trị của enum State
var field: Array = []           # quân ra trận (BattleUnit thuộc run.roster)
var enemies: Array = []
var runner: BattleRunner = null
var result: BattleRunner.BattleResult = null
## Báo cáo tổng kết (RoomEconomy.SettlementReport) sau settle(); null khi chưa tổng kết.
var report: RoomEconomy.SettlementReport = null
## Bảng hiệp lực (SynergyTable). null thì không có hiệp lực. Chủ tịch (boss ải 5) vô hiệu hóa hiệp lực cả hai phe.
var synergy_table: SynergyTable = null
## Kho quân, cần cho luật triệu hồi của Chủ tịch (null thì bỏ qua triệu hồi).
var unit_db: UnitDatabase = null
## Thuế boss đã thu khi vào phòng (Giám đốc Tài chính); hoàn lại nếu thắng.
var tax_paid: int = 0
var tax_refunded: int = 0
var boss_hooks: Array = []
var mask_effects: MaskEffects = null
var contract_effects: ContractEffects = null
var relic_effects: RelicEffects = null
var trait_effects: TraitEffects = null
## Có đủ catalog mặt nạ và unit_db thì thắng Elite/Boss sẽ tạo phần thưởng (RoomRewards.Reward) ở flow.reward.
var mask_catalog: MaskCatalog = null
var reward: RoomRewards.Reward = null
var active_synergies: Array = []  # kết quả Synergy.active_for của hai phe, để giao diện hiển thị
var _synergy_undo: Array = []
## Báo cáo hình phạt khi không thắng (RoomPenalty.PenaltyReport); null nếu thắng hoặc chưa tổng kết.
var penalty: RoomPenalty.PenaltyReport = null
var staffing_hp_lost: int = 0
var contract_notes: Array = []
var syringe_used: bool = false
var syringe_hp_lost: int = 0
var syringe_dropped: bool = false  # thắng Elite/Boss và nhận được ống tiêm


func _init(p_run: RunState, p_spec: RoomSpec, p_config: BattleConfig) -> void:
	run = p_run
	spec = p_spec
	config = p_config


## Chọn quân ra trận. Chỉ làm được ở bước chuẩn bị; quân phải còn sống, thuộc đội hình,
## không trùng và không vượt số ô ra trận của ải hiện tại.
func set_field(units: Array) -> bool:
	if state != State.PREPARE or units.size() > run.field_slots():
		return false
	var seen: Array = []
	for u in units:
		if u == null or not (u is BattleUnit) or not run.roster.has(u) or not u.alive or seen.has(u):
			return false
		seen.append(u)
	field = seen
	return true


## Bắt đầu trận. Cần phòng có trận, đã chọn ít nhất 1 quân, có ít nhất 1 quân địch còn sống phe địch.
## auto_layout = true thì tự xếp lưới cho cả hai phe; đặt false nếu người gọi đã tự đặt vị trí.
func start_battle(p_enemies: Array, auto_layout: bool = true) -> bool:
	if state != State.PREPARE or not spec.has_battle() or field.is_empty():
		return false
	var valid_enemies: Array = []
	for e in p_enemies:
		if e == null or not (e is BattleUnit) or not e.alive or e.side != BattleUnit.Side.ENEMY:
			return false
		valid_enemies.append(e)
	if valid_enemies.is_empty():
		return false
	enemies = valid_enemies
	if auto_layout:
		FormationGrid.auto_layout(field, BattleUnit.Side.PLAYER)
		FormationGrid.auto_layout(enemies, BattleUnit.Side.ENEMY)
	var ctx := BattleContext.new(config, spec.seed)
	if run.next_battle_enemy_hp > 0.0:  # Quỹ đen của sếp: kẻ địch trận kế tiếp +% máu
		for e: BattleUnit in enemies:
			e.max_hp *= 1.0 + run.next_battle_enemy_hp
			e.hp = e.max_hp
		run.next_battle_enemy_hp = 0.0
	runner = BattleRunner.new(ctx, field, enemies)
	boss_hooks = BossRules.make_hooks(run.rules, spec, unit_db, enemies)
	mask_effects = MaskEffects.new(run.rules)  # sau luật boss để cờ masks_disabled đã được đặt
	contract_effects = ContractEffects.new(run)
	relic_effects = RelicEffects.new(run)
	trait_effects = TraitEffects.new()
	runner.hooks = boss_hooks + [mask_effects, contract_effects, relic_effects, trait_effects]
	var tax := roundi(run.ink * BossRules.tax_ratio(run.rules, spec))
	if tax > 0 and run.spend_ink(tax):
		tax_paid = tax
	runner.start()
	if synergy_table != null and not synergies_disabled():
		_synergy_undo = Synergy.apply(field, synergy_table) + Synergy.apply(enemies, synergy_table)
		active_synergies = Synergy.active_for(field, synergy_table) + Synergy.active_for(enemies, synergy_table)
	state = State.BATTLE
	poll()
	return true


## Chạy một bước trận. Trả về true nếu trận còn diễn ra.
func update(dt: float = BattleRunner.DEFAULT_STEP) -> bool:
	if state != State.BATTLE:
		return false
	runner.step(dt)
	poll()
	return state == State.BATTLE


## Chạy trận tới khi xong (dùng cho test và mô phỏng nhanh).
func run_battle_to_end() -> bool:
	if state != State.BATTLE:
		return state == State.SETTLEMENT or state == State.DONE
	runner.run_to_end()
	poll()
	return true


## Nếu trận đã kết thúc thì chuyển sang tổng kết.
func poll() -> void:
	if state == State.BATTLE and runner != null and runner.finished:
		if trait_effects != null:
			trait_effects.revert()
		if relic_effects != null:
			relic_effects.revert()   # trước Synergy.revert: hiệp lực lưu chỉ số trước cả di vật lẫn hiệp lực
		Synergy.revert(_synergy_undo)
		_synergy_undo = []
		result = runner.result
		if contract_effects != null:
			contract_effects.revert()
		if mask_effects != null:
			result.mask_recovery_bonus = mask_effects.recovery_bonus() + Relic.recovery_bonus(run)
			mask_effects.revert()
		state = State.SETTLEMENT


## Luật boss của ải này có vô hiệu hóa hiệp lực không (Chủ tịch ở ải 5).
func synergies_disabled() -> bool:
	return spec.type == RoomSpec.Type.BOSS and bool(run.rules.stage(spec.stage).get("boss_disables_synergy", false))


## Người chơi có thắng không (hòa tính là không thắng).
func player_won() -> bool:
	return result != null and result.winner == BattleUnit.Side.PLAYER


## Áp dụng kết quả trận vào ván (lương, thu hồi mực, quân chết mất vốn). Chỉ có tác dụng một lần;
## gọi lại không làm gì và trả về false. recovery_ratio_override >= 0 thay tỉ lệ thu hồi ngẫu nhiên (ống tiêm).
func settle(recovery_ratio_override: float = -1.0) -> bool:
	if state != State.SETTLEMENT:
		return false
	if tax_paid > 0 and result.winner == BattleUnit.Side.PLAYER:
		run.add_ink(tax_paid)
		tax_refunded = tax_paid
	RunStats.record(run, spec, result)
	report = RoomEconomy.settle(run, spec, result, recovery_ratio_override)
	if not report.won:
		penalty = RoomPenalty.apply(run, spec, result)
	else:
		syringe_dropped = Syringe.roll_drop(run, spec)
		if mask_catalog != null and unit_db != null:
			reward = RoomRewards.generate(run, mask_catalog, unit_db, spec)
	# Điều khoản nhân sự: mỗi quân chết làm mất thêm máu (thắng hay thua đều tính).
	if ContractManager.active(run, "nhan_su"):
		staffing_hp_lost = run.lose_hp(report.lost_unit_ids.size() * int(ContractManager.cfg(run, "nhan_su")["hp_per_death"]))
	state = State.DONE
	# Hết hiệu lực hợp đồng sau khi kết toán xong trận boss.
	if spec.type == RoomSpec.Type.BOSS:
		contract_notes = ContractManager.expire(run)
	return true


## Phòng không có trận: hoàn tất ngay từ bước chuẩn bị.
func complete_non_battle() -> bool:
	if state != State.PREPARE or spec.has_battle():
		return false
	state = State.DONE
	return true


func is_done() -> bool:
	return state == State.DONE


## Giải phóng tham chiếu của quân địch (quân của người chơi thuộc run nên do run quản lý).
func release() -> void:
	for e in enemies:
		e.release_refs()
	enemies.clear()
