class_name RoomEconomy
extends RefCounted
## Tính tiền sau một trận: lương, thu hồi mực từ quân địch chết, quân mình chết mất vốn.
##
## Thắng:
##   lương = làm tròn(lương gốc của ải × hệ số phòng)   (tinh nhuệ ×1.5, boss ×2)
##   thu hồi = làm tròn(tổng vốn mực của quân địch chết × tỉ lệ ngẫu nhiên 15% đến 25%)
## Thua hoặc hòa: không có lương, không thu hồi (phạt máu và mất mực thuộc việc 2.5).
## Luôn luôn: quân mình chết bị loại khỏi đội hình và mất vốn. Mất vốn nghĩa là quân biến mất,
## không trừ thêm vào ví; báo cáo chỉ ghi lại giá trị đã mất.
## Tỉ lệ thu hồi lấy từ dòng ngẫu nhiên riêng của phòng nên không phụ thuộc lịch sử ván.


class SettlementReport:
	extends RefCounted
	var won: bool = false
	var wage: int = 0
	var recovery_ratio: float = 0.0     # tỉ lệ thu hồi đã dùng (0 nếu không thắng)
	var enemy_dead_value: int = 0       # tổng vốn mực của quân địch chết
	var recovery: int = 0
	var lost_unit_ids: Array = []       # id các quân mình đã chết (kể cả quân bị thương do Bảo hiểm rủi ro)
	var injured_ids: Array = []         # quân không bị xóa mà bị thương (Bảo hiểm rủi ro)
	var lost_value: int = 0             # tổng vốn mực của quân mình đã chết
	var ink_before: int = 0
	var ink_after: int = 0

	func income() -> int:
		return wage + recovery


## Muối của dòng ngẫu nhiên dành cho tỉ lệ thu hồi (khác muối 1 đã dùng để chọn loại phòng).
const RECOVERY_SALT := 2


## recovery_ratio_override >= 0 thay tỉ lệ ngẫu nhiên (ống tiêm thu hồi 45%).
static func settle(run: RunState, spec: RoomSpec, result: BattleRunner.BattleResult, recovery_ratio_override: float = -1.0) -> SettlementReport:
	var rep := SettlementReport.new()
	rep.ink_before = run.ink
	rep.won = result.winner == BattleUnit.Side.PLAYER
	if rep.won:
		rep.wage = roundi(run.rules.base_wage(spec.stage) * _wage_factor(run) * spec.wage_mult)
		rep.wage += UnitTrait.greedy_alive(result.player_survivors) * UnitTrait.GREED_INK
		for e: BattleUnit in result.enemy_dead:
			rep.enemy_dead_value += e.ink_value
		if recovery_ratio_override >= 0.0:
			rep.recovery_ratio = recovery_ratio_override
		else:
			rep.recovery_ratio = run.room_rng(spec.index, RECOVERY_SALT).randf_range(_recovery_min(run), _recovery_max(run)) * Difficulty.factor(run.difficulty, "recovery") + result.mask_recovery_bonus
		rep.recovery = roundi(rep.enemy_dead_value * rep.recovery_ratio)
		run.add_ink(rep.wage + rep.recovery)
	for u: BattleUnit in result.player_dead:
		if ContractManager.active(run, "bao_hiem"):
			# Bảo hiểm rủi ro: không xóa quân, về băng ghế ở trạng thái bị thương (bán lại 50% vốn).
			if run.roster.has(u) and not u.injured:
				u.injured = true
				rep.injured_ids.append(u.data.id)
				rep.lost_unit_ids.append(u.data.id)
				rep.lost_value += u.ink_value
		elif run.remove_unit(u):
			rep.lost_unit_ids.append(u.data.id)
			rep.lost_value += u.ink_value
	rep.ink_after = run.ink
	return rep


static func _wage_factor(run: RunState) -> float:
	var f := 1.0 + float(ContractManager.cfg(run, "tang_ca")["wage"]) if ContractManager.active(run, "tang_ca") else 1.0
	return f * Relic.wage_factor(run)


static func _recovery_min(run: RunState) -> float:
	return float(ContractManager.cfg(run, "bao_mat")["recovery_min"]) if ContractManager.active(run, "bao_mat") else run.rules.recovery_min


static func _recovery_max(run: RunState) -> float:
	return float(ContractManager.cfg(run, "bao_mat")["recovery_max"]) if ContractManager.active(run, "bao_mat") else run.rules.recovery_max
