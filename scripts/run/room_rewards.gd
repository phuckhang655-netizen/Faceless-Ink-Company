class_name RoomRewards
extends RefCounted
## Phần thưởng sau khi thắng Elite hoặc Boss ải 1 đến 4 (mục 16 GDD). Ống tiêm rơi do Syringe.roll_drop xử lý riêng.
##   Elite: 70% chọn 1 trong 3 bản vẽ chưa nhặt, 30% chọn 1 trong 3 quân cấp 3 chưa từng nhận.
##   Boss ải 1 đến 4: chọn 1 trong 3 bản vẽ. Boss ải 5 và trận thường: không có.
## Hết bản vẽ thì nhận 80 mực. Hết quân cấp 3 thì thay bằng bản vẽ, hết nữa thì 80 mực.

const REWARD_SALT := 17
const RELIC_SALT := 19
const ELITE_RELIC_CHANCE := 0.12
const RELIC_BOSS_STAGES: Array = [2, 4]

enum Kind { NONE, BLUEPRINT, TIER3, INK, RELIC }
enum Result { OK, INVALID, NEEDS_SPACE }


class Reward:
	extends RefCounted
	var kind: int = Kind.NONE
	var options: Array = []   # id bản vẽ hoặc id quân cấp 3 (tối đa 3)
	var ink: int = 0          # khi kind = INK
	var claimed: bool = false


static func generate(run: RunState, catalog: MaskCatalog, db: UnitDatabase, spec: RoomSpec) -> Reward:
	var r := Reward.new()
	var fallback := int(run.rules.rewards["fallback_ink"])
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run.run_seed, spec.index, REWARD_SALT)
	var relic_pool := Relic.unowned(run)
	if not relic_pool.is_empty():
		var rrng := RandomNumberGenerator.new()
		rrng.seed = RunState.mix_seed(run.run_seed, spec.index, RELIC_SALT)   # luồng riêng, không đổi các phần thưởng khác
		var give := false
		if spec.type == RoomSpec.Type.ELITE:
			give = rrng.randf() < ELITE_RELIC_CHANCE
		elif spec.type == RoomSpec.Type.BOSS:
			give = RELIC_BOSS_STAGES.has(spec.stage)
		if give:
			r.kind = Kind.RELIC
			r.options = _sample(relic_pool, int(run.rules.rewards["offer_size"]), rrng)
			return r
	var want_tier3 := false
	if spec.type == RoomSpec.Type.ELITE:
		want_tier3 = rng.randf() >= float(run.rules.rewards["elite_blueprint"])
	elif spec.type == RoomSpec.Type.BOSS and spec.stage < RunRules.STAGE_COUNT:
		want_tier3 = false
	else:
		return r
	var size := int(run.rules.rewards["offer_size"])
	if want_tier3:
		var pool := _tier3_pool(run, db)
		if not pool.is_empty():
			r.kind = Kind.TIER3
			r.options = _sample(pool, size, rng)
			return r
	var bp := MaskWorkshop.uncollected(run, catalog)
	if not bp.is_empty():
		r.kind = Kind.BLUEPRINT
		r.options = _sample(bp, size, rng)
		return r
	r.kind = Kind.INK
	r.ink = fallback
	return r


static func _tier3_pool(run: RunState, db: UnitDatabase) -> Array:
	var pool: Array = []
	for u: UnitData in db.by_tier(3):
		if not run.tier3_received.has(u.id):
			pool.append(u.id)
	pool.sort()
	return pool


static func _sample(pool: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var src := pool.duplicate()
	var out: Array = []
	while out.size() < n and not src.is_empty():
		out.append(src.pop_at(rng.randi_range(0, src.size() - 1)))
	return out


## Nhận phần thưởng. kind = INK: cộng mực (choice bỏ qua). Quân cấp 3 mà băng ghế đầy: trả NEEDS_SPACE và không đổi gì
## (người chơi bán bớt 1 quân rồi gọi lại, hoặc gọi decline).
static func claim(run: RunState, catalog: MaskCatalog, db: UnitDatabase, reward: Reward, choice_id: String = "") -> int:
	if reward.claimed or reward.kind == Kind.NONE:
		return Result.INVALID
	match reward.kind:
		Kind.INK:
			run.add_ink(reward.ink)
		Kind.BLUEPRINT:
			if not reward.options.has(choice_id) or not MaskWorkshop.take_blueprint(run, catalog, choice_id):
				return Result.INVALID
		Kind.TIER3:
			if not reward.options.has(choice_id) or run.tier3_received.has(choice_id):
				return Result.INVALID
			if run.roster.size() >= run.field_slots() + run.rules.bench_size:
				return Result.NEEDS_SPACE
			run.tier3_received.append(choice_id)
			run.add_unit(BattleUnit.new(db.get_unit(choice_id), BattleUnit.Side.PLAYER))
		Kind.RELIC:
			if not reward.options.has(choice_id) or run.relics.has(choice_id):
				return Result.INVALID
			run.relics.append(choice_id)
	reward.claimed = true
	return Result.OK


## Từ chối phần thưởng (không nhận gì).
static func decline(reward: Reward) -> void:
	reward.claimed = true
