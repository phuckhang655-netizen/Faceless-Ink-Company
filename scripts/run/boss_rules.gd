class_name BossRules
extends RefCounted
## Luật của 5 boss. Mỗi ải có boss_rules trong data/run_rules.json:
##   ink_splash     (Quản đốc Xưởng)      cứ 8 giây một hàng quân người chơi bị mực văng, chậm 20% trong 4 giây
##   ultimate_lock  (Thủ thư)             chiêu cuối của người chơi bị khóa 6 giây đầu
##   masks_off      (Tổng biên tập)       mọi mặt nạ bị vô hiệu (đặt ctx.masks_disabled, hệ thống mặt nạ sẽ đọc)
##   tax            (Giám đốc Tài chính)  thuế mực 5% khi vào phòng, hoàn lại nếu thắng (RoomFlow xử lý)
##   summon         (Chủ tịch)            dưới 50% máu triệu hồi thêm Nhân viên Vô diện (hiệp lực bị tắt do boss_disables_synergy)

const INK_SPLASH_INTERVAL := 8.0
const INK_SPLASH_SLOW := 0.8      # chậm 20%
const INK_SPLASH_DURATION := 4.0
const ULTIMATE_LOCK_SECONDS := 6.0
const SUMMON_HP_RATIO := 0.5
const SUMMON_COUNT := 3
const SUMMON_UNIT_ID := "nhan_vien_vo_dien"


## Tạo các hook chiến đấu cho một phòng boss. db có thể null (khi đó bỏ qua triệu hồi).
static func make_hooks(rules: RunRules, spec: RoomSpec, db: UnitDatabase, enemies: Array) -> Array:
	var hooks: Array = []
	if spec.type != RoomSpec.Type.BOSS:
		return hooks
	var power := rules.enemy_power(spec.stage)
	for rule_id in rules.stage(spec.stage).get("boss_rules", []):
		match String(rule_id):
			"ink_splash":
				hooks.append(InkSplash.new(RunState.mix_seed(spec.seed, 0, 6)))
			"ultimate_lock":
				hooks.append(UltimateLock.new())
			"masks_off":
				hooks.append(MasksOff.new())
			"summon":
				var boss := find_boss(enemies)
				if boss != null and db != null and db.get_unit(SUMMON_UNIT_ID) != null:
					hooks.append(Summon.new(boss, db.get_unit(SUMMON_UNIT_ID), power))
	return hooks


## Quân boss trong đội địch (cấp 4), hoặc null.
static func find_boss(enemies: Array) -> BattleUnit:
	for u: BattleUnit in enemies:
		if u.data.cap == 4:
			return u
	return null


## Tỉ lệ thuế khi vào phòng boss này (0 nếu không có thuế).
static func tax_ratio(rules: RunRules, spec: RoomSpec) -> float:
	if spec.type != RoomSpec.Type.BOSS:
		return 0.0
	return float(rules.stage(spec.stage).get("boss_tax_ratio", 0.0))


class InkSplash:
	extends BattleHook
	var _next: float = BossRules.INK_SPLASH_INTERVAL
	var _rng := RandomNumberGenerator.new()
	var splashes: Array = []  # [thời điểm, hàng] đã xảy ra, để test và giao diện

	func _init(p_seed: int) -> void:
		_rng.seed = p_seed

	func on_step(runner: BattleRunner, _dt: float) -> void:
		while runner.ctx.time >= _next:
			_next += BossRules.INK_SPLASH_INTERVAL
			var rows: Array = []
			for u: BattleUnit in runner.ctx.units:
				if u.alive and u.side == BattleUnit.Side.PLAYER and not rows.has(u.grid_row):
					rows.append(u.grid_row)
			if rows.is_empty():
				continue
			rows.sort()
			var row: int = rows[_rng.randi_range(0, rows.size() - 1)]
			splashes.append([runner.ctx.time, row])
			for u: BattleUnit in runner.ctx.units:
				if u.alive and u.side == BattleUnit.Side.PLAYER and u.grid_row == row:
					u.add_effect(StatusEffect.stat_mod("boss_muc_di_chuyen", "move_speed_scale", BossRules.INK_SPLASH_SLOW, BossRules.INK_SPLASH_DURATION))
					u.add_effect(StatusEffect.stat_mod("boss_muc_danh", "attack_speed_scale", BossRules.INK_SPLASH_SLOW, BossRules.INK_SPLASH_DURATION))


class UltimateLock:
	extends BattleHook

	func on_start(runner: BattleRunner) -> void:
		runner.ctx.ultimate_lock_side = BattleUnit.Side.PLAYER
		runner.ctx.ultimate_lock_until = runner.ctx.time + BossRules.ULTIMATE_LOCK_SECONDS


class MasksOff:
	extends BattleHook

	func on_start(runner: BattleRunner) -> void:
		runner.ctx.masks_disabled = true


class Summon:
	extends BattleHook
	var boss: BattleUnit
	var data: UnitData
	var power: float
	var summoned: bool = false
	var summons: Array = []

	func _init(p_boss: BattleUnit, p_data: UnitData, p_power: float) -> void:
		boss = p_boss
		data = p_data
		power = p_power

	func on_step(runner: BattleRunner, _dt: float) -> void:
		if summoned or not boss.alive or boss.hp >= boss.max_hp * BossRules.SUMMON_HP_RATIO:
			return
		summoned = true
		var dir := 1.0 if boss.side == BattleUnit.Side.ENEMY else -1.0
		for i in BossRules.SUMMON_COUNT:
			var u := BattleUnit.new(data, boss.side, power)
			u.ink_value = 0  # quân triệu hồi không cho mực thu hồi
			u.grid_row = boss.grid_row
			u.position = boss.position + Vector2(-dir * 0.8, (float(i) - 1.0) * FormationGrid.COL_SPACING * 0.6)
			runner.add_unit(u)
			summons.append(u)
