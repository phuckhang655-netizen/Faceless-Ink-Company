class_name BattleContext
extends RefCounted
## Trạng thái chung của một trận đang chạy: danh sách quân của cả hai phe, cấu hình,
## đồng hồ, hệ số sát thương chung và bộ số ngẫu nhiên có hạt giống (để trận lặp lại được).
## Các chiêu cuối dùng đối tượng này để tìm đồng minh, kẻ địch và gây hiệu ứng.

var config: BattleConfig
var units: Array = []
var time: float = 0.0
## Hệ số sát thương chung của trận (luật quá giờ sẽ đặt ở đây). Áp lên đòn thường lẫn chiêu cuối.
var damage_multiplier: float = 1.0
var rng := RandomNumberGenerator.new()
## Khóa chiêu cuối của một phe tới thời điểm nhất định (luật boss Thủ thư). -1 nghĩa là không khóa.
var ultimate_lock_side: int = -1
var ultimate_lock_until: float = 0.0
## Mặt nạ bị vô hiệu trong trận (luật boss Tổng biên tập). Hệ thống mặt nạ ở giai đoạn 3 đọc cờ này.
var masks_disabled: bool = false


func _init(p_config: BattleConfig = null, p_seed: int = 0) -> void:
	config = p_config if p_config != null else BattleConfig.new()
	rng.seed = p_seed


## Chiêu cuối của quân này đang bị khóa không.
func ultimates_locked(unit: BattleUnit) -> bool:
	return ultimate_lock_side == unit.side and time < ultimate_lock_until


func add_unit(unit: BattleUnit) -> void:
	if unit != null and not units.has(unit):
		units.append(unit)


## Kẻ địch còn sống của quân này, theo thứ tự đã thêm vào trận.
func enemies_of(unit: BattleUnit) -> Array:
	var out: Array = []
	for u: BattleUnit in units:
		if u.alive and u.side != unit.side:
			out.append(u)
	return out


## Đồng minh còn sống của quân này (mặc định tính cả chính nó).
func allies_of(unit: BattleUnit, include_self: bool = true) -> Array:
	var out: Array = []
	for u: BattleUnit in units:
		if u.alive and u.side == unit.side and (include_self or u != unit):
			out.append(u)
	return out


## Tiến đồng hồ trận và hạn của mọi hiệu ứng đang có trên quân còn sống.
func advance(dt: float) -> void:
	time += dt
	for u: BattleUnit in units:
		if u.alive:
			u.tick_effects(dt)


## Gỡ tham chiếu của mọi quân và xoá danh sách. Gọi khi trận kết thúc.
func release() -> void:
	for u: BattleUnit in units:
		u.release_refs()
	units.clear()
