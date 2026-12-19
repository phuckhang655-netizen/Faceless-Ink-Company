class_name BattleUnit
extends RefCounted
## Một quân đang tham gia trận: máu, sát thương nhận có tính giáp, hồi máu.

enum Side { PLAYER, ENEMY }

var data: UnitData
var side: int  # giá trị của enum Side
var max_hp: float
var hp: float
var attack: float
var attack_speed: float
var attack_range: int
var armor: float
var energy: float = 0.0

var alive: bool:
	get:
		return hp > 0.0


## p_power_scale nhân máu và sát thương (dùng cho hệ số theo ải hoặc quân ★2).
func _init(p_data: UnitData, p_side: int, p_power_scale: float = 1.0) -> void:
	data = p_data
	side = p_side
	max_hp = p_data.mau * p_power_scale
	hp = max_hp
	attack = p_data.sat_thuong * p_power_scale
	attack_speed = p_data.toc_danh
	attack_range = p_data.tam_danh
	armor = p_data.giap


## Nhận sát thương thô, trừ giáp rồi trừ máu. Trả về sát thương thực tế đã gây.
func take_damage(raw_damage: float) -> float:
	if not alive or raw_damage <= 0.0:
		return 0.0
	var dealt := raw_damage * (1.0 - armor)
	hp = maxf(0.0, hp - dealt)
	return dealt


## Hồi máu, không vượt máu tối đa. Trả về lượng máu thực sự hồi được.
func heal(amount: float) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	return hp - before


func hp_ratio() -> float:
	return hp / max_hp if max_hp > 0.0 else 0.0
