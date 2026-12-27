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

# --- Bảo vệ tuần tra: Tuần tra ---
const TUAN_TRA_DAMAGE_MULTIPLIER := 3.0
const TUAN_TRA_STAND_OFF := 0.5  # khoảng cách đứng cách mục tiêu sau khi lao tới

# --- Chuyên viên Truyền thông: Phủ sóng ---
const PHU_SONG_DAMAGE_MULTIPLIER := 1.5
const PHU_SONG_TARGETS := 3

# --- Luật sư: Điều khoản phụ ---
const DIEU_KHOAN_PHU_SLOW := 0.7  # chậm 30%, áp cho cả di chuyển lẫn tốc đánh
const DIEU_KHOAN_PHU_DURATION := 3.0

# --- Quân cấp 3 ---
const QUYET_TOAN_HEAL_RATIO := 0.15
const TRAN_AP_ATTACK_SPEED := 1.5
const TRAN_AP_DAMAGE_TAKEN := 0.8
const TRAN_AP_DURATION := 5.0
const BAO_QUANG_CAO_DAMAGE_MULTIPLIER := 1.0
const LENH_CAM_ATTACK_SPEED := 0.4  # giảm 60% tốc đánh
const LENH_CAM_DURATION := 4.0
const LENH_CAM_TARGETS := 2


## Đăng ký mọi chiêu đã cài vào AbilityRegistry.
static func register_all() -> void:
	AbilityRegistry.register("ke_toan_vien", chot_so)
	AbilityRegistry.register("thu_quy", hoan_ung)
	AbilityRegistry.register("nhan_vien_marketing", chien_dich)
	AbilityRegistry.register("bao_ve_ca_dem", chot_cong)
	AbilityRegistry.register("bao_ve_tuan_tra", tuan_tra)
	AbilityRegistry.register("chuyen_vien_truyen_thong", phu_song)
	AbilityRegistry.register("luat_su", dieu_khoan_phu)
	AbilityRegistry.register("thu_ky_phap_che", cong_chung)
	AbilityRegistry.register("ke_toan_truong", quyet_toan)
	AbilityRegistry.register("doi_truong_bao_ve", tran_ap)
	AbilityRegistry.register("giam_doc_marketing", bao_quang_cao)
	AbilityRegistry.register("truong_phong_phap_che", lenh_cam)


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


## Tuần tra: lao tới kẻ địch xa nhất (tức thì), đứng cách 0,5 rồi gây 3 lần sát thương.
## Bằng khoảng cách thì chọn kẻ địch đứng trước trong danh sách.
static func tuan_tra(caster: BattleUnit, ctx: BattleContext) -> void:
	var far: BattleUnit = null
	var far_dist := -1.0
	for e: BattleUnit in ctx.enemies_of(caster):
		var d := caster.position.distance_squared_to(e.position)
		if d > far_dist:
			far_dist = d
			far = e
	if far == null:
		return
	var offset := caster.position - far.position
	var dir := Vector2(-1.0, 0.0) if caster.side == BattleUnit.Side.PLAYER else Vector2(1.0, 0.0)
	if offset.length() > 0.0001:
		dir = offset.normalized()
	caster.position = far.position + dir * TUAN_TRA_STAND_OFF
	caster.target = far
	BattleCombat.ability_damage(far, caster.attack * TUAN_TRA_DAMAGE_MULTIPLIER, ctx, caster)


## Phủ sóng: bắn 3 kẻ địch gần nhất, mỗi mục tiêu 1,5 lần sát thương.
static func phu_song(caster: BattleUnit, ctx: BattleContext) -> void:
	for e: BattleUnit in _nearest_n(caster.position, ctx.enemies_of(caster), PHU_SONG_TARGETS):
		BattleCombat.ability_damage(e, caster.attack * PHU_SONG_DAMAGE_MULTIPLIER, ctx, caster)


## Điều khoản phụ: làm chậm 30% mọi kẻ địch trong 3 giây, cả di chuyển lẫn tốc đánh.
## Nhiều Luật sư cùng dùng không cộng dồn (hiệu ứng cùng id chỉ làm mới).
static func dieu_khoan_phu(caster: BattleUnit, ctx: BattleContext) -> void:
	var slow := maxf(DIEU_KHOAN_PHU_SLOW - caster.ultimate_slow_bonus, 0.1)
	for e: BattleUnit in ctx.enemies_of(caster):
		e.add_effect(StatusEffect.stat_mod("dieu_khoan_phu_di_chuyen", "move_speed_scale", slow, DIEU_KHOAN_PHU_DURATION))
		e.add_effect(StatusEffect.stat_mod("dieu_khoan_phu_danh", "attack_speed_scale", slow, DIEU_KHOAN_PHU_DURATION))


## Công chứng: cho một đồng minh ngẫu nhiên (có thể là chính mình) một khiên chặn 1 đòn.
## Chọn bằng bộ số ngẫu nhiên có hạt giống của trận nên kết quả lặp lại được.
static func cong_chung(caster: BattleUnit, ctx: BattleContext) -> void:
	var allies := ctx.allies_of(caster)
	if allies.is_empty():
		return
	var pick: BattleUnit = allies[ctx.rng.randi_range(0, allies.size() - 1)]
	pick.shield_charges = maxi(pick.shield_charges, 1)


## Quyết toán: hồi 15% máu tối đa cho mọi đồng minh còn sống, kể cả người thi triển.
static func quyet_toan(caster: BattleUnit, ctx: BattleContext) -> void:
	for a: BattleUnit in ctx.allies_of(caster):
		a.heal(a.max_hp * QUYET_TOAN_HEAL_RATIO)


## Trấn áp: tự tăng 50% tốc đánh và giảm 20% sát thương nhận vào trong 5 giây.
static func tran_ap(caster: BattleUnit, _ctx: BattleContext) -> void:
	caster.add_effect(StatusEffect.stat_mod("tran_ap_danh", "attack_speed_scale", TRAN_AP_ATTACK_SPEED, TRAN_AP_DURATION))
	caster.add_effect(StatusEffect.stat_mod("tran_ap_giap", "damage_taken_scale", TRAN_AP_DAMAGE_TAKEN, TRAN_AP_DURATION))


## Bão quảng cáo: bắn mọi kẻ địch còn sống, mỗi mục tiêu 1 lần sát thương.
static func bao_quang_cao(caster: BattleUnit, ctx: BattleContext) -> void:
	for e: BattleUnit in ctx.enemies_of(caster):
		BattleCombat.ability_damage(e, caster.attack * BAO_QUANG_CAO_DAMAGE_MULTIPLIER, ctx, caster)


## Lệnh cấm: 2 kẻ địch có sát thương cao nhất bị giảm 60% tốc đánh trong 4 giây.
## Bằng sát thương thì chọn kẻ đứng trước trong danh sách (kết quả luôn lặp lại được).
static func lenh_cam(caster: BattleUnit, ctx: BattleContext) -> void:
	var pool := ctx.enemies_of(caster)
	for _i in LENH_CAM_TARGETS:
		var best: BattleUnit = null
		for e: BattleUnit in pool:
			if best == null or e.attack > best.attack:
				best = e
		if best == null:
			return
		best.add_effect(StatusEffect.stat_mod("lenh_cam", "attack_speed_scale", LENH_CAM_ATTACK_SPEED, LENH_CAM_DURATION))
		pool.erase(best)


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
