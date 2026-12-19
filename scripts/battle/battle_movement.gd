class_name BattleMovement
extends RefCounted
## Chọn mục tiêu và di chuyển trong trận. Chỉ có logic, không cần node hay đồ họa.

const MOVE_SPEED := 1.4        # đơn vị sàn mỗi giây
const MELEE_REACH := 0.9       # tầm với của quân tầm đánh 1
const REACH_PER_RANGE := 1.0   # mỗi ô tầm đánh thêm cộng bấy nhiêu vào tầm với
const EPSILON := 0.0001


## Khoảng cách tối đa quân có thể đứng cách mục tiêu mà vẫn đánh được.
static func reach(unit: BattleUnit) -> float:
	return MELEE_REACH + (unit.attack_range - 1) * REACH_PER_RANGE


## Kẻ địch còn sống gần nhất. Nếu bằng khoảng cách, chọn quân đứng trước trong danh sách.
static func nearest_enemy(unit: BattleUnit, enemies: Array) -> BattleUnit:
	var best: BattleUnit = null
	var best_dist := INF
	for e: BattleUnit in enemies:
		if e == null or not e.alive:
			continue
		var d := unit.position.distance_squared_to(e.position)
		if d < best_dist:
			best_dist = d
			best = e
	return best


## Mục tiêu quân sẽ nhắm: mục tiêu bị khiêu khích nếu còn sống, nếu không thì kẻ địch gần nhất.
static func choose_target(unit: BattleUnit, enemies: Array) -> BattleUnit:
	if unit.forced_target != null and unit.forced_target.alive:
		return unit.forced_target
	return nearest_enemy(unit, enemies)


static func update_target(unit: BattleUnit, enemies: Array) -> void:
	unit.target = choose_target(unit, enemies)


static func in_attack_range(unit: BattleUnit) -> bool:
	if unit.target == null or not unit.target.alive:
		return false
	return unit.position.distance_to(unit.target.position) <= reach(unit) + EPSILON


## Đi về phía mục tiêu, dừng lại ngay khi đủ tầm đánh, không đi quá.
## Trả về true nếu sau bước này quân đã đủ tầm đánh.
static func step(unit: BattleUnit, dt: float) -> bool:
	if not unit.alive or unit.target == null or not unit.target.alive:
		return false
	var to_target := unit.target.position - unit.position
	var dist := to_target.length()
	var r := reach(unit)
	if dist > r + EPSILON:
		var travel := minf(MOVE_SPEED * unit.move_speed_scale * dt, dist - r)
		unit.position += to_target / dist * travel
	return in_attack_range(unit)
