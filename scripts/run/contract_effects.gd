class_name ContractEffects
extends BattleHook
## Phần trong trận của hợp đồng quỷ: Tăng ca (hao máu quân mình), Thử việc (địch +% máu),
## Giao kèo mất mặt (quân đeo mặt nạ nhận thêm sát thương). Gắn sau MaskEffects.

var _run: RunState
var _timer: float = 0.0
var _undo: Array = []  # {"unit", "max_hp", "dmg_taken"}


func _init(p_run: RunState) -> void:
	_run = p_run


func on_start(runner: BattleRunner) -> void:
	var id := _run.contract_id
	var c := ContractManager.cfg(_run, id)
	match id:
		"thu_viec":
			for u: BattleUnit in runner.ctx.units:
				if u.side == BattleUnit.Side.ENEMY:
					_undo.append({"unit": u, "max_hp": u.max_hp, "dmg_taken": u.damage_taken_scale})
					u.max_hp *= 1.0 + float(c["enemy_hp"])
					u.hp = u.max_hp
		"mat_mat":
			if runner.ctx.masks_disabled:
				return
			for u: BattleUnit in runner.ctx.units:
				if u.side == BattleUnit.Side.PLAYER and u.mask != null:
					_undo.append({"unit": u, "max_hp": u.max_hp, "dmg_taken": u.damage_taken_scale})
					u.damage_taken_scale *= 1.0 + float(c["damage_taken"])


func on_step(runner: BattleRunner, dt: float) -> void:
	if _run.contract_id != "tang_ca":
		return
	var c := ContractManager.cfg(_run, "tang_ca")
	_timer += dt
	var interval := float(c["drain_interval"])
	while _timer >= interval - 0.000001:
		_timer -= interval
		for u: BattleUnit in runner.ctx.units:
			if u.side == BattleUnit.Side.PLAYER and u.alive:
				u.hp = maxf(1.0, u.hp - u.max_hp * float(c["drain_ratio"]))


func revert() -> void:
	for rec: Dictionary in _undo:
		var u: BattleUnit = rec["unit"]
		u.max_hp = rec["max_hp"]
		u.hp = minf(u.hp, u.max_hp)
		u.damage_taken_scale = rec["dmg_taken"]
	_undo.clear()
