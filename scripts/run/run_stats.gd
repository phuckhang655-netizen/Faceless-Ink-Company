class_name RunStats
extends RefCounted
## Thống kê cả ván để hiện ở màn tổng kết: sát thương từng loại quân, số trận thắng/thua, trận khó nhất.
## Chỉ ghi, không bao giờ đọc ngược vào luật chơi nên không làm đổi kết quả mô phỏng.

const KEEP_HISTORY := 20


static func record(run: RunState, spec: RoomSpec, result: BattleRunner.BattleResult) -> void:
	var s := run.stats
	if not s.has("damage"):
		s["damage"] = {}
		s["won"] = 0
		s["lost"] = 0
		s["hardest_ratio"] = 2.0
		s["hardest_stage"] = 0
		s["hardest_layer"] = 0
		s["hardest_type"] = 0
	var units: Array = []
	units.append_array(result.player_survivors)
	units.append_array(result.player_dead)
	var max_total := 0.0
	var dmg: Dictionary = s["damage"]
	for u: BattleUnit in units:
		max_total += u.max_hp
		var id := u.data.id
		dmg[id] = float(dmg.get(id, 0.0)) + u.damage_dealt
	if result.winner == BattleUnit.Side.PLAYER:
		s["won"] = int(s["won"]) + 1
	else:
		s["lost"] = int(s["lost"]) + 1
	if result.winner != BattleUnit.Side.PLAYER or max_total <= 0.0:
		return   # chỉ xét trận thắng (thua thì đã có số trận thua)
	var ratio := clampf(result.player_hp_left / max_total, 0.0, 1.0)
	if ratio < float(s["hardest_ratio"]):
		s["hardest_ratio"] = ratio
		s["hardest_stage"] = spec.stage
		s["hardest_layer"] = spec.room
		s["hardest_type"] = int(spec.type)


## Các quân gây sát thương nhiều nhất, đã sắp giảm dần: [{id, damage}], tối đa n.
static func top_damage(stats: Dictionary, n: int = 5) -> Array:
	var rows: Array = []
	var dmg: Dictionary = stats.get("damage", {})
	for id in dmg:
		rows.append({"id": str(id), "damage": int(round(float(dmg[id])))})
	rows.sort_custom(func(a, b): return a["damage"] > b["damage"])
	return rows.slice(0, n)
