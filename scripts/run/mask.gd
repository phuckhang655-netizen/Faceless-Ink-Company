class_name Mask
extends RefCounted
## Một mặt nạ đã chế: loại (id khớp data/masks.json) và chất lượng.

enum Quality { NORMAL, RARE, LEGENDARY }

const QUALITY_NAMES: PackedStringArray = ["Thường", "Hiếm", "Truyền thuyết"]

var id: String = ""
var quality: int = Quality.NORMAL  # giá trị của enum Quality


func _init(p_id: String = "", p_quality: int = Quality.NORMAL) -> void:
	id = p_id
	quality = p_quality


func quality_name() -> String:
	return QUALITY_NAMES[quality]


## Hệ số sức mạnh hiệu ứng của chất lượng này (×1,0 / ×1,5 / ×2,2).
func power(rules: RunRules) -> float:
	return float(rules.masks["power"][quality])
