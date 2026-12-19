class_name RunPlan
extends RefCounted
## Kế hoạch cả ván: 25 phòng (5 ải × 5 phòng) sinh ra từ hạt giống ván theo luật của GDD.
##   Phòng 1: trận thường. Phòng 2: tinh nhuệ. Phòng 3: máy nước / sự kiện / cửa hàng đặc biệt
##   (theo trọng số). Phòng 4: trận thường hoặc phòng nghỉ (theo trọng số). Phòng 5: boss.

var rooms: Array = []  # 25 RoomSpec


static func generate(rules: RunRules, run_seed: int) -> RunPlan:
	var plan := RunPlan.new()
	for st in range(1, RunRules.STAGE_COUNT + 1):
		var stage_data := rules.stage(st)
		for rm in range(1, RunRules.ROOMS_PER_STAGE + 1):
			var spec := RoomSpec.new()
			spec.stage = st
			spec.room = rm
			spec.index = (st - 1) * RunRules.ROOMS_PER_STAGE + (rm - 1)
			spec.seed = RunState.mix_seed(run_seed, spec.index)
			spec.stage_name = String(stage_data.get("name", ""))
			# Loại phòng lấy từ dòng ngẫu nhiên riêng (muối 1), tách khỏi hạt giống trận.
			var rng := RandomNumberGenerator.new()
			rng.seed = RunState.mix_seed(run_seed, spec.index, 1)
			match rm:
				1:
					spec.type = RoomSpec.Type.BATTLE
				2:
					spec.type = RoomSpec.Type.ELITE
					spec.wage_mult = rules.elite_wage_mult
				3:
					spec.type = _weighted_type(rules.room3_weights, rng)
				4:
					spec.type = _weighted_type(rules.room4_weights, rng)
				5:
					spec.type = RoomSpec.Type.BOSS
					spec.wage_mult = rules.boss_wage_mult
					spec.boss_name = String(stage_data.get("boss", ""))
					spec.boss_rule = String(stage_data.get("boss_rule", ""))
			plan.rooms.append(spec)
	return plan


## Phòng theo số thứ tự (0 đến 24); null nếu ngoài phạm vi.
func get_room(index: int) -> RoomSpec:
	if index < 0 or index >= rooms.size():
		return null
	return rooms[index]


func get_room_at(stage: int, room: int) -> RoomSpec:
	return get_room((stage - 1) * RunRules.ROOMS_PER_STAGE + (room - 1))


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
