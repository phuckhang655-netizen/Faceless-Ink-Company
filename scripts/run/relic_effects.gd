class_name RelicEffects
extends BattleHook
## Phần trong trận của di vật chiến đấu. Gắn sau ContractEffects, hoàn lại chỉ số khi hết trận (revert).

var _run: RunState
var _undo: Array = []   # {"unit", "armor_added", "speed", "attack", "hp"}; hoàn lại bằng phép ngược để không đè lên hiệp lực


func _init(p_run: RunState) -> void:
	_run = p_run


func on_start(runner: BattleRunner) -> void:
	if _run.relics.is_empty():
		return
	for u: BattleUnit in runner.ctx.units:
		if u.side != BattleUnit.Side.PLAYER:
			continue
		var rec := {"unit": u, "armor_added": 0.0, "speed": 1.0, "attack": 1.0, "hp": 1.0}
		if Relic.has(_run, "ao_giap_van_phong"):
			var before := u.armor
			u.armor = minf(u.armor + Relic.ARMOR_BONUS, 0.8)
			rec["armor_added"] = u.armor - before
		if Relic.has(_run, "ly_ca_phe"):
			u.attack_speed *= Relic.SPEED_FACTOR
			rec["speed"] = Relic.SPEED_FACTOR
		if Relic.has(_run, "con_dau_do"):
			u.attack *= Relic.DAMAGE_FACTOR
			rec["attack"] = Relic.DAMAGE_FACTOR
		if Relic.has(_run, "the_ra_vao"):
			u.max_hp *= Relic.HP_FACTOR
			u.hp *= Relic.HP_FACTOR
			rec["hp"] = Relic.HP_FACTOR
		_undo.append(rec)


func revert() -> void:
	for rec: Dictionary in _undo:
		var u: BattleUnit = rec["unit"]
		u.armor -= float(rec["armor_added"])
		u.attack_speed /= float(rec["speed"])
		u.attack /= float(rec["attack"])
		u.max_hp /= float(rec["hp"])
		u.hp = minf(u.hp, u.max_hp)
	_undo.clear()
