class_name TestSpecs
extends RefCounted
## Phòng mẫu cho test. Kế hoạch thật có số lớp và loại phòng thay đổi theo hạt giống,
## nên test cần boss hoặc tinh nhuệ của một ải thì lấy ở đây để không phụ thuộc hạt giống.


## Phòng boss của ải.
static func boss(plan: RunPlan, stage: int) -> RoomSpec:
	return plan.get_room_at(stage, plan.get_room_at(stage, 1).layers)


## Bản sao của trận thường đầu ải nhưng loại tinh nhuệ (lương x rules.elite_wage_mult cần được đặt bởi người gọi nếu quan tâm).
static func elite(plan: RunPlan, stage: int, rules: RunRules = null) -> RoomSpec:
	var base := plan.get_room_at(stage, 1)
	var s := RoomSpec.new()
	s.stage = base.stage
	s.room = 2
	s.layers = base.layers
	s.index = RunState.index_of(stage, 2, 0)
	s.seed = RunState.mix_seed(base.seed, 2)
	s.stage_name = base.stage_name
	s.type = RoomSpec.Type.ELITE
	s.wage_mult = rules.elite_wage_mult if rules != null else 1.5
	return s


## Phòng đầu tiên của ải có loại `type` (null nếu ải không có).
static func find_type(plan: RunPlan, stage: int, type: int) -> RoomSpec:
	for s: RoomSpec in plan.rooms:
		if s.stage == stage and s.type == type:
			return s
	return null
