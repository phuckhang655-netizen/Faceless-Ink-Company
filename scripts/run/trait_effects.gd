class_name TraitEffects
extends BattleHook
## Phần trong trận của bản tính. Hoàn lại bằng phép ngược (cùng cách với RelicEffects, revert trước Synergy.revert).

var _undo: Array = []   # {"unit", "armor", "speed", "attack", "hp", "energy", "dodge"}


func on_start(runner: BattleRunner) -> void:
	for u: BattleUnit in runner.ctx.units:
		if u.side != BattleUnit.Side.PLAYER or not UnitTrait.DATA.has(u.trait_id):
			continue
		var rec := {"unit": u, "armor": 0.0, "speed": 1.0, "attack": 1.0, "hp": 1.0, "energy": 1.0, "dodge": 0.0}
		match u.trait_id:
			"kieu_ngao":
				_mul(u, rec, "attack", 1.2)
				_mul(u, rec, "hp", 0.85)
			"tham_lam":
				_mul(u, rec, "attack", 0.9)
			"dam_duc":
				u.dodge_chance += 0.12
				rec["dodge"] = 0.12
				_armor(u, rec, -0.08)
			"do_ky":
				_mul(u, rec, "energy", 1.3)
				_mul(u, rec, "hp", 0.9)
			"pham_an":
				_mul(u, rec, "hp", 1.25)
				_mul(u, rec, "speed", 0.9)
			"thinh_no":
				_mul(u, rec, "speed", 1.2)
				_armor(u, rec, -0.10)
			"luoi_bieng":
				_armor(u, rec, 0.12)
				_mul(u, rec, "energy", 0.7)
		_undo.append(rec)


func _mul(u: BattleUnit, rec: Dictionary, what: String, f: float) -> void:
	match what:
		"attack":
			u.attack *= f
		"speed":
			u.attack_speed *= f
		"hp":
			u.max_hp *= f
			u.hp *= f
		"energy":
			u.energy_gain_scale *= f
	rec[what] = float(rec[what]) * f


func _armor(u: BattleUnit, rec: Dictionary, delta: float) -> void:
	var before := u.armor
	u.armor = clampf(u.armor + delta, 0.0, 0.8)
	rec["armor"] = float(rec["armor"]) + (u.armor - before)


func revert() -> void:
	for rec: Dictionary in _undo:
		var u: BattleUnit = rec["unit"]
		u.armor -= float(rec["armor"])
		u.attack_speed /= float(rec["speed"])
		u.attack /= float(rec["attack"])
		u.max_hp /= float(rec["hp"])
		u.hp = minf(u.hp, u.max_hp)
		u.energy_gain_scale /= float(rec["energy"])
		u.dodge_chance -= float(rec["dodge"])
	_undo.clear()
