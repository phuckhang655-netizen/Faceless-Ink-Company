class_name UnitDatabase
extends RefCounted
## Kho dữ liệu quân, nạp từ data/units.json.

const DEFAULT_PATH := "res://data/units.json"
## Quân cấp từ mức này trở lên không bán trong cửa hàng.
const MAX_PURCHASABLE_TIER := 2

var units: Dictionary = {}   # id (String) -> UnitData
## Quân đặc biệt (boss, quân triệu hồi): không nằm trong units/ids()/cửa hàng/mô phỏng cân bằng.
var special: Dictionary = {}
var config: Dictionary = {}  # các hằng số trận đấu (energy_max, overtime_start_s...)


static func load_from_file(path: String = DEFAULT_PATH) -> UnitDatabase:
	var db := UnitDatabase.new()
	if not FileAccess.file_exists(path):
		push_error("UnitDatabase: không tìm thấy file %s" % path)
		return db
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("UnitDatabase: file %s không phải JSON object hợp lệ" % path)
		return db
	var root: Dictionary = parsed
	for entry in root.get("units", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var u := UnitData.from_dict(entry)
		if u == null:
			continue
		if db.units.has(u.id):
			push_error("UnitDatabase: id trùng '%s'" % u.id)
			continue
		db.units[u.id] = u
	for entry in root.get("special_units", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var su := UnitData.from_dict(entry)
		if su == null:
			continue
		if db.units.has(su.id) or db.special.has(su.id):
			push_error("UnitDatabase: id trùng '%s'" % su.id)
			continue
		db.special[su.id] = su
	for key in root.keys():
		if key != "units" and key != "special_units" and not String(key).begins_with("_"):
			db.config[key] = root[key]
	return db


func has_unit(id: String) -> bool:
	return units.has(id) or special.has(id)


## Tìm cả quân thường lẫn quân đặc biệt.
func get_unit(id: String) -> UnitData:
	if units.has(id):
		return units[id]
	return special.get(id, null)


func ids() -> Array:
	return units.keys()


func by_tier(tier: int) -> Array[UnitData]:
	var out: Array[UnitData] = []
	for u: UnitData in units.values():
		if u.cap == tier:
			out.append(u)
	return out


## Danh sách quân người chơi có thể mua trong cửa hàng.
func purchasable() -> Array[UnitData]:
	var out: Array[UnitData] = []
	for u: UnitData in units.values():
		if u.cap <= MAX_PURCHASABLE_TIER:
			out.append(u)
	return out
