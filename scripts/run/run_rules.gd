class_name RunRules
extends RefCounted
## Luật chạy một ván, nạp từ data/run_rules.json: tiền khởi đầu, máu, bảng số liệu theo ải.

const DEFAULT_PATH := "res://data/run_rules.json"
const STAGE_COUNT := 5
const ROOMS_PER_STAGE := 5   # số phòng tối thiểu của một ải (ải thật có 5 đến 10 lớp, xem RunPlan.layer_count)
const MAX_LAYERS := 10       # số lớp tối đa của một ải
const MAX_NODES := 3         # số lựa chọn tối đa ở mỗi lớp

var start_ink: int = 150
var max_hp: int = 100
var wage_debt: int = 4000
var bench_size: int = 5
var shop_offer_size: int = 5
var shop_reroll_cost: int = 15
var shop_reroll_step: int = 5    # mỗi lần làm mới ở cùng phòng đắt thêm
var shop_reroll_max: int = 50
var field_slots_max: int = 8
var sell_ratio: float = 0.7
## Hệ số máu và sát thương theo sao: chỉ số 0 là ★1, 1 là ★2, 2 là ★3 (★3 = 1.8² là giả định).
var star_multipliers: Array = [1.0, 1.8, 3.24]
var recovery_min: float = 0.15
var recovery_max: float = 0.25
var elite_wage_mult: float = 1.5
var boss_wage_mult: float = 2.0
var lose_hp_per_surviving_enemy: int = 2
## Số quân địch = số ô ra trận của ải trừ 1, cộng thêm ở phòng tinh nhuệ và boss.
var enemy_elite_extra: int = 1
var enemy_boss_extra: int = 0  # quân hộ tống thêm ở phòng boss; chưa tính chính boss
## Khi mất mực, tỉ lệ mất lấy ngẫu nhiên đều trong [min_fraction × trần, trần] của ải (giả định, GDD chỉ ghi trần).
var ink_loss_min_fraction: float = 0.5
## Trọng số loại phòng ở các lớp lối rẽ (không tính lớp đầu và lớp boss).
var room_weights: Dictionary = {}
var room3_weights: Dictionary = {}  # tên loại phòng -> trọng số
var room4_weights: Dictionary = {}
## Ống tiêm, máy nước, phòng nghỉ (mục 7 GDD); giá trị mặc định khớp file JSON.
var syringe: Dictionary = {"recovery": 0.45, "hp_loss_min": 0.05, "hp_loss_max": 0.15, "per_stage_gain": 1, "hold_max": 2, "excess_ink": 40, "drop_elite": 0.4, "drop_boss": 0.5}
var water_machine: Dictionary = {"price_min": 8, "price_max": 10, "max_hp_per_visit": 25}
var rest_room: Dictionary = {"rate_min": 1, "rate_max": 5, "max_hp_per_visit": 20, "hp_floor": 10}
## Bản vẽ và mặt nạ (mục 8 GDD). quality_bands: độ mòn tối đa của dải và xác suất [Thường, Hiếm, Truyền thuyết] (tổng 100).
var masks: Dictionary = {"craft_cost": 50, "wear_add": [10, 20, 35], "power": [1.0, 1.5, 2.2], "repair_cost_per_10": 6, "inventory_max": 6, "swap_cost": 10, "quality_bands": []}
## Hợp đồng quỷ (mục 9, 18 GDD): số hợp đồng rút, trần ô thêm, và tham số từng hợp đồng.
var contracts: Dictionary = {}
## Sự kiện (mục 15 GDD): tham số từng sự kiện.
var events: Dictionary = {}
## Phần thưởng Elite/Boss (mục 16) và Chợ đen.
var rewards: Dictionary = {"elite_blueprint": 0.7, "offer_size": 3, "fallback_ink": 80}
var black_market: Dictionary = {"unit_slots": 3, "unit_discount": 0.3, "blueprint_price": 150, "syringe_price": 120}
var stages: Array = []              # mỗi phần tử là Dictionary của một ải
var valid: bool = false
## Độ khó đang áp dụng (Difficulty), đặt trước khi tạo hoặc nạp một ván.
var difficulty: int = 0


static func load_from_file(path: String = DEFAULT_PATH) -> RunRules:
	var rules := RunRules.new()
	if not FileAccess.file_exists(path):
		push_error("RunRules: không tìm thấy file %s" % path)
		return rules
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("RunRules: file %s không phải JSON object hợp lệ" % path)
		return rules
	return from_dict(parsed)


static func from_dict(d: Dictionary) -> RunRules:
	var r := RunRules.new()
	r.start_ink = int(d.get("start_ink", r.start_ink))
	r.max_hp = int(d.get("max_hp", r.max_hp))
	r.wage_debt = int(d.get("wage_debt", r.wage_debt))
	r.bench_size = int(d.get("bench_size", r.bench_size))
	r.shop_offer_size = int(d.get("shop_offer_size", r.shop_offer_size))
	r.shop_reroll_cost = int(d.get("shop_reroll_cost", r.shop_reroll_cost))
	r.shop_reroll_step = int(d.get("shop_reroll_step", r.shop_reroll_step))
	r.shop_reroll_max = int(d.get("shop_reroll_max", r.shop_reroll_max))
	r.field_slots_max = int(d.get("field_slots_max", r.field_slots_max))
	r.sell_ratio = float(d.get("sell_ratio", r.sell_ratio))
	r.star_multipliers = d.get("star_multipliers", r.star_multipliers)
	r.recovery_min = float(d.get("recovery_min", r.recovery_min))
	r.recovery_max = float(d.get("recovery_max", r.recovery_max))
	r.elite_wage_mult = float(d.get("elite_wage_mult", r.elite_wage_mult))
	r.boss_wage_mult = float(d.get("boss_wage_mult", r.boss_wage_mult))
	r.lose_hp_per_surviving_enemy = int(d.get("lose_hp_per_surviving_enemy", r.lose_hp_per_surviving_enemy))
	r.ink_loss_min_fraction = float(d.get("ink_loss_min_fraction", r.ink_loss_min_fraction))
	r.enemy_elite_extra = int(d.get("enemy_elite_extra", r.enemy_elite_extra))
	r.enemy_boss_extra = int(d.get("enemy_boss_extra", r.enemy_boss_extra))
	r.room_weights = d.get("room_weights", {})
	r.room3_weights = d.get("room3_weights", {})
	r.room4_weights = d.get("room4_weights", {})
	r.syringe = d.get("syringe", r.syringe)
	r.water_machine = d.get("water_machine", r.water_machine)
	r.rest_room = d.get("rest_room", r.rest_room)
	r.masks = d.get("masks", r.masks)
	r.contracts = d.get("contracts", {})
	r.events = d.get("events", {})
	r.rewards = d.get("rewards", r.rewards)
	r.black_market = d.get("black_market", r.black_market)
	r.stages = d.get("stages", [])
	r.valid = r.stages.size() == STAGE_COUNT and not r.room_weights.is_empty()
	if not r.valid:
		push_error("RunRules: cần đủ %d ải và bảng trọng số loại phòng (room_weights)" % STAGE_COUNT)
	return r


## Dữ liệu của một ải (1 đến 5).
func stage(n: int) -> Dictionary:
	return stages[clampi(n, 1, STAGE_COUNT) - 1]


func base_wage(stage_n: int) -> int:
	return int(stage(stage_n).get("base_wage", 0))


func enemy_power(stage_n: int) -> float:
	return float(stage(stage_n).get("enemy_power", 1.0)) * Difficulty.factor(difficulty, "power")


## Số ô ra trận: 4 ở ải 1, mỗi ải thêm 1, tối đa field_slots_max.
func field_slots(stage_n: int, extra: int = 0) -> int:
	return mini(3 + clampi(stage_n, 1, STAGE_COUNT) + maxi(extra, 0), field_slots_max)


func max_star() -> int:
	return star_multipliers.size()


func star_multiplier(star: int) -> float:
	return float(star_multipliers[clampi(star, 1, max_star()) - 1])
