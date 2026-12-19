class_name AbilityLibrary
extends RefCounted
## Chiêu cuối của từng quân. Mỗi chiêu là hàm tĩnh nhận (caster, ctx) và được
## đăng ký vào AbilityRegistry theo id quân bằng register_all().
## Các con số dưới đây khớp với mô phỏng cân bằng và mô tả trong data/units.json.

# --- Kế toán viên: Chốt sổ ---
const CHOT_SO_DAMAGE_TAKEN := 0.6   # giảm 40% sát thương nhận vào
const CHOT_SO_DURATION := 4.0

# --- Thủ quỹ: Hoàn ứng ---
const HOAN_UNG_HEAL_RATIO := 0.3    # hồi 30% máu tối đa

# --- Nhân viên Marketing: Chiến dịch ---
const CHIEN_DICH_ATTACK_SPEED := 1.3
const CHIEN_DICH_DURATION := 4.0
const CHIEN_DICH_TARGETS := 2

# --- Bảo vệ ca đêm: Chốt cổng ---
const CHOT_CONG_DURATION := 3.0


## Đăng ký mọi chiêu đã cài vào AbilityRegistry.
static func register_all() -> void:
	AbilityRegistry.register("ke_toan_vien", chot_so)
	AbilityRegistry.register("thu_quy", hoan_ung)
	AbilityRegistry.register("nhan_vien_marketing", chien_dich)
	AbilityRegistry.register("bao_ve_ca_dem", chot_cong)


## Chốt sổ: tự giảm 40% sát thương nhận vào trong 4 giây.
static func chot_so(caster: BattleUnit, _ctx: BattleContext) -> void:
	caster.add_effect(StatusEffect.stat_mod("chot_so", "damage_taken_scale", CHOT_SO_DAMAGE_TAKEN, CHOT_SO_DURATION))


## Hoàn ứng: hồi 30% máu tối đa cho đồng minh có tỉ lệ máu thấp nhất (có thể là chính mình).
static func hoan_ung(caster: BattleUnit, ctx: BattleContext) -> void:
	var weakest: BattleUnit = null
	var lowest := INF
	for a: BattleUnit in ctx.allies_of(caster):
		var ratio := a.hp_ratio()
		if ratio < lowest:
			lowest = ratio
			weakest = a
	if weakest != null:
		weakest.heal(weakest.max_hp * HOAN_UNG_HEAL_RATIO)


## Chiến dịch: tăng 30% tốc đánh trong 4 giây cho 2 đồng minh đứng gần nhất (không tính chính mình).
static func chien_dich(caster: BattleUnit, ctx: BattleContext) -> void:
	var allies := ctx.allies_of(caster, false)
	for a: BattleUnit in _nearest_n(caster.position, allies, CHIEN_DICH_TARGETS):
		a.add_effect(StatusEffect.stat_mod("chien_dich", "attack_speed_scale", CHIEN_DICH_ATTACK_SPEED, CHIEN_DICH_DURATION))


## Chốt cổng: buộc mọi kẻ địch còn sống nhắm vào mình trong 3 giây.
## Nhiều Bảo vệ cùng dùng thì người dùng sau cùng được ưu tiên (hiệu ứng cùng id làm mới).
static func chot_cong(caster: BattleUnit, ctx: BattleContext) -> void:
	for e: BattleUnit in ctx.enemies_of(caster):
		e.add_effect(StatusEffect.taunt("chot_cong", caster, CHOT_CONG_DURATION))


## Lấy tối đa n quân gần origin nhất. Bằng khoảng cách thì giữ thứ tự trong danh sách,
## nên kết quả luôn giống nhau mỗi lần chạy (sort_custom của GDScript không ổn định).
static func _nearest_n(origin: Vector2, candidates: Array, n: int) -> Array:
	var pool := candidates.duplicate()
	var out: Array = []
	while out.size() < n and not pool.is_empty():
		var best_index := 0
		var best_dist := INF
		for i in pool.size():
			var d: float = origin.distance_squared_to(pool[i].position)
			if d < best_dist:
				best_dist = d
				best_index = i
		out.append(pool[best_index])
		pool.remove_at(best_index)
	return out
