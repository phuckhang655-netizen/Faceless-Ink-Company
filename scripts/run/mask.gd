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


## Màu chữ biểu thị phẩm chất: Thường xám sáng, Hiếm xanh dương, Truyền thuyết cam vàng.
const QUALITY_COLORS: Array[Color] = [Color(0.80, 0.80, 0.78), Color(0.35, 0.68, 1.0), Color(1.0, 0.62, 0.15)]


static func color_of(q: int) -> Color:
	return QUALITY_COLORS[clampi(q, 0, QUALITY_COLORS.size() - 1)]


func quality_color() -> Color:
	return color_of(quality)


func quality_name() -> String:
	return QUALITY_NAMES[quality]


## Hệ số sức mạnh hiệu ứng của chất lượng này (×1,0 / ×1,5 / ×2,2).
func power(rules: RunRules) -> float:
	return float(rules.masks["power"][quality])
