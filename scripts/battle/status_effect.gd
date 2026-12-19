class_name StatusEffect
extends RefCounted
## Hiệu ứng có thời hạn lên một quân: đổi một hệ số (nhân vào giá trị hiện có)
## hoặc khiêu khích (ép quân nhắm một mục tiêu).
## Hết hạn thì BattleUnit tự hoàn lại đúng thay đổi đã gây ra.

## Các hệ số của BattleUnit được phép đổi bằng hiệu ứng.
const VALID_STATS: PackedStringArray = [
	"attack_speed_scale",
	"damage_taken_scale",
	"move_speed_scale",
]

## Hiệu ứng cùng id không cộng dồn: thêm lại chỉ làm mới thời gian.
var id: String = ""
var remaining: float = 0.0
var stat: String = ""
var factor: float = 1.0
var taunt_source: BattleUnit = null


## Hiệu ứng đổi hệ số: stat_name nhân với factor trong duration giây.
static func stat_mod(p_id: String, stat_name: String, p_factor: float, duration: float) -> StatusEffect:
	var e := StatusEffect.new()
	e.id = p_id
	e.stat = stat_name
	e.factor = p_factor
	e.remaining = duration
	return e


## Hiệu ứng khiêu khích: quân bị ảnh hưởng buộc nhắm source trong duration giây.
static func taunt(p_id: String, source: BattleUnit, duration: float) -> StatusEffect:
	var e := StatusEffect.new()
	e.id = p_id
	e.taunt_source = source
	e.remaining = duration
	return e


func is_taunt() -> bool:
	return stat == "" and taunt_source != null
