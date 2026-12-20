class_name Syringe
extends RefCounted
## Ống tiêm (mục 7 GDD): sau khi thắng trận, thay mức thu hồi thường bằng 45%, đổi lại mất 5-15% máu tối đa.
## Cho phép dùng cả khi có thể tự làm mình chết (giao diện phải cảnh báo, dùng may_kill).

const ROLL_SALT := 7
const DROP_SALT := 8

enum Result { OK, NO_SYRINGE, BANNED, NOT_WON, WRONG_STATE }


## Lượng máu tối thiểu / tối đa có thể mất khi dùng.
static func hp_loss_range(run: RunState) -> Vector2i:
	var cfg := run.rules.syringe
	return Vector2i(maxi(1, roundi(run.max_hp * float(cfg["hp_loss_min"]))), maxi(1, roundi(run.max_hp * float(cfg["hp_loss_max"]))))


## Có thể chết nếu dùng ống không (máu hiện tại không lớn hơn mức mất tối đa).
static func may_kill(run: RunState) -> bool:
	return run.hp <= hp_loss_range(run).y


## Dùng ống ở bước tổng kết của phòng `flow` (đã thắng trận) và tổng kết luôn. Kết quả đặt vào out[0] nếu out không rỗng.
## Trả về Result. Chỉ khi OK thì phòng mới được tổng kết (flow.settle) với mức thu hồi 45%.
static func use(flow: RoomFlow) -> int:
	var run := flow.run
	if flow.state != RoomFlow.State.SETTLEMENT:
		return Result.WRONG_STATE
	if not flow.player_won():
		return Result.NOT_WON
	if run.syringe_banned:
		return Result.BANNED
	if run.syringes <= 0:
		return Result.NO_SYRINGE
	var rng := run.room_rng(flow.spec.index, ROLL_SALT)
	var rng_range := hp_loss_range(run)
	var frac := rng.randf_range(float(run.rules.syringe["hp_loss_min"]), float(run.rules.syringe["hp_loss_max"]))
	var loss := clampi(roundi(run.max_hp * frac), rng_range.x, rng_range.y)
	run.syringes -= 1
	flow.syringe_hp_lost = run.lose_hp(loss)
	flow.syringe_used = true
	flow.settle(float(run.rules.syringe["recovery"]))
	return Result.OK


## Sau khi thắng phòng Elite hoặc Boss: có thể rơi 1 ống (40% / 50%). Trả về true nếu thực sự nhận được ống.
static func roll_drop(run: RunState, spec: RoomSpec) -> bool:
	var chance := 0.0
	if spec.type == RoomSpec.Type.ELITE:
		chance = float(run.rules.syringe["drop_elite"])
	elif spec.type == RoomSpec.Type.BOSS:
		chance = float(run.rules.syringe["drop_boss"])
	if chance <= 0.0:
		return false
	var rng := run.room_rng(spec.index, DROP_SALT)
	if rng.randf() >= chance:
		return false
	return run.grant_syringe()
