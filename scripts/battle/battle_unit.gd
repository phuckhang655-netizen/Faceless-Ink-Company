class_name BattleUnit
extends RefCounted
## Một quân đang tham gia trận: máu, sát thương nhận có tính giáp, hồi máu.

enum Side { PLAYER, ENEMY }

const MAX_DAMAGE_REDUCTION_FLOOR := 0.4
const MAX_DODGE := 0.5
const MAX_REFLECT := 0.5

var data: UnitData
## Đã nhận thưởng Nhân viên gương mẫu (+% máu và sát thương vĩnh viễn, không cộng dồn).
var exemplary: bool = false
var trait_id: String = ""   # bản tính thất đại tội (UnitTrait), rỗng nghĩa là chưa gán
var prefix: String = ""   # tiền tố địch tinh nhuệ (EliteAffix), rỗng nếu không có
## Bị thương (hợp đồng Bảo hiểm rủi ro): không ra trận, không gộp, bán lại 50% vốn.
var injured: bool = false
## Mặt nạ đang đeo (Mask) hoặc null; chỉ quân người chơi mới có.
var mask: Mask = null
var side: int  # giá trị của enum Side
var max_hp: float
var hp: float
var attack: float
var attack_speed: float
var attack_range: int
var armor: float
var energy: float = 0.0
var damage_dealt: float = 0.0   # tổng sát thương đã gây trong trận (thống kê cuối ván, không ảnh hưởng trận)
## Vốn mực của quân: mất khi quân chết, và là cơ sở tính phần thu hồi từ quân địch chết.
## Mặc định bằng giá gốc; về sau có thể cộng thêm (nâng ★, mặt nạ...).
var ink_value: int = 0
## Số sao (1 đến 3). Chỉ số đã được nhân hệ số sao lúc tạo quân.
var star: int = 1
## Hàng xuất phát trên lưới (0 là hàng trước); -1 nếu không xếp bằng FormationGrid. Luật boss dùng để chọn "một hàng".
var grid_row: int = -1
## Phần làm chậm cộng thêm của chiêu Điều khoản phụ (hiệp lực Pháp chế), ví dụ 0.15 là chậm thêm 15 điểm phần trăm.
var ultimate_slow_bonus: float = 0.0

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
## Né hoàn toàn một phần đòn đánh thường nhận vào (mặt nạ Bóng tối), tối đa 0.5.
var dodge_chance: float = 0.0
## Phản lại một phần sát thương đã nhận về kẻ vừa đánh (mặt nạ Gương), tối đa 0.5.
var reflect_ratio: float = 0.0
## Hệ số năng lượng chiêu cuối nhận vào (mặt nạ Ông chủ).
var energy_gain_scale: float = 1.0
## Đang ngủ: không di chuyển, không đánh (mặt nạ Ngủ gật).
var sleeping: bool = false
## Số đòn đánh sẽ bị chặn hoàn toàn (khiên của Thư ký Pháp chế).
var shield_charges: int = 0
## Các hiệu ứng có thời hạn đang tác dụng lên quân này (StatusEffect).
var effects: Array = []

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
	ink_value = p_data.gia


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
	# Mọi hiệu ứng giảm sát thương nhận vào cộng dồn tối đa 60%.
	var dealt := raw_damage * maxf(damage_taken_scale, MAX_DAMAGE_REDUCTION_FLOOR) * (1.0 - armor)
	hp = maxf(0.0, hp - dealt)
	return dealt


## Hồi máu, không vượt máu tối đa. Trả về lượng máu thực sự hồi được.
func heal(amount: float) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	return hp - before


## Đưa quân về trạng thái đầu trận: đầy máu (chỉ khi còn sống), hết năng lượng, hết hiệu ứng,
## hết khiên, bỏ mục tiêu. Hồi đánh do BattleRunner đặt sau khi gọi hàm này.
func begin_battle() -> void:
	clear_effects()
	if alive:
		hp = max_hp
	energy = 0.0
	damage_dealt = 0.0
	attack_cooldown = 0.0
	shield_charges = 0
	target = null
	forced_target = null


## Dọn trạng thái tạm thời khi trận kết thúc. Máu giữ nguyên để kết quả trận đọc được.
func end_battle() -> void:
	release_refs()
	energy = 0.0
	attack_cooldown = 0.0
	shield_charges = 0


## Cộng năng lượng chiêu cuối, không vượt mức tối đa.
func add_energy(amount: float, max_energy: float) -> void:
	energy = minf(max_energy, energy + amount * energy_gain_scale)


func has_effect(effect_id: String) -> bool:
	for e: StatusEffect in effects:
		if e.id == effect_id:
			return true
	return false


## Áp một hiệu ứng. Cùng id thì làm mới (hoàn lại hiệu ứng cũ rồi áp lại), không cộng dồn.
## Trả về false nếu hiệu ứng không hợp lệ.
func add_effect(effect: StatusEffect) -> bool:
	if effect.stat != "" and not StatusEffect.VALID_STATS.has(effect.stat):
		push_error("StatusEffect: hệ số không hợp lệ '%s'" % effect.stat)
		return false
	if effect.stat == "" and effect.taunt_source == null:
		push_error("StatusEffect: hiệu ứng '%s' không đổi gì cả" % effect.id)
		return false
	for old: StatusEffect in effects.duplicate():
		if old.id == effect.id:
			_revert_effect(old)
			effects.erase(old)
	if effect.stat != "":
		set(effect.stat, get(effect.stat) * effect.factor)
	else:
		forced_target = effect.taunt_source
	effects.append(effect)
	return true


## Giảm thời hạn các hiệu ứng, hoàn lại những cái đã hết hạn.
func tick_effects(dt: float) -> void:
	for e: StatusEffect in effects.duplicate():
		e.remaining -= dt
		if e.remaining <= 0.0:
			_revert_effect(e)
			effects.erase(e)


## Hoàn lại và xoá mọi hiệu ứng.
func clear_effects() -> void:
	for e: StatusEffect in effects:
		_revert_effect(e)
	effects.clear()


func _revert_effect(effect: StatusEffect) -> void:
	if effect.stat != "":
		if effect.factor != 0.0:
			set(effect.stat, get(effect.stat) / effect.factor)
	elif forced_target == effect.taunt_source:
		forced_target = null


## Gỡ mọi tham chiếu tới quân khác và hoàn lại hiệu ứng. Phải gọi cho từng quân khi trận kết thúc,
## vì hai quân nhắm vào nhau tạo vòng tham chiếu mà GDScript không tự giải phóng.
func release_refs() -> void:
	clear_effects()
	target = null
	forced_target = null


func hp_ratio() -> float:
	return hp / max_hp if max_hp > 0.0 else 0.0
