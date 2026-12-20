class_name Synergy
extends RefCounted
## Áp hiệp lực phòng ban lên các quân của một phe ngay sau khi trận bắt đầu (sau begin_battle).
## Thưởng chỉ có tác dụng trong trận: apply trả về bản ghi hoàn tác, revert khôi phục chỉ số gốc
## (nếu không, bonus máu tối đa sẽ dính sang các trận sau).


## Đếm quân còn sống theo phòng ban.
static func count_by_department(units: Array) -> Dictionary:
	var counts: Dictionary = {}
	for u: BattleUnit in units:
		if u.alive:
			counts[u.data.phong_ban] = int(counts.get(u.data.phong_ban, 0)) + 1
	return counts


## Các hiệp lực đang kích hoạt: mỗi phần tử {"department", "count", "tier"} (tier là mốc đạt được).
static func active_for(units: Array, table: SynergyTable) -> Array:
	var out: Array = []
	var counts := count_by_department(units)
	for dep: String in counts:
		var tier := table.tier_for(dep, counts[dep])
		if not tier.is_empty():
			out.append({"department": dep, "count": counts[dep], "tier": tier})
	return out


## Áp thưởng. Trả về bản ghi hoàn tác cho revert().
static func apply(units: Array, table: SynergyTable) -> Array:
	var undo: Array = []
	var active := active_for(units, table)
	for syn: Dictionary in active:
		var tier: Dictionary = syn["tier"]
		for u: BattleUnit in units:
			if not u.alive or u.data.phong_ban != syn["department"]:
				continue
			undo.append({
				"unit": u, "max_hp": u.max_hp, "attack_speed": u.attack_speed,
				"armor": u.armor, "slow_bonus": u.ultimate_slow_bonus,
			})
			if tier.has("max_hp_mult"):
				u.max_hp *= float(tier["max_hp_mult"])
				u.hp = u.max_hp
			if tier.has("attack_speed_mult"):
				u.attack_speed *= float(tier["attack_speed_mult"])
			if tier.has("armor_mult"):
				u.armor = minf(u.armor * float(tier["armor_mult"]), 0.9)
			if tier.has("shield_charges"):
				u.shield_charges = maxi(u.shield_charges, int(tier["shield_charges"]))
			if tier.has("ultimate_slow_bonus"):
				u.ultimate_slow_bonus += float(tier["ultimate_slow_bonus"])
	return undo


static func revert(undo: Array) -> void:
	for rec: Dictionary in undo:
		var u: BattleUnit = rec["unit"]
		u.max_hp = rec["max_hp"]
		u.hp = minf(u.hp, u.max_hp)
		u.attack_speed = rec["attack_speed"]
		u.armor = rec["armor"]
		u.ultimate_slow_bonus = rec["slow_bonus"]
