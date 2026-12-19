class_name BattleConfig
extends RefCounted
## Các hằng số của trận đấu, đọc từ phần cấu hình trong data/units.json.

const DEFAULT_ENERGY_MAX := 100.0
const DEFAULT_ENERGY_PER_ATTACK := 10.0
const DEFAULT_ENERGY_PER_HIT_TAKEN := 5.0

var energy_max: float = DEFAULT_ENERGY_MAX
var energy_per_attack: float = DEFAULT_ENERGY_PER_ATTACK
var energy_per_hit_taken: float = DEFAULT_ENERGY_PER_HIT_TAKEN
var overtime_start_s: float = 40.0
var overtime_step_s: float = 5.0
var overtime_damage_step: float = 0.10
var match_time_limit_s: float = 60.0


## Tạo cấu hình từ dictionary (thường là UnitDatabase.config). Trường thiếu giữ giá trị mặc định.
static func from_dict(d: Dictionary) -> BattleConfig:
	var c := BattleConfig.new()
	c.energy_max = float(d.get("energy_max", c.energy_max))
	c.energy_per_attack = float(d.get("energy_per_attack", c.energy_per_attack))
	c.energy_per_hit_taken = float(d.get("energy_per_hit_taken", c.energy_per_hit_taken))
	c.overtime_start_s = float(d.get("overtime_start_s", c.overtime_start_s))
	c.overtime_step_s = float(d.get("overtime_step_s", c.overtime_step_s))
	c.overtime_damage_step = float(d.get("overtime_damage_step", c.overtime_damage_step))
	c.match_time_limit_s = float(d.get("match_time_limit_s", c.match_time_limit_s))
	return c


## Hệ số sát thương chung theo thời gian trận. Đến hết giây overtime_start_s là 1,0;
## sau đó cứ mỗi overtime_step_s giây lại cộng thêm overtime_damage_step
## (với cấu hình mặc định: 1,1 từ giây 40, 1,2 từ giây 45, ..., 1,5 từ giây 60).
func overtime_multiplier(time: float) -> float:
	if time <= overtime_start_s or overtime_step_s <= 0.0:
		return 1.0
	var steps := int(floor((time - overtime_start_s) / overtime_step_s)) + 1
	return 1.0 + overtime_damage_step * steps
