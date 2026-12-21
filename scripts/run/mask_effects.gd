class_name MaskEffects
extends BattleHook
## Áp hiệu ứng 12 mặt nạ của quân người chơi trong trận (mục 8 và 17 GDD).
## Gắn vào BattleRunner.hooks SAU luật boss: Tổng biên tập đặt ctx.masks_disabled trong on_start của nó,
## nên hook này không làm gì nếu cờ đó bật. Phần trăm của mọi hiệu ứng nhân hệ số chất lượng
## (×1,0 / ×1,5 / ×2,2); thời gian ngủ (3 giây) và thời gian vệt mực (4 giây) không đổi.
## Chỉnh chỉ số trực tiếp trên quân; revert() hoàn lại đúng chỉ số gốc ở cuối trận.
## Hiệu ứng sát thương (+% sát thương) nhân vào chỉ số attack nên tác dụng cả lên chiêu cuối.

const SLEEP_SECONDS := 3.0
const TRAIL_SECONDS := 4.0
const TRAIL_RADIUS := 1.0
const ADJACENT_DISTANCE := 2.01  # đường chéo giữa hai ô kề nhau là 2.0
const THIEF_PER_KILL := 0.03
const THIEF_CAP := 0.15

var _rules: RunRules
var _wearers: Array = []   # quân đeo mặt nạ còn dùng được
var _undo: Array = []
var _kills: Dictionary = {}  # BattleUnit -> số lần hạ gục (chỉ quân đeo Kẻ trộm)
var _trails: Array = []      # {"pos": Vector2, "until": float, "owner": BattleUnit}
var _on_trail: Dictionary = {}  # BattleUnit -> true nếu đang hưởng bonus vệt mực
var _sleepers: Array = []
var _active: bool = false


func _init(p_rules: RunRules) -> void:
	_rules = p_rules


static func power_of(unit: BattleUnit, rules: RunRules) -> float:
	return unit.mask.power(rules) if unit.mask != null else 0.0


func on_start(runner: BattleRunner) -> void:
	if runner.ctx.masks_disabled:
		return
	_active = true
	for u: BattleUnit in runner.ctx.units:
		if u.side == BattleUnit.Side.PLAYER and u.alive and u.mask != null:
			_wearers.append(u)
	for u: BattleUnit in _wearers:
		_undo.append({"unit": u, "max_hp": u.max_hp, "attack": u.attack, "attack_speed": u.attack_speed, "armor": u.armor,
			"dmg_taken": u.damage_taken_scale, "dodge": u.dodge_chance, "reflect": u.reflect_ratio, "energy": u.energy_gain_scale, "ass": u.attack_speed_scale})
	for u: BattleUnit in _wearers:
		_apply_static(u, runner)
	# Quan chức: tính sau khi mọi quân đã được ghi nhận vị trí xuất phát.
	for u: BattleUnit in _wearers:
		if u.mask.id == "quan_chuc":
			_apply_official(u, runner)


func _apply_static(u: BattleUnit, runner: BattleRunner) -> void:
	var p := power_of(u, _rules)
	match u.mask.id:
		"nu_cuoi":
			u.attack *= 1.0 + 0.15 * p
		"gian_du":
			u.attack_speed *= 1.0 + 0.15 * p
		"so_hai":
			u.damage_taken_scale *= 1.0 - 0.15 * p
		"ngu_gat":
			u.sleeping = true
			_sleepers.append(u)
		"ke_trom":
			_kills[u] = 0
		"bong_toi":
			u.dodge_chance = minf(u.dodge_chance + 0.15 * p, BattleUnit.MAX_DODGE)
		"guong":
			u.reflect_ratio = minf(u.reflect_ratio + 0.15 * p, BattleUnit.MAX_REFLECT)
		"ong_chu":
			u.energy_gain_scale *= 1.0 + 0.2 * p
		"trang":
			u.max_hp *= 1.0 + 0.08 * p
			u.hp = u.max_hp
			u.attack *= 1.0 + 0.08 * p
			u.attack_speed *= 1.0 + 0.08 * p


func _apply_official(u: BattleUnit, runner: BattleRunner) -> void:
	var p := power_of(u, _rules)
	for ally: BattleUnit in runner.ctx.allies_of(u, false):
		if u.position.distance_to(ally.position) <= ADJACENT_DISTANCE:
			# ghi lại để hoàn tác nếu ally chưa có trong _undo (không đeo mặt nạ)
			if not _has_undo(ally):
				_undo.append({"unit": ally, "max_hp": ally.max_hp, "attack": ally.attack, "attack_speed": ally.attack_speed, "armor": ally.armor,
					"dmg_taken": ally.damage_taken_scale, "dodge": ally.dodge_chance, "reflect": ally.reflect_ratio, "energy": ally.energy_gain_scale, "ass": ally.attack_speed_scale})
			ally.armor = minf(ally.armor + 0.10 * p, 0.9)


func _has_undo(u: BattleUnit) -> bool:
	for rec: Dictionary in _undo:
		if rec["unit"] == u:
			return true
	return false


func on_step(runner: BattleRunner, dt: float) -> void:
	if not _active:
		return
	var t := runner.ctx.time
	for u: BattleUnit in _wearers:
		if not u.alive:
			continue
		var p := power_of(u, _rules)
		match u.mask.id:
			"nuoc_mat":
				u.heal(u.max_hp * 0.01 * p * dt)
			"ngu_gat":
				if u.sleeping and t >= SLEEP_SECONDS:
					u.sleeping = false
					u.attack *= 1.0 + 0.35 * p
	_update_trails(runner, t)


func on_attack(runner: BattleRunner, result: BattleCombat.AttackResult) -> void:
	if not _active or result.is_ability:
		return
	var a := result.attacker
	if result.killed and _kills.has(a):
		_kills[a] = int(_kills[a]) + 1
	if a.mask != null and a.mask.id == "tho_in" and a.alive and result.target != null and not result.dodged:
		_trails.append({"pos": result.target.position, "until": runner.ctx.time + TRAIL_SECONDS, "owner": a})


func _update_trails(runner: BattleRunner, t: float) -> void:
	if _trails.is_empty() and _on_trail.is_empty():
		return
	for i in range(_trails.size() - 1, -1, -1):
		if _trails[i]["until"] <= t:
			_trails.remove_at(i)
	for u: BattleUnit in runner.ctx.units:
		if u.side != BattleUnit.Side.PLAYER or not u.alive:
			continue
		var best_p := 0.0
		for tr: Dictionary in _trails:
			var owner: BattleUnit = tr["owner"]
			if owner.alive and u.position.distance_to(tr["pos"]) <= TRAIL_RADIUS:
				best_p = maxf(best_p, power_of(owner, _rules))
		var had: float = float(_on_trail.get(u, 0.0))
		if not is_equal_approx(best_p, had):
			if had > 0.0:
				u.attack_speed_scale /= 1.0 + 0.10 * had
			if best_p > 0.0:
				u.attack_speed_scale *= 1.0 + 0.10 * best_p
			_on_trail[u] = best_p


## Điểm cộng vào tỉ lệ thu hồi mực của trận từ mặt nạ Kẻ trộm (ví dụ 0.06 là +6 điểm phần trăm).
## Mỗi mặt nạ cộng dồn tối đa 15 điểm nhân hệ số chất lượng.
func recovery_bonus() -> float:
	var total := 0.0
	for u: BattleUnit in _kills:
		var p := power_of(u, _rules)
		total += minf(float(_kills[u]) * THIEF_PER_KILL * p, THIEF_CAP * p)
	return total


## Hoàn lại chỉ số gốc của mọi quân đã bị chỉnh. Gọi sau Synergy.revert.
func revert() -> void:
	for u: BattleUnit in _on_trail:
		var had: float = _on_trail[u]
		if had > 0.0:
			u.attack_speed_scale /= 1.0 + 0.10 * had
	_on_trail.clear()
	for rec: Dictionary in _undo:
		var u: BattleUnit = rec["unit"]
		u.max_hp = rec["max_hp"]
		u.hp = minf(u.hp, u.max_hp)
		u.attack = rec["attack"]
		u.attack_speed = rec["attack_speed"]
		u.armor = rec["armor"]
		u.damage_taken_scale = rec["dmg_taken"]
		u.dodge_chance = rec["dodge"]
		u.reflect_ratio = rec["reflect"]
		u.energy_gain_scale = rec["energy"]
		u.attack_speed_scale = rec["ass"]  # khôi phục đúng từng bit, tránh sai số cộng dồn của phép chia
		u.sleeping = false
	_undo.clear()
	_wearers.clear()
	_kills.clear()
	_trails.clear()
	_sleepers.clear()
