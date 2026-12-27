class_name BattleCombat
extends RefCounted
## Đánh thường và chiêu cuối: tính hồi đánh theo tốc đánh, gây sát thương, cộng năng lượng.

## Kết quả của một lượt đánh (đòn thường hoặc thi triển chiêu cuối).
class AttackResult:
	extends RefCounted
	var attacker: BattleUnit
	var target: BattleUnit
	var raw_damage: float = 0.0
	var dealt_damage: float = 0.0
	var blocked: bool = false     # bị khiên chặn hoàn toàn
	var killed: bool = false      # mục tiêu chết vì đòn này
	var dodged: bool = false      # mục tiêu né hoàn toàn (mặt nạ Bóng tối)
	var is_ability: bool = false  # lượt này là chiêu cuối, không phải đòn thường


## Tiến thời gian một bước cho quân, đánh nếu đã hết hồi và đang trong tầm.
## - Hồi đánh chỉ giảm khi mục tiêu nằm trong tầm đánh.
## - Mỗi lần gọi đánh tối đa một lượt, nên hãy gọi với dt nhỏ (khoảng 0,1 giây).
## - Khi có ctx và quân đã đầy năng lượng và có chiêu đăng ký, lượt đánh này được dùng để
##   thi triển chiêu cuối thay cho đòn thường, rồi năng lượng về 0.
## - Sát thương nhân thêm damage_multiplier và ctx.damage_multiplier (nếu có ctx).
## Trả về AttackResult nếu có lượt đánh trong bước này, ngược lại trả về null.
static func tick_attack(unit: BattleUnit, dt: float, damage_multiplier: float = 1.0, ctx: BattleContext = null) -> AttackResult:
	if not unit.alive or not BattleMovement.in_attack_range(unit):
		return null
	unit.attack_cooldown -= dt
	if unit.attack_cooldown > 0.0:
		return null
	var speed := unit.current_attack_speed()
	if speed <= 0.0:
		return null
	unit.attack_cooldown += 1.0 / speed
	if ctx != null:
		if unit.energy >= ctx.config.energy_max and AbilityRegistry.has_ability(unit.data.id) and not ctx.ultimates_locked(unit):
			return cast_ultimate(unit, ctx)
		return strike(unit, unit.target, damage_multiplier * ctx.damage_multiplier, ctx.config, ctx.rng)
	return strike(unit, unit.target, damage_multiplier)


## Gây một đòn đánh thường, không xét hồi đánh hay tầm. Người đánh được cộng năng lượng,
## mục tiêu cũng được cộng nếu thực sự bị mất máu (khiên chặn thì không).
static func strike(attacker: BattleUnit, target: BattleUnit, damage_multiplier: float = 1.0, config: BattleConfig = null, rng: RandomNumberGenerator = null) -> AttackResult:
	var energy_max := config.energy_max if config != null else BattleConfig.DEFAULT_ENERGY_MAX
	var per_attack := config.energy_per_attack if config != null else BattleConfig.DEFAULT_ENERGY_PER_ATTACK
	var per_hit := config.energy_per_hit_taken if config != null else BattleConfig.DEFAULT_ENERGY_PER_HIT_TAKEN
	var result := AttackResult.new()
	result.attacker = attacker
	result.target = target
	result.raw_damage = attacker.attack * damage_multiplier
	# Né chỉ tung số ngẫu nhiên khi mục tiêu thực sự có tỉ lệ né, để không đổi dòng số của các trận không dùng mặt nạ.
	if rng != null and target.dodge_chance > 0.0 and rng.randf() < minf(target.dodge_chance, BattleUnit.MAX_DODGE):
		result.dodged = true
		attacker.add_energy(per_attack, energy_max)
		return result
	var was_shielded := target.shield_charges > 0
	result.dealt_damage = target.take_damage(result.raw_damage)
	attacker.damage_dealt += result.dealt_damage
	if result.dealt_damage > 0.0 and target.reflect_ratio > 0.0 and attacker.alive:
		# Phản sát thương thẳng vào máu kẻ đánh (không qua giáp và khiên), không gây phản tiếp.
		attacker.hp = maxf(0.0, attacker.hp - result.dealt_damage * minf(target.reflect_ratio, BattleUnit.MAX_REFLECT))
	result.blocked = was_shielded and result.dealt_damage == 0.0
	result.killed = not target.alive
	attacker.add_energy(per_attack, energy_max)
	if result.dealt_damage > 0.0:
		target.add_energy(per_hit, energy_max)
	return result


## Gây sát thương từ chiêu cuối. Người thi triển không được cộng năng lượng,
## mục tiêu được cộng nếu bị mất máu. Trả về sát thương thực tế đã gây.
static func ability_damage(target: BattleUnit, raw_damage: float, ctx: BattleContext, source: BattleUnit = null) -> float:
	var dealt := target.take_damage(raw_damage * ctx.damage_multiplier)
	if source != null:
		source.damage_dealt += dealt
	if dealt > 0.0:
		target.add_energy(ctx.config.energy_per_hit_taken, ctx.config.energy_max)
	return dealt


## Thi triển chiêu cuối của quân: đặt năng lượng về 0 rồi gọi chiêu đã đăng ký.
static func cast_ultimate(unit: BattleUnit, ctx: BattleContext) -> AttackResult:
	unit.energy = 0.0
	AbilityRegistry.cast(unit, ctx)
	var result := AttackResult.new()
	result.attacker = unit
	result.target = unit.target
	result.is_ability = true
	return result
