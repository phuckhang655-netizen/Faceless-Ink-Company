class_name RunPlan
extends RefCounted
## Kế hoạch cả ván, sinh từ hạt giống ván. Mỗi ải có 5 đến 10 lớp (số lớp rút theo hạt giống trong khoảng
## layers_min/layers_max của ải). Lớp đầu luôn là một trận thường, lớp cuối luôn là boss. Các lớp giữa có 2 hoặc 3
## lối rẽ (loại phòng khác nhau, rút theo trọng số room_weights); người chơi chọn một. Lớp ngay trước boss luôn có phòng nghỉ.

const SALT_LAYERS := 77
const SALT_NODES := 88
const SALT_TYPE := 1

var rooms: Array = []   # mọi RoomSpec, theo thứ tự ải, lớp, lựa chọn
var _by_index: Dictionary = {}


## Số lớp của một ải (5 đến 10), cố định theo hạt giống.
static func layer_count(rules: RunRules, run_seed: int, stage: int) -> int:
	var sd := rules.stage(stage)
	var lo := clampi(int(sd.get("layers_min", RunRules.ROOMS_PER_STAGE)), RunRules.ROOMS_PER_STAGE, RunRules.MAX_LAYERS)
	var hi := clampi(int(sd.get("layers_max", lo)), lo, RunRules.MAX_LAYERS)
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run_seed, stage, SALT_LAYERS)
	return rng.randi_range(lo, hi)


## Số lối rẽ của một lớp: lớp đầu và lớp boss chỉ có 1, lớp giữa có 2 hoặc 3.
static func node_count(rules: RunRules, run_seed: int, stage: int, layer: int) -> int:
	var total := layer_count(rules, run_seed, stage)
	if layer <= 1 or layer >= total:
		return 1
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run_seed, stage * 100 + layer, SALT_NODES)
	return 3 if rng.randf() < 0.45 else 2


static func generate(rules: RunRules, run_seed: int) -> RunPlan:
	var plan := RunPlan.new()
	for st in range(1, RunRules.STAGE_COUNT + 1):
		var stage_data := rules.stage(st)
		var total := layer_count(rules, run_seed, st)
		for layer in range(1, total + 1):
			var n := node_count(rules, run_seed, st, layer)
			var types := _layer_types(rules, run_seed, st, layer, total, n)
			for c in n:
				var spec := RoomSpec.new()
				spec.stage = st
				spec.room = layer
				spec.choice = c
				spec.layers = total
				spec.index = RunState.index_of(st, layer, c)
				spec.seed = RunState.mix_seed(run_seed, spec.index)
				spec.stage_name = String(stage_data.get("name", ""))
				spec.type = types[c]
				if spec.type == RoomSpec.Type.ELITE:
					spec.wage_mult = rules.elite_wage_mult
				elif spec.type == RoomSpec.Type.BOSS:
					spec.wage_mult = rules.boss_wage_mult
					spec.boss_name = String(stage_data.get("boss", ""))
					spec.boss_rule = String(stage_data.get("boss_rule", ""))
				plan.rooms.append(spec)
				plan._by_index[spec.index] = spec
	return plan


## Loại phòng của từng lối rẽ trong một lớp (các loại khác nhau, rút theo trọng số).
static func _layer_types(rules: RunRules, run_seed: int, stage: int, layer: int, total: int, n: int) -> Array:
	if layer >= total:
		return [RoomSpec.Type.BOSS]
	if layer == 1:
		return [RoomSpec.Type.BATTLE]
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run_seed, RunState.index_of(stage, layer, 0), SALT_TYPE)
	var pool: Dictionary = rules.room_weights.duplicate()
	var out: Array = []
	if layer == total - 1:   # lớp trước boss: luôn có chỗ nghỉ chân
		out.append(RoomSpec.Type.REST)
		pool.erase("rest")
	while out.size() < n and not pool.is_empty():
		var t := _weighted_type(pool, rng)
		out.append(t)
		for k: String in pool.keys():
			if RoomSpec.TYPE_BY_NAME.get(k, -1) == t:
				pool.erase(k)
	# Sắp xếp để vị trí các lối rẽ không lộ quy luật rút (xáo theo dòng ngẫu nhiên của lớp).
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## Phòng theo mã (RunState.index_of); null nếu không có.
func get_room(index: int) -> RoomSpec:
	return _by_index.get(index, null)


func get_room_at(stage: int, room: int, choice: int = 0) -> RoomSpec:
	return get_room(RunState.index_of(stage, room, choice))


## Các lối rẽ của một lớp (RoomSpec).
func options(stage: int, room: int) -> Array:
	var out: Array = []
	for c in RunRules.MAX_NODES:
		var s := get_room_at(stage, room, c)
		if s != null:
			out.append(s)
	return out


## Chọn một loại phòng theo trọng số. Duyệt theo thứ tự khóa trong file nên kết quả ổn định.
static func _weighted_type(weights: Dictionary, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for k: String in weights:
		total += float(weights[k])
	var roll := rng.randf() * total
	var acc := 0.0
	var last := RoomSpec.Type.BATTLE
	for k: String in weights:
		if not RoomSpec.TYPE_BY_NAME.has(k):
			push_error("RunPlan: loại phòng lạ '%s'" % k)
			continue
		last = RoomSpec.TYPE_BY_NAME[k]
		acc += float(weights[k])
		if roll < acc:
			return last
	return last
