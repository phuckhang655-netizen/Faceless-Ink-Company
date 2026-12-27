class_name SaveData
extends RefCounted
## Chuyển trạng thái ván (RunState) sang Dictionary an toàn cho JSON và ngược lại (mục 19 GDD).
## Chỉ lưu những gì không tính lại được từ hạt giống: kế hoạch phòng, hàng cửa hàng ban đầu... đều sinh lại từ seed.
## `extra` là dữ liệu phòng đang mở (cửa hàng đã mua ô nào, máy nước đã mua bao nhiêu...) do người gọi truyền vào.

const VERSION := 1

const _INT_FIELDS: PackedStringArray = [
	"run_seed", "ink", "hp", "max_hp", "stage", "room", "extra_field_slots", "syringes",
	"syringes_gained_this_stage", "masks_crafted", "craft_extra_cost", "expansion_slots", "temp_slots", "ending",
]
const _BOOL_FIELDS: PackedStringArray = ["craft_no_wear", "syringe_banned", "completed"]
const _STR_FIELDS: PackedStringArray = ["contract_id"]
const _ARRAY_FIELDS: PackedStringArray = ["blueprints_collected", "signed_contracts", "seen_events", "tier3_received", "relics"]


## `field`: các quân đang xếp ra trận (thuộc run.roster); lưu theo chỉ số trong roster.
static func to_dict(run: RunState, field: Array = [], extra: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {"version": VERSION}
	for k in _INT_FIELDS:
		d[k] = int(run.get(k))
	for k in _BOOL_FIELDS:
		d[k] = bool(run.get(k))
	for k in _STR_FIELDS:
		d[k] = str(run.get(k))
	for k in _ARRAY_FIELDS:
		d[k] = (run.get(k) as Array).duplicate()
	d["difficulty"] = run.difficulty
	d["choice"] = run.choice
	d["traits_assigned"] = run.traits_assigned
	d["daily"] = run.daily
	d["picks"] = run.picks.duplicate()
	d["story_stage"] = run.story_stage
	d["choice_pending"] = run.choice_pending
	d["stats"] = run.stats.duplicate(true)
	d["next_battle_enemy_hp"] = _enc(run.next_battle_enemy_hp)
	d["blueprint_wear"] = run.blueprint_wear.duplicate()
	var masks: Array = []
	for m: Mask in run.mask_inventory:
		masks.append(_mask_to_dict(m))
	d["mask_inventory"] = masks
	var units: Array = []
	var field_idx: Array = []
	for i in run.roster.size():
		var u: BattleUnit = run.roster[i]
		units.append(_unit_to_dict(u))
		if field.has(u):
			field_idx.append(i)
	d["roster"] = units
	d["field"] = field_idx
	var cells: Array = []
	for u in run.layout:
		cells.append(run.roster.find(u) if u != null else -1)
	d["cells"] = cells
	d["extra"] = extra.duplicate(true)
	return d


## Dựng lại RunState. Trả về null nếu dữ liệu hỏng, sai phiên bản hoặc nhắc tới quân không còn tồn tại.
## `out_field` (nếu có) nhận các quân đã xếp ra trận; `out_extra` nhận dữ liệu phòng.
static func from_dict(d: Variant, rules: RunRules, db: UnitDatabase, out_field: Array = [], out_extra: Dictionary = {}) -> RunState:
	if typeof(d) != TYPE_DICTIONARY or int(d.get("version", -1)) != VERSION:
		return null
	for k in _INT_FIELDS:
		if not d.has(k):
			return null
	rules.difficulty = Difficulty.clamp_level(int(d.get("difficulty", 0)))   # ván cũ chưa có trường này là Dễ
	var run := RunState.new(rules, int(d["run_seed"]))
	for k in _INT_FIELDS:
		run.set(k, int(d[k]))
	run.traits_assigned = int(d.get("traits_assigned", 0))
	run.daily = int(d.get("daily", 0))
	run.picks = []
	var pk: Variant = d.get("picks", [])
	if typeof(pk) == TYPE_ARRAY:
		for x in pk:
			run.picks.append(int(x))
	while run.picks.size() < run.room - 1:
		run.picks.insert(0, -1)   # ván lưu cũ: không biết lối đã đi
	run.story_stage = int(d.get("story_stage", run.stage))   # ván lưu cũ: coi như đã xem
	run.choice = clampi(int(d.get("choice", 0)), 0, RunRules.MAX_NODES - 1)
	run.choice_pending = bool(d.get("choice_pending", false))
	var st: Variant = d.get("stats", {})
	run.stats = (st as Dictionary).duplicate(true) if typeof(st) == TYPE_DICTIONARY else {}
	for k in _BOOL_FIELDS:
		run.set(k, bool(d.get(k, false)))
	for k in _STR_FIELDS:
		run.set(k, str(d.get(k, "")))
	for k in _ARRAY_FIELDS:
		run.set(k, _plain_array(d.get(k, [])))
	run.next_battle_enemy_hp = _dec(d.get("next_battle_enemy_hp", 0.0))
	run.blueprint_wear = {}
	var bw: Variant = d.get("blueprint_wear", {})
	if typeof(bw) == TYPE_DICTIONARY:
		for k in bw:
			run.blueprint_wear[str(k)] = int(bw[k])
	var inv: Variant = d.get("mask_inventory", [])
	if typeof(inv) == TYPE_ARRAY:
		for m in inv:
			var mask := _mask_from_dict(m)
			if mask == null:
				return null
			run.mask_inventory.append(mask)
	var ros: Variant = d.get("roster", [])
	if typeof(ros) != TYPE_ARRAY:
		return null
	for ud in ros:
		var u := _unit_from_dict(ud, db)
		if u == null:
			run.release()
			return null
		run.roster.append(u)
	var cl: Variant = d.get("cells", [])
	if typeof(cl) == TYPE_ARRAY and cl.size() == Formation.CELLS:
		for i in cl:
			var idx := int(i)
			run.layout.append(run.roster[idx] if idx >= 0 and idx < run.roster.size() else null)
		for u in run.layout:
			if u != null:
				out_field.append(u)
	var fi: Variant = d.get("field", [])
	if typeof(fi) == TYPE_ARRAY and out_field.is_empty():
		for i in fi:
			var idx := int(i)
			if idx >= 0 and idx < run.roster.size():
				out_field.append(run.roster[idx])
	var ex: Variant = d.get("extra", {})
	if typeof(ex) == TYPE_DICTIONARY:
		out_extra.merge(ex, true)
	return run


static func _plain_array(a: Variant) -> Array:
	var out: Array = []
	if typeof(a) == TYPE_ARRAY:
		for v in a:
			out.append(str(v) if typeof(v) == TYPE_STRING else v)
	return out


static func _mask_to_dict(m: Mask) -> Dictionary:
	return {"id": m.id, "quality": m.quality}


static func _mask_from_dict(d: Variant) -> Mask:
	if typeof(d) != TYPE_DICTIONARY or not d.has("id"):
		return null
	return Mask.new(str(d["id"]), clampi(int(d.get("quality", 0)), 0, 2))


static func _unit_to_dict(u: BattleUnit) -> Dictionary:
	var d: Dictionary = {
		"id": u.data.id, "star": u.star, "ink_value": u.ink_value,
		"max_hp": _enc(u.max_hp), "hp": _enc(u.hp), "attack": _enc(u.attack), "attack_speed": _enc(u.attack_speed),
		"attack_range": u.attack_range, "armor": _enc(u.armor),
		"injured": u.injured, "exemplary": u.exemplary, "trait": u.trait_id,
	}
	if u.mask != null:
		d["mask"] = _mask_to_dict(u.mask)
	return d


static func _unit_from_dict(d: Variant, db: UnitDatabase) -> BattleUnit:
	if typeof(d) != TYPE_DICTIONARY or not d.has("id") or not db.has_unit(str(d["id"])):
		return null
	var u := BattleUnit.new(db.get_unit(str(d["id"])), BattleUnit.Side.PLAYER)
	u.star = int(d.get("star", 1))
	u.ink_value = int(d.get("ink_value", u.ink_value))
	u.max_hp = _dec(d.get("max_hp", u.max_hp))
	u.hp = _dec(d.get("hp", u.max_hp))
	u.attack = _dec(d.get("attack", u.attack))
	u.attack_speed = _dec(d.get("attack_speed", u.attack_speed))
	u.attack_range = int(d.get("attack_range", u.attack_range))
	u.armor = _dec(d.get("armor", u.armor))
	u.injured = bool(d.get("injured", false))
	u.exemplary = bool(d.get("exemplary", false))
	u.trait_id = str(d.get("trait", UnitTrait.NONE))   # ván lưu cũ: quân không có bản tính
	if d.has("mask"):
		u.mask = _mask_from_dict(d["mask"])
	return u


## Trạng thái phòng đang mở -> Dictionary để truyền vào `extra`. Mở lại phòng: dựng đối tượng phòng như thường
## (cùng hạt giống nên cùng hàng) rồi gọi `restore_room` để áp phần đã mua/bán.
static func room_extra(handler: Object) -> Dictionary:
	if handler is Shop:
		return {"kind": "shop", "offers": handler.offers.duplicate(), "rerolls": handler.rerolls}
	if handler is BlackMarket:
		return {"kind": "market", "slots": handler.slots.duplicate(true)}
	if handler is WaterMachine:
		return {"kind": "water", "bought": handler.bought}
	if handler is RestRoom:
		return {"kind": "rest", "sold": handler.sold}
	if handler is EventRoom:
		return {"kind": "event", "event_id": handler.event_id, "done": handler.done}
	return {}


static func restore_room(handler: Object, extra: Dictionary) -> void:
	match str(extra.get("kind", "")):
		"shop":
			if handler is Shop:
				handler.offers = (extra.get("offers", []) as Array).duplicate()
				handler.rerolls = int(extra.get("rerolls", 0))
		"market":
			if handler is BlackMarket:
				handler.slots = (extra.get("slots", []) as Array).duplicate(true)
		"water":
			if handler is WaterMachine:
				handler.bought = int(extra.get("bought", 0))
		"rest":
			if handler is RestRoom:
				handler.sold = int(extra.get("sold", 0))
		"event":
			if handler is EventRoom:
				handler.done = bool(extra.get("done", false))


## Số thực lưu dưới dạng 8 byte (base64) để đọc lại đúng từng bit; JSON chữ làm tròn và trận đấu nhạy với sai số nhỏ.
static func _enc(x: float) -> String:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	return Marshalls.raw_to_base64(b)


static func _dec(v: Variant) -> float:
	if typeof(v) == TYPE_STRING:
		var b := Marshalls.base64_to_raw(v)
		if b.size() == 8:
			return b.decode_double(0)
		return 0.0
	return float(v)
