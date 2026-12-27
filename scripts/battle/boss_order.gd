class_name BossOrder
extends RefCounted
## "Quyết định của sếp": mỗi trận người chơi được ra đúng một lệnh cho cả đội (chỉ trong lúc đánh).
## Lệnh chỉ đổi hệ số tạm thời của quân phe người chơi còn sống, không đụng tới địch.

const DURATION := 8.0
const ORDERS: Array = [
	{"id": "tang_ca", "ten": "Tăng ca", "mo_ta": "Tốc đánh +40%, 8 giây"},
	{"id": "tu_thu", "ten": "Cố thủ", "mo_ta": "Giảm 40% sát thương nhận, 8 giây"},
	{"id": "tiep_te", "ten": "Tiếp tế", "mo_ta": "Hồi 30% máu tối đa cho cả đội"},
]
const ATTACK_SPEED_FACTOR := 1.4
const DAMAGE_TAKEN_FACTOR := 0.6
const HEAL_RATIO := 0.3


## Ra lệnh. Trả về false nếu lệnh không hợp lệ hoặc trận đã kết thúc.
static func issue(id: String, runner: BattleRunner) -> bool:
	if runner == null or runner.finished or runner.ctx == null:
		return false
	var known := false
	for o: Dictionary in ORDERS:
		known = known or o["id"] == id
	if not known:
		return false
	for u: BattleUnit in runner.ctx.units:
		if u.side != BattleUnit.Side.PLAYER or not u.alive:
			continue
		match id:
			"tang_ca":
				u.add_effect(StatusEffect.stat_mod("lenh_tang_ca", "attack_speed_scale", ATTACK_SPEED_FACTOR, DURATION))
			"tu_thu":
				u.add_effect(StatusEffect.stat_mod("lenh_tu_thu", "damage_taken_scale", DAMAGE_TAKEN_FACTOR, DURATION))
			"tiep_te":
				u.heal(u.max_hp * HEAL_RATIO)
	return true
