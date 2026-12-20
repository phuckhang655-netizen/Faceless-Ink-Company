class_name EnemyGenerator
extends RefCounted
## Sinh đội quân địch cho một phòng có trận.
##   Số quân = số ô ra trận của ải trừ 1 (ải 1: 3 quân ... ải 5: 7 quân); tinh nhuệ thêm 1, boss thêm 2.
##   Cấp quân lấy theo trọng số của ải (ải đầu chủ yếu cấp 1, ải cuối chủ yếu cấp 2).
##   Máu và sát thương nhân hệ số sức mạnh của ải (×1.0 / 1.2 / 1.45 / 1.75 / 2.1).
## Hạt giống lấy từ hạt giống phòng nên cùng ván và cùng phòng luôn ra cùng đội địch.
## Quân boss riêng và luật boss thuộc việc 2.10; ở đây boss chỉ là đội đông hơn.

const ENEMY_SALT := 5


static func enemy_count(rules: RunRules, spec: RoomSpec) -> int:
	var n := rules.field_slots(spec.stage) - 1
	if spec.type == RoomSpec.Type.ELITE:
		n += rules.enemy_elite_extra
	elif spec.type == RoomSpec.Type.BOSS:
		n += rules.enemy_boss_extra
	return mini(n, FormationGrid.ROWS * FormationGrid.COLS)


## Trả về mảng BattleUnit phe địch (rỗng nếu phòng không có trận).
static func generate(rules: RunRules, db: UnitDatabase, spec: RoomSpec) -> Array:
	var out: Array = []
	if not spec.has_battle():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(spec.seed, 0, ENEMY_SALT)
	var weights: Dictionary = rules.stage(spec.stage).get("enemy_tier_weights", {"1": 1})
	var power := rules.enemy_power(spec.stage)
	for i in enemy_count(rules, spec):
		var tier := _pick_tier(weights, rng, db)
		var pool: Array = []
		for u: UnitData in db.by_tier(tier):
			pool.append(u.id)
		pool.sort()
		var id: String = pool[rng.randi_range(0, pool.size() - 1)]
		out.append(BattleUnit.new(db.get_unit(id), BattleUnit.Side.ENEMY, power))
	return out


## Chọn cấp theo trọng số; chỉ xét các cấp có quân trong kho và có thể mua (cấp 3 chưa dùng cho địch).
static func _pick_tier(weights: Dictionary, rng: RandomNumberGenerator, db: UnitDatabase) -> int:
	var total := 0.0
	var tiers: Array = []
	for k: String in weights:
		var tier := int(k)
		if not db.by_tier(tier).is_empty():
			tiers.append(tier)
			total += float(weights[k])
	if tiers.is_empty() or total <= 0.0:
		return 1
	var roll := rng.randf() * total
	var acc := 0.0
	for tier: int in tiers:
		acc += float(weights[str(tier)])
		if roll < acc:
			return tier
	return tiers[tiers.size() - 1]
