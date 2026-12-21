class_name Formation
extends RefCounted
## Xếp đội hình trước trận: lưới 4×3 và hàng chờ (mục 4 và 20 GDD).
## Dữ liệu nằm trong RunState.layout (12 ô). Quân trong roster mà không đứng trên ô nào là quân ở hàng chờ.
## Số quân trên lưới tối đa bằng số ô ra trận của ải (RunState.field_slots()); quân bị thương (Bảo hiểm rủi ro) chỉ ở hàng chờ.

const CELLS := FormationGrid.ROWS * FormationGrid.COLS

enum Result { OK, INVALID, FIELD_FULL, CANNOT_FIELD }


## Chỉ số ô từ (hàng, cột).
static func cell_index(row: int, col: int) -> int:
	return row * FormationGrid.COLS + col


## Đồng bộ layout với roster: dựng layout nếu chưa có, bỏ quân đã rời roster hoặc không ra trận được,
## cắt bớt nếu số ô ra trận giảm, rồi xếp quân mới vào ô trống theo thứ tự tự động cho tới khi đủ số ô ra trận
## (số còn lại ở hàng chờ). Gọi sau mua, bán, gộp, nhận thưởng và đầu mỗi phòng.
static func sync(run: RunState) -> void:
	if run.layout.size() != CELLS:
		run.layout.resize(CELLS)
		run.layout.fill(null)
	for c in CELLS:
		var u: BattleUnit = run.layout[c]
		if u != null and (not run.roster.has(u) or not _can_field(u)):
			run.layout[c] = null
	while field_units(run).size() > run.field_slots():
		var last := _last_occupied(run)
		run.layout[last] = null
	for u: BattleUnit in run.roster:
		if field_units(run).size() >= run.field_slots():
			break
		if _can_field(u) and not run.layout.has(u):
			var cell := _first_free(run, u)
			if cell >= 0:
				run.layout[cell] = u


static func _can_field(u: BattleUnit) -> bool:
	return u.alive and not u.injured


static func _first_free(run: RunState, u: BattleUnit) -> int:
	# Xếp theo thứ tự AUTO_ORDER: quân tầm gần vào hàng trước trước tiên là việc của auto_arrange; ở đây chỉ lấp ô trống đầu tiên.
	for v in FormationGrid.AUTO_ORDER:
		var c := cell_index(v.x, v.y)
		if run.layout[c] == null:
			return c
	return -1


static func _last_occupied(run: RunState) -> int:
	for i in range(CELLS - 1, -1, -1):
		if run.layout[i] != null:
			return i
	return -1


static func field_units(run: RunState) -> Array:
	var out: Array = []
	for u in run.layout:
		if u != null:
			out.append(u)
	return out


static func bench_units(run: RunState) -> Array:
	var out: Array = []
	for u: BattleUnit in run.roster:
		if not run.layout.has(u):
			out.append(u)
	return out


## Đặt `unit` vào ô `cell` (0 đến 11). Ô có quân thì hai quân đổi chỗ (quân kia về chỗ cũ của quân này, ô hoặc hàng chờ).
## Từ hàng chờ vào ô trống mà lưới đã đủ số ô ra trận thì bị từ chối.
static func move_to_cell(run: RunState, unit: BattleUnit, cell: int) -> int:
	if unit == null or not run.roster.has(unit) or cell < 0 or cell >= CELLS:
		return Result.INVALID
	if not _can_field(unit):
		return Result.CANNOT_FIELD
	var from := run.layout.find(unit)
	var other: BattleUnit = run.layout[cell]
	if other == unit:
		return Result.OK
	if from < 0:  # từ hàng chờ
		if other == null:
			if field_units(run).size() >= run.field_slots():
				return Result.FIELD_FULL
			run.layout[cell] = unit
		else:
			run.layout[cell] = unit  # quân ở ô đó xuống hàng chờ
	else:
		run.layout[from] = other  # null hoặc đổi chỗ
		run.layout[cell] = unit
	return Result.OK


## Đưa quân xuống hàng chờ (rút khỏi lưới).
static func to_bench(run: RunState, unit: BattleUnit) -> int:
	var c := run.layout.find(unit)
	if c < 0:
		return Result.OK if run.roster.has(unit) else Result.INVALID
	run.layout[c] = null
	return Result.OK


## Xếp tự động: bỏ hết và xếp lại các quân tốt nhất (vốn mực cao nhất, quân tầm gần đứng hàng trước) cho đủ số ô ra trận.
static func auto_arrange(run: RunState) -> void:
	run.layout.resize(CELLS)
	run.layout.fill(null)
	var pool: Array = []
	for u: BattleUnit in run.roster:
		if _can_field(u):
			pool.append(u)
	pool.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		return a.ink_value > b.ink_value if a.ink_value != b.ink_value else run.roster.find(a) < run.roster.find(b))
	var chosen: Array = pool.slice(0, run.field_slots())
	var order: Array = range(chosen.size())
	order.sort_custom(func(x: int, y: int) -> bool:
		var rx: int = chosen[x].attack_range
		var ry: int = chosen[y].attack_range
		return rx < ry if rx != ry else x < y)
	for slot in order.size():
		var v: Vector2i = FormationGrid.AUTO_ORDER[slot]
		run.layout[cell_index(v.x, v.y)] = chosen[order[slot]]


## Lưới chiến đấu dựng từ layout, đã đặt vị trí trên sân (dùng với RoomFlow.start_battle(enemies, false)).
static func build_grid(run: RunState) -> FormationGrid:
	var grid := FormationGrid.new(BattleUnit.Side.PLAYER)
	for c in CELLS:
		var u: BattleUnit = run.layout[c] if c < run.layout.size() else null
		if u != null:
			grid.place(u, c / FormationGrid.COLS, c % FormationGrid.COLS)
	grid.place_units_on_ground()
	return grid
