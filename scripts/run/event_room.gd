class_name EventRoom
extends RefCounted
## Phòng sự kiện (mục 15 GDD): rút 1 sự kiện theo seed phòng (không lặp trong ván), người chơi chọn 1 lựa chọn hoặc "Bỏ đi".
## Kết quả ngẫu nhiên lấy từ seed phòng và lựa chọn nên thoát vào lại không đổi.
## Quy ước: sự kiện không bao giờ làm người chơi chết (mất máu tối đa còn 1 máu).
## Lựa chọn có tham số quân (photocopy, nghỉ phép, gương mẫu) nhận BattleUnit qua `unit`.

const DRAW_SALT := 14
const ROLL_SALT := 15

enum Result { OK, UNAVAILABLE, INVALID, ALREADY_DONE }

static var _info_cache: Dictionary = {}

var run: RunState
var catalog: MaskCatalog
var room_index: int = 0
var event_id: String = ""
var done: bool = false
var notes: Array = []   # mô tả kết quả (Dictionary) để giao diện hiển thị


static func ids() -> Array:
	return ["hop_bat_tan", "photocopy", "phong_bi", "tu_thuoc", "ca_cuoc", "kho_do_cu", "soat_so", "nghi_phep", "guong_mau", "quy_den"]


static func _info() -> Dictionary:
	if _info_cache.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/events.json"))
		if typeof(parsed) == TYPE_DICTIONARY:
			for e in parsed.get("events", []):
				_info_cache[e["id"]] = e
	return _info_cache


static func display_name(id: String) -> String:
	return str(_info().get(id, {}).get("ten", id))


func _init(p_run: RunState, p_catalog: MaskCatalog, p_room_index: int, forced_id: String = "") -> void:
	run = p_run
	catalog = p_catalog
	room_index = p_room_index
	event_id = forced_id if forced_id != "" else _draw()
	if not run.seen_events.has(event_id):
		run.seen_events.append(event_id)


func _draw() -> String:
	var pool: Array = []
	for id: String in ids():
		if not run.seen_events.has(id):
			pool.append(id)
	if pool.is_empty():
		pool = ids()
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run.run_seed, room_index, DRAW_SALT)
	return pool[rng.randi_range(0, pool.size() - 1)]


func _cfg() -> Dictionary:
	return run.rules.events.get(event_id, {})


func _rng(choice_id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run.room_seed(room_index, ROLL_SALT), choice_id.hash() & 0x7FFFFFFF, 16)
	return rng


func _hurt(amount: int) -> int:
	return run.lose_hp(mini(amount, maxi(run.hp - 1, 0)))


## Các lựa chọn của sự kiện này: mỗi phần tử {"id", "available", "needs_unit"}; luôn có "leave" ở cuối.
func choices() -> Array:
	var out: Array = []
	for id in _choice_ids():
		out.append({"id": id, "available": is_available(id), "needs_unit": _needs_unit(id)})
	out.append({"id": "leave", "available": true, "needs_unit": false})
	return out


func _choice_ids() -> Array:
	match event_id:
		"hop_bat_tan":
			return ["stay"]
		"photocopy":
			return ["copy"]
		"phong_bi":
			return ["open"]
		"tu_thuoc":
			return ["syringe", "drink"]
		"ca_cuoc":
			return ["bet_50", "bet_100", "bet_200"]
		"kho_do_cu":
			return ["search"]
		"soat_so":
			return ["audit"]
		"nghi_phep":
			return ["release"]
		"guong_mau":
			return ["reward"]
		"quy_den":
			return ["take"]
	return []


func _needs_unit(choice_id: String) -> bool:
	return ["copy", "release", "reward"].has(choice_id)


## Lựa chọn dùng được ở trạng thái hiện tại không (đủ mực, đủ máu, còn chỗ, có quân hợp lệ...).
func is_available(choice_id: String, unit: BattleUnit = null) -> bool:
	if done:
		return false
	var c := _cfg()
	match choice_id:
		"leave":
			return true
		"stay":
			return run.hp > int(c["hp"]) and not MaskWorkshop.uncollected(run, catalog).is_empty()
		"copy":
			if run.ink < int(c["cost"]) or run.roster.size() >= run.field_slots() + run.rules.bench_size:
				return false
			if unit != null:
				return _valid_copy_unit(unit)
			return not _units_where(_valid_copy_unit).is_empty()
		"open":
			return true
		"syringe":
			return run.syringes < int(run.rules.syringe["hold_max"]) and run.syringes_gained_this_stage < int(run.rules.syringe["per_stage_gain"])
		"drink":
			return run.hp < run.max_hp
		"bet_50", "bet_100", "bet_200":
			return run.ink >= _bet_amount(choice_id)
		"search":
			return run.mask_inventory.size() < int(run.rules.masks["inventory_max"])
		"audit":
			return _accountants() > 0
		"release":
			if unit != null:
				return _valid_release_unit(unit)
			return not _units_where(_valid_release_unit).is_empty()
		"reward":
			if run.ink < int(c["cost"]):
				return false
			if unit != null:
				return _valid_reward_unit(unit)
			return not _units_where(_valid_reward_unit).is_empty()
		"take":
			return true
	return false


func _units_where(pred: Callable) -> Array:
	var out: Array = []
	for u: BattleUnit in run.roster:
		if pred.call(u):
			out.append(u)
	return out


func _valid_copy_unit(u: BattleUnit) -> bool:
	return u.star == 1 and not u.injured and run.roster.has(u)


func _valid_release_unit(u: BattleUnit) -> bool:
	return run.roster.has(u) and u.data.cap < 3 and not u.injured


func _valid_reward_unit(u: BattleUnit) -> bool:
	return run.roster.has(u) and u.alive and not u.injured and not u.exemplary


func _accountants() -> int:
	var n := 0
	for u: BattleUnit in run.roster:
		if u.data.phong_ban == "Kế toán" and not u.injured:
			n += 1
	return n


func _bet_amount(choice_id: String) -> int:
	return int(choice_id.trim_prefix("bet_"))


## Thưởng +% máu và sát thương cho quân (đặt cờ exemplary). Không cộng dồn.
static func apply_exemplary(u: BattleUnit, rules: RunRules) -> void:
	if u.exemplary:
		return
	var b := float(rules.events["guong_mau"]["bonus"])
	u.exemplary = true
	u.max_hp *= 1.0 + b
	u.hp = u.max_hp if u.alive else u.hp
	u.attack *= 1.0 + b


## Chọn một lựa chọn. Mỗi phòng chỉ chọn một lần. Lựa chọn cần quân thì truyền `unit`.
## Không đủ điều kiện thì không đổi gì và trả UNAVAILABLE.
func choose(choice_id: String, unit: BattleUnit = null) -> int:
	if done:
		return Result.ALREADY_DONE
	if choice_id == "leave":
		done = true
		notes = [{"type": "leave"}]
		return Result.OK
	if not _choice_ids().has(choice_id):
		return Result.INVALID
	if _needs_unit(choice_id) and unit == null:
		return Result.INVALID
	if not is_available(choice_id, unit):
		return Result.UNAVAILABLE
	var c := _cfg()
	var rng := _rng(choice_id)
	notes = []
	match choice_id:
		"stay":
			var lost := _hurt(int(c["hp"]))
			var pool := MaskWorkshop.uncollected(run, catalog)
			var bp: String = pool[rng.randi_range(0, pool.size() - 1)]
			MaskWorkshop.take_blueprint(run, catalog, bp)
			notes = [{"type": "hp", "amount": -lost}, {"type": "blueprint", "id": bp}]
		"copy":
			run.spend_ink(int(c["cost"]))
			if rng.randf() < float(c["success"]):
				var clone := BattleUnit.new(unit.data, BattleUnit.Side.PLAYER)
				run.add_unit(clone)
				UnitMerge.auto_merge(run)
				notes = [{"type": "ink", "amount": -int(c["cost"])}, {"type": "copied", "id": unit.data.id}]
			else:
				notes = [{"type": "ink", "amount": -int(c["cost"])}, {"type": "jam"}]
		"open":
			if rng.randf() < float(c["fake"]):
				notes = [{"type": "fake"}, {"type": "hp", "amount": -_hurt(int(c["hp"]))}]
			else:
				var gain := rng.randi_range(int(c["ink_min"]), int(c["ink_max"]))
				run.add_ink(gain)
				notes = [{"type": "ink", "amount": gain}]
		"syringe":
			run.grant_syringe()
			notes = [{"type": "syringe"}]
		"drink":
			notes = [{"type": "hp", "amount": run.heal(int(c["heal"]))}]
		"bet_50", "bet_100", "bet_200":
			var amount := _bet_amount(choice_id)
			if rng.randf() < float(c["win"]):
				run.add_ink(amount)
				notes = [{"type": "bet_won", "amount": amount}]
			else:
				run.spend_ink(amount)
				notes = [{"type": "bet_lost", "amount": -amount}]
		"search":
			if rng.randf() < float(c["fail"]):
				notes = [{"type": "collapse"}, {"type": "hp", "amount": -_hurt(int(c["hp"]))}]
			else:
				var id: String = catalog.ids()[rng.randi_range(0, catalog.ids().size() - 1)]
				run.mask_inventory.append(Mask.new(id, Mask.Quality.NORMAL))
				notes = [{"type": "mask", "id": id}]
		"audit":
			var gain2 := mini(int(c["base"]) + int(c["per_unit"]) * _accountants(), int(c["cap"]))
			run.add_ink(gain2)
			notes = [{"type": "ink", "amount": gain2}]
		"release":
			var back := unit.ink_value
			MaskWorkshop.stash_from_unit(run, unit)
			run.remove_unit(unit)
			unit.release_refs()
			run.add_ink(back)
			notes = [{"type": "ink", "amount": back}]
		"reward":
			run.spend_ink(int(c["cost"]))
			apply_exemplary(unit, run.rules)
			notes = [{"type": "ink", "amount": -int(c["cost"])}, {"type": "exemplary"}]
		"take":
			run.add_ink(int(c["ink"]))
			run.next_battle_enemy_hp = float(c["enemy_hp"])
			notes = [{"type": "ink", "amount": int(c["ink"])}]
	done = true
	return Result.OK
