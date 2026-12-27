class_name BossOrder
extends RefCounted
## "Quyết định của sếp": mỗi trận người chơi được ra đúng một lệnh cho cả đội (chỉ trong lúc đánh).
## Lệnh chỉ đổi hệ số tạm thời của quân phe người chơi còn sống, không đụng tới địch.

const DURATION := 8.0
## Mỗi lệnh có giá bằng mực (tăng theo ải) và một cái giá trong trận, để người chơi phải cân nhắc.
##   Tăng ca: hết 8 giây cả đội kiệt sức, tốc đánh -25% trong 6 giây.
##   Cố thủ: trong 8 giây cả đội đánh chậm đi 25%.
##   Tiếp tế: đắt gấp rưỡi, cả đội ăn no nên uể oải, tốc đánh -15% trong 5 giây.
const ORDERS: Array = [
	{"id": "tang_ca", "ten": "Tăng ca", "mo_ta": "Tốc đánh +40% 8 giây, rồi kiệt sức -25% 6 giây", "gia": 1.0},
	{"id": "tu_thu", "ten": "Cố thủ", "mo_ta": "Nhận ít hơn 40% sát thương, đánh chậm 25%, 8 giây", "gia": 1.0},
	{"id": "tiep_te", "ten": "Tiếp tế", "mo_ta": "Hồi 30% máu tối đa, rồi uể oải -15% tốc đánh 5 giây", "gia": 1.5},
]
const ATTACK_SPEED_FACTOR := 1.4
const DAMAGE_TAKEN_FACTOR := 0.6
const HEAL_RATIO := 0.3
const GUARD_SLOW := 0.75
const FATIGUE_FACTOR := 0.75
const FATIGUE_DURATION := 6.0
const SLUGGISH_FACTOR := 0.85
const SLUGGISH_DURATION := 5.0
const BASE_COST := 25
const COST_PER_STAGE := 15


## Giá mực của lệnh `id` ở ải `stage` (-1 nếu lệnh lạ).
static func cost(id: String, stage: int) -> int:
	for o: Dictionary in ORDERS:
		if o["id"] == id:
			return int(round((BASE_COST + COST_PER_STAGE * stage) * float(o["gia"])))
	return -1


## Ra lệnh và trừ mực của ván (run có thể null trong test thuần trận). Trả về false nếu lệnh lạ, trận đã xong hoặc không đủ mực.
static func issue(id: String, runner: BattleRunner, run: RunState = null) -> bool:
	if runner == null or runner.finished or runner.ctx == null:
		return false
	var price := cost(id, run.stage if run != null else 1)
	if price < 0:
		return false
	if run != null and not run.spend_ink(price):
		return false
	for u: BattleUnit in runner.ctx.units:
		if u.side != BattleUnit.Side.PLAYER or not u.alive:
			continue
		match id:
			"tang_ca":
				u.add_effect(StatusEffect.stat_mod("lenh_tang_ca", "attack_speed_scale", ATTACK_SPEED_FACTOR, DURATION))
			"tu_thu":
				u.add_effect(StatusEffect.stat_mod("lenh_tu_thu", "damage_taken_scale", DAMAGE_TAKEN_FACTOR, DURATION))
				u.add_effect(StatusEffect.stat_mod("lenh_tu_thu_cham", "attack_speed_scale", GUARD_SLOW, DURATION))
			"tiep_te":
				u.heal(u.max_hp * HEAL_RATIO)
				u.add_effect(StatusEffect.stat_mod("lenh_uoai", "attack_speed_scale", SLUGGISH_FACTOR, SLUGGISH_DURATION))
	if id == "tang_ca":
		runner.hooks.append(Fatigue.new(runner.ctx.time + DURATION))
	return true


## Sau khi Tăng ca hết hạn, quân ta còn sống kiệt sức một lúc.
class Fatigue extends BattleHook:
	var at: float
	var done := false

	func _init(p_at: float) -> void:
		at = p_at

	func on_step(runner: BattleRunner, _dt: float) -> void:
		if done or runner.ctx.time < at:
			return
		done = true
		for u: BattleUnit in runner.ctx.units:
			if u.side == BattleUnit.Side.PLAYER and u.alive:
				u.add_effect(StatusEffect.stat_mod("lenh_met", "attack_speed_scale", FATIGUE_FACTOR, FATIGUE_DURATION))
