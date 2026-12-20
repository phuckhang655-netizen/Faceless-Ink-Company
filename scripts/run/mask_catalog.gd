class_name MaskCatalog
extends RefCounted
## Danh sách 12 loại mặt nạ (và bản vẽ tương ứng), nạp từ data/masks.json.

const DEFAULT_PATH := "res://data/masks.json"

var masks: Dictionary = {}  # id -> {id, ten, mo_ta}
var order: Array = []


static func load_from_file(path: String = DEFAULT_PATH) -> MaskCatalog:
	var c := MaskCatalog.new()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MaskCatalog: không đọc được %s" % path)
		return c
	for e in parsed.get("masks", []):
		if typeof(e) == TYPE_DICTIONARY and e.has("id"):
			c.masks[e["id"]] = e
			c.order.append(e["id"])
	return c


func has(id: String) -> bool:
	return masks.has(id)


func ids() -> Array:
	return order.duplicate()


func display_name(id: String) -> String:
	return str(masks.get(id, {}).get("ten", id))
