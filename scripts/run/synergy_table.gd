class_name SynergyTable
extends RefCounted
## Bảng hiệp lực phòng ban, nạp từ data/synergies.json.

const DEFAULT_PATH := "res://data/synergies.json"

var by_department: Dictionary = {}  # tên phòng ban -> mảng mốc (đã sắp theo count tăng dần)


static func load_from_file(path: String = DEFAULT_PATH) -> SynergyTable:
	var t := SynergyTable.new()
	if not FileAccess.file_exists(path):
		push_error("SynergyTable: không tìm thấy file %s" % path)
		return t
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SynergyTable: file %s không hợp lệ" % path)
		return t
	for entry in (parsed as Dictionary).get("synergies", []):
		var tiers: Array = entry.get("tiers", []).duplicate()
		tiers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["count"]) < int(b["count"]))
		t.by_department[String(entry["department"])] = tiers
	return t


## Mốc cao nhất đạt được với `count` quân, hoặc mảng rỗng nếu chưa đạt mốc nào.
func tier_for(department: String, count: int) -> Dictionary:
	var best: Dictionary = {}
	for tier: Dictionary in by_department.get(department, []):
		if count >= int(tier["count"]):
			best = tier
	return best
