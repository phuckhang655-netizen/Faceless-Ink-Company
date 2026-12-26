class_name RoomPenalty
extends RefCounted
## Hình phạt khi không thắng trận (thua hoặc hòa):
##   mất máu = máu gốc của ải + 2 × số quân địch còn sống
##   mất mực: với xác suất của ải, mất một phần ví; phần trăm lấy đều trong [min_fraction × trần, trần] của ải
## Thắng thì không bị phạt. Hai phép ngẫu nhiên lấy từ dòng riêng của phòng (muối 3), luôn rút đủ
## hai số dù không dùng tới, nên kết quả chỉ phụ thuộc hạt giống ván và phòng.
## Hết máu (hp = 0) được báo trong báo cáo; xử lý kết thúc ván thuộc phần kết thúc game.


class PenaltyReport:
	extends RefCounted
	var applied: bool = false          # false nếu người chơi thắng nên không phạt
	var hp_lost: int = 0
	var hp_before: int = 0
	var hp_after: int = 0
	var ink_loss_triggered: bool = false  # có trúng xác suất mất mực không
	var ink_loss_ratio: float = 0.0       # tỉ lệ ví đã mất (0 nếu không trúng)
	var ink_lost: int = 0
	var ink_before: int = 0
	var ink_after: int = 0
	var run_over: bool = false            # hết máu


const PENALTY_SALT := 3


static func hp_loss_amount(rules: RunRules, stage: int, surviving_enemies: int) -> int:
	return roundi((int(rules.stage(stage).get("lose_hp_base", 0)) + rules.lose_hp_per_surviving_enemy * maxi(surviving_enemies, 0)) * Difficulty.factor(rules.difficulty, "hp_loss"))


static func apply(run: RunState, spec: RoomSpec, result: BattleRunner.BattleResult) -> PenaltyReport:
	var rep := PenaltyReport.new()
	rep.hp_before = run.hp
	rep.hp_after = run.hp
	rep.ink_before = run.ink
	rep.ink_after = run.ink
	if result.winner == BattleUnit.Side.PLAYER:
		return rep
	rep.applied = true
	var stage_data := run.rules.stage(spec.stage)
	var rng := run.room_rng(spec.index, PENALTY_SALT)
	var roll := rng.randf()
	var ink_k := Difficulty.factor(run.difficulty, "ink_loss")
	var cap := minf(float(stage_data.get("ink_loss_max", 0.0)) * ink_k, 0.9)
	var ratio := rng.randf_range(cap * run.rules.ink_loss_min_fraction, cap)
	rep.hp_lost = run.lose_hp(hp_loss_amount(run.rules, spec.stage, result.enemy_survivors.size()))
	rep.hp_after = run.hp
	rep.run_over = not run.alive
	if roll < minf(float(stage_data.get("ink_loss_chance", 0.0)) * ink_k, 0.95):
		rep.ink_loss_triggered = true
		rep.ink_loss_ratio = ratio
		var lost := mini(roundi(run.ink * ratio), run.ink)
		if run.spend_ink(lost):
			rep.ink_lost = lost
	rep.ink_after = run.ink
	return rep
