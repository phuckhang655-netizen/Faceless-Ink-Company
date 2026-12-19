class_name BalanceHarness
extends RefCounted
## Mô phỏng hàng loạt trận 4v4 không giao diện để đo độ cân bằng của các quân.
## Cách chọn đội giống bản mô phỏng Python đã dùng để cân bằng ban đầu: hai đội ngẫu nhiên
## có tổng giá nằm trong khoảng cho phép và chênh nhau không quá MAX_COST_GAP mực.
## Chỉ số quân đọc từ UnitDatabase truyền vào nên có thể sửa trong bộ nhớ để thử (xem tune).

const TEAM_SIZE := 4
const MIN_TEAM_COST := 140
const MAX_TEAM_COST := 260
const MAX_COST_GAP := 8
const MAX_PAIR_TRIES := 60
## Thứ tự các ô lưới được lấp: hàng trước giữa, rồi hai bên, rồi hàng thứ hai.
const CELL_ORDER: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, 0), Vector2i(0, 2),
	Vector2i(1, 1), Vector2i(1, 0), Vector2i(1, 2),
]


## Kết quả của một đợt mô phỏng.
class Report:
	extends RefCounted
	var battles: int = 0
	var appearances: Dictionary = {}  # id quân -> số trận có mặt
	var wins: Dictionary = {}         # id quân -> số trận thắng khi có mặt
	var win_rate: Dictionary = {}     # id quân -> tỉ lệ thắng khi có mặt
	var median_duration: float = 0.0
	var p25_duration: float = 0.0
	var p75_duration: float = 0.0
	var timeout_rate: float = 0.0
	var draws: int = 0

	func min_win_rate() -> float:
		return _extreme(true)

	func max_win_rate() -> float:
		return _extreme(false)

	func _extreme(lowest: bool) -> float:
		var best := INF if lowest else -INF
		for id: String in win_rate:
			best = minf(best, win_rate[id]) if lowest else maxf(best, win_rate[id])
		return best


## Chạy `battles` trận với hạt giống cho trước và tổng hợp kết quả.
static func run(db: UnitDatabase, battles: int, p_seed: int) -> Report:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var config := BattleConfig.from_dict(db.config)
	var ids: Array = db.ids()
	var report := Report.new()
	for id: String in ids:
		report.appearances[id] = 0
		report.wins[id] = 0
	var durations: Array = []
	var timeouts := 0
	for i in battles:
		var pair := _sample_pair(db, ids, rng)
		var player_units := _build_team(db, pair[0], BattleUnit.Side.PLAYER)
		var enemy_units := _build_team(db, pair[1], BattleUnit.Side.ENEMY)
		var ctx := BattleContext.new(config, p_seed * 100003 + i)
		var result := BattleRunner.new(ctx, player_units, enemy_units).run_to_end()
		durations.append(result.duration)
		if result.timed_out:
			timeouts += 1
		if result.winner == BattleRunner.DRAW:
			report.draws += 1
		for id: String in _unique(pair[0]):
			report.appearances[id] += 1
			if result.winner == BattleUnit.Side.PLAYER:
				report.wins[id] += 1
		for id: String in _unique(pair[1]):
			report.appearances[id] += 1
			if result.winner == BattleUnit.Side.ENEMY:
				report.wins[id] += 1
	for id: String in ids:
		var n: int = report.appearances[id]
		report.win_rate[id] = float(report.wins[id]) / n if n > 0 else 0.0
	durations.sort()
	report.battles = battles
	if battles > 0:
		report.median_duration = durations[battles / 2]
		report.p25_duration = durations[battles / 4]
		report.p75_duration = durations[(battles * 3) / 4]
		report.timeout_rate = float(timeouts) / battles
	return report


## Chỉnh máu và sát thương của từng quân theo tỉ lệ thắng (quân thắng nhiều thì giảm, thắng ít thì tăng),
## lặp `rounds` vòng. Chỉ sửa trong bộ nhớ; người gọi tự ghi lại ra file nếu hài lòng.
static func tune(db: UnitDatabase, rounds: int, battles: int, p_seed: int, strength: float = 0.9) -> void:
	for r in rounds:
		var report := run(db, battles, p_seed + r * 7919)
		for id: String in db.ids():
			var u: UnitData = db.get_unit(id)
			var factor := clampf(1.0 + strength * (0.5 - report.win_rate[id]), 0.94, 1.08)
			var s := sqrt(factor)
			u.mau *= s
			u.sat_thuong *= s


static func _unique(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		if not out.has(id):
			out.append(id)
	return out


static func _random_ids(ids: Array, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for i in TEAM_SIZE:
		out.append(ids[rng.randi_range(0, ids.size() - 1)])
	return out


static func _cost(db: UnitDatabase, team: Array) -> int:
	var total := 0
	for id: String in team:
		total += db.get_unit(id).gia
	return total


## Hai đội ngẫu nhiên có tổng giá hợp lệ và chênh nhau không quá MAX_COST_GAP.
static func _sample_pair(db: UnitDatabase, ids: Array, rng: RandomNumberGenerator) -> Array:
	while true:
		var a := _random_ids(ids, rng)
		var cost_a := _cost(db, a)
		if cost_a < MIN_TEAM_COST or cost_a > MAX_TEAM_COST:
			continue
		for _try in MAX_PAIR_TRIES:
			var b := _random_ids(ids, rng)
			if absi(cost_a - _cost(db, b)) <= MAX_COST_GAP:
				return [a, b]
	return []


## Dựng đội và xếp lên lưới: quân tầm đánh ngắn đứng hàng trước, quân tầm xa đứng sau.
static func _build_team(db: UnitDatabase, ids: Array, side: int) -> Array:
	var order: Array = range(ids.size())
	order.sort_custom(func(x: int, y: int) -> bool:
		var rx: int = db.get_unit(ids[x]).tam_danh
		var ry: int = db.get_unit(ids[y]).tam_danh
		return rx < ry if rx != ry else x < y)
	var grid := FormationGrid.new(side)
	var team: Array = []
	for slot in order.size():
		var unit := BattleUnit.new(db.get_unit(ids[order[slot]]), side)
		grid.place(unit, CELL_ORDER[slot].x, CELL_ORDER[slot].y)
		team.append(unit)
	grid.place_units_on_ground()
	return team
