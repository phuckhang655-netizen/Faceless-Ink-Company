class_name BattleCombat
extends RefCounted
## Đánh thường: tính hồi đánh theo tốc đánh và gây sát thương lên mục tiêu.

## Kết quả của một đòn đánh.
class AttackResult:
	extends RefCounted
	var attacker: BattleUnit
	var target: BattleUnit
	var raw_damage: float = 0.0
	var dealt_damage: float = 0.0
	var blocked: bool = false  # bị khiên chặn hoàn toàn
	var killed: bool = false   # mục tiêu chết vì đòn này


## Tiến thời gian một bước cho quân, đánh nếu đã hết hồi và đang trong tầm.
## - Hồi đánh chỉ giảm khi mục tiêu nằm trong tầm đánh.
## - Mỗi lần gọi đánh tối đa một đòn, nên hãy gọi với dt nhỏ (khoảng 0,1 giây).
## - damage_multiplier dùng cho các hệ số chung của trận (ví dụ quá giờ).
## Trả về AttackResult nếu có đòn đánh trong bước này, ngược lại trả về null.
static func tick_attack(unit: BattleUnit, dt: float, damage_multiplier: float = 1.0) -> AttackResult:
	if not unit.alive or not BattleMovement.in_attack_range(unit):
		return null
	unit.attack_cooldown -= dt
	if unit.attack_cooldown > 0.0:
		return null
	var speed := unit.current_attack_speed()
	if speed <= 0.0:
		return null
	unit.attack_cooldown += 1.0 / speed
	return strike(unit, unit.target, damage_multiplier)


## Gây một đòn đánh thường, không xét hồi đánh hay tầm.
static func strike(attacker: BattleUnit, target: BattleUnit, damage_multiplier: float = 1.0) -> AttackResult:
	var result := AttackResult.new()
	result.attacker = attacker
	result.target = target
	result.raw_damage = attacker.attack * damage_multiplier
	var was_shielded := target.shield_charges > 0
	result.dealt_damage = target.take_damage(result.raw_damage)
	result.blocked = was_shielded and result.dealt_damage == 0.0
	result.killed = not target.alive
	return result
