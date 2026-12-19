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

## Vị trí trên mặt sàn: x là chiều ngang sân, y là chiều sâu cảnh (trục z của 3D).
var position: Vector2 = Vector2.ZERO
var target: BattleUnit = null
## Khi bị khiêu khích, quân buộc phải nhắm mục tiêu này (null nếu không bị).
var forced_target: BattleUnit = null
## Hệ số tốc độ di chuyển (hiệu ứng làm chậm sẽ giảm xuống dưới 1.0).
var move_speed_scale: float = 1.0

## Thời gian còn lại tới đòn đánh kế tiếp (giây). Chỉ giảm khi đang trong tầm đánh.
var attack_cooldown: float = 0.0
## Hệ số tốc đánh (buff tăng trên 1.0, làm chậm giảm dưới 1.0).
var attack_speed_scale: float = 1.0
## Hệ số sát thương nhận vào (ví dụ giảm 40% thì còn 0.6).
var damage_taken_scale: float = 1.0
## Số đòn đánh sẽ bị chặn hoàn toàn (khiên của Thư ký Pháp chế).
var shield_charges: int = 0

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


## Tốc đánh hiện tại (đòn mỗi giây) sau khi tính buff hoặc làm chậm.
func current_attack_speed() -> float:
	return attack_speed * attack_speed_scale


## Nhận sát thương thô. Khiên chặn hoàn toàn một đòn; nếu không thì
## sát thương thực = thô × hệ số nhận đòn × (1 - giáp). Trả về sát thương thực tế đã gây.
func take_damage(raw_damage: float) -> float:
	if not alive or raw_damage <= 0.0:
		return 0.0
	if shield_charges > 0:
		shield_charges -= 1
		return 0.0
	var dealt := raw_damage * damage_taken_scale * (1.0 - armor)
	hp = maxf(0.0, hp - dealt)
	return dealt


## Hồi máu, không vượt máu tối đa. Trả về lượng máu thực sự hồi được.
func heal(amount: float) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	return hp - before


## Gỡ mọi tham chiếu tới quân khác. Phải gọi cho từng quân khi trận kết thúc,
## vì hai quân nhắm vào nhau tạo vòng tham chiếu mà GDScript không tự giải phóng.
func release_refs() -> void:
	target = null
	forced_target = null


func hp_ratio() -> float:
	return hp / max_hp if max_hp > 0.0 else 0.0
