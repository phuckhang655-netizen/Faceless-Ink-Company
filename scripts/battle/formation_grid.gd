class_name FormationGrid
extends RefCounted
## Lưới đội hình của một phe: 4 hàng × 3 cột.
## Hàng 0 là hàng trước (gần đối thủ nhất), hàng 3 là hàng sau cùng.
## Cột 0 đến 2 trải ngang theo chiều sâu cảnh (trục z).

const ROWS := 4
const COLS := 3
const FRONT_OFFSET := 1.5  # khoảng cách từ giữa sân tới hàng trước
const ROW_SPACING := 1.2
const COL_SPACING := 1.6

## Thứ tự lấp ô khi xếp tự động: hàng trước giữa, hai bên, rồi lùi dần ra sau. Vector2i(hàng, cột).
const AUTO_ORDER: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, 0), Vector2i(0, 2),
	Vector2i(1, 1), Vector2i(1, 0), Vector2i(1, 2),
	Vector2i(2, 1), Vector2i(2, 0), Vector2i(2, 2),
	Vector2i(3, 1), Vector2i(3, 0), Vector2i(3, 2),
]

var side: int  # giá trị của BattleUnit.Side
var _cells: Array = []  # ROWS * COLS phần tử, mỗi phần tử là BattleUnit hoặc null


func _init(p_side: int) -> void:
	side = p_side
	_cells.resize(ROWS * COLS)
	_cells.fill(null)


func in_bounds(row: int, col: int) -> bool:
	return row >= 0 and row < ROWS and col >= 0 and col < COLS


func get_unit(row: int, col: int) -> BattleUnit:
	if not in_bounds(row, col):
		return null
	return _cells[row * COLS + col]


## Đặt quân vào ô. Trả về false nếu ô ngoài lưới, ô đã có quân, hoặc quân đã nằm trong lưới.
func place(unit: BattleUnit, row: int, col: int) -> bool:
	if unit == null or not in_bounds(row, col):
		return false
	if _cells[row * COLS + col] != null:
		return false
	if find(unit) != Vector2i(-1, -1):
		return false
	_cells[row * COLS + col] = unit
	return true


## Lấy quân ra khỏi ô và trả về quân đó (null nếu ô trống).
func remove_at(row: int, col: int) -> BattleUnit:
	if not in_bounds(row, col):
		return null
	var unit: BattleUnit = _cells[row * COLS + col]
	_cells[row * COLS + col] = null
	return unit


## Trả về Vector2i(row, col) của quân, hoặc (-1, -1) nếu không có trong lưới.
func find(unit: BattleUnit) -> Vector2i:
	for i in _cells.size():
		if _cells[i] == unit and unit != null:
			return Vector2i(i / COLS, i % COLS)
	return Vector2i(-1, -1)


func units() -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for cell in _cells:
		if cell != null:
			out.append(cell)
	return out


func count() -> int:
	return units().size()


func clear() -> void:
	_cells.fill(null)


## Vị trí 3D của ô. Phe người chơi đứng bên trái (x âm), phe địch bên phải (x dương).
func cell_to_world(row: int, col: int) -> Vector3:
	var dir := -1.0 if side == BattleUnit.Side.PLAYER else 1.0
	return Vector3(dir * (FRONT_OFFSET + row * ROW_SPACING), 0.0, (col - 1) * COL_SPACING)


## Vị trí của ô trên mặt sàn (x, z) dưới dạng Vector2, dùng làm vị trí xuất phát của quân.
func cell_to_ground(row: int, col: int) -> Vector2:
	var w := cell_to_world(row, col)
	return Vector2(w.x, w.z)


## Đặt mọi quân trong lưới về vị trí xuất phát theo ô của chúng. Gọi trước mỗi trận,
## vì quân đã di chuyển khỏi ô ở trận trước.
func place_units_on_ground() -> void:
	for i in _cells.size():
		var u: BattleUnit = _cells[i]
		if u != null:
			u.grid_row = floori(float(i) / COLS)
			u.position = cell_to_ground(u.grid_row, i % COLS)


## Xếp tự động: quân tầm đánh ngắn đứng hàng trước, quân tầm xa đứng sau (cùng tầm thì giữ thứ tự cũ),
## rồi đặt vị trí trên mặt sàn. Trả về lưới; quân vượt quá 12 ô bị bỏ qua.
static func auto_layout(units: Array, p_side: int) -> FormationGrid:
	var order: Array = range(units.size())
	order.sort_custom(func(x: int, y: int) -> bool:
		var rx: int = units[x].attack_range
		var ry: int = units[y].attack_range
		return rx < ry if rx != ry else x < y)
	var grid := FormationGrid.new(p_side)
	for slot in mini(order.size(), AUTO_ORDER.size()):
		grid.place(units[order[slot]], AUTO_ORDER[slot].x, AUTO_ORDER[slot].y)
	grid.place_units_on_ground()
	return grid
