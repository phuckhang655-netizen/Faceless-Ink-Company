class_name ContractManager
extends RefCounted
## Hợp đồng quỷ (mục 9 và 18 GDD): rút 3 hợp đồng đầu mỗi ải, ký 1, hiệu lực tới khi kết toán xong trận boss của ải.
## Phần "tiền, ô quân, cờ" xử lý ở đây; phần trận (hao máu, +% máu địch, +% sát thương nhận) ở ContractEffects;
## giá mua, giá bán, lương, thu hồi nằm ở Shop, RoomEconomy.

const DRAW_SALT := 13

enum Result { OK, INVALID, ALREADY_SIGNED, SLOT_LIMIT, NOT_ENOUGH_INK }

static var _catalog_cache: Dictionary = {}


static func ids() -> Array:
	return ["thu_viec", "tang_ca", "bao_hiem", "bao_mat", "hoa_hong", "mat_mat", "vay_nong", "nhan_su", "mo_rong"]


static func _info() -> Dictionary:
	if _catalog_cache.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/contracts.json"))
		if typeof(parsed) == TYPE_DICTIONARY:
			for e in parsed.get("contracts", []):
				_catalog_cache[e["id"]] = e
	return _catalog_cache


static func display_name(id: String) -> String:
	return str(_info().get(id, {}).get("ten", id))


static func cfg(run: RunState, id: String) -> Dictionary:
	return run.rules.contracts.get(id, {})


## Hợp đồng nào đang hiệu lực không (và đúng loại nếu truyền id).
static func active(run: RunState, id: String = "") -> bool:
	return run.contract_id != "" and (id == "" or run.contract_id == id)


## Rút 3 hợp đồng khác nhau, cố định theo ván và số ải (không reroll). Không rút lại hợp đồng đã ký,
## trừ khi kho hết hợp đồng mới thì cho phép lặp lại.
static func draw_offers(run: RunState, stage: int = -1) -> Array:
	var st := run.stage if stage < 0 else stage
	var pool: Array = []
	for id: String in ids():
		if not run.signed_contracts.has(id):
			pool.append(id)
	var size := int(run.rules.contracts.get("offer_size", 3))
	if pool.size() < size:
		for id: String in ids():
			if not pool.has(id):
				pool.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run.run_seed, st, DRAW_SALT)
	var out: Array = []
	while out.size() < size and not pool.is_empty():
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out


static func slot_room(run: RunState) -> int:
	return int(run.rules.contracts.get("max_extra_slots", 2)) - run.expansion_slots - run.temp_slots


static func refresh_slots(run: RunState) -> void:
	run.extra_field_slots = run.expansion_slots + run.temp_slots


## Giá ký của Mở rộng biên chế ở ải hiện tại.
static func expansion_price(run: RunState) -> int:
	return int(cfg(run, "mo_rong")["price_per_stage"]) * run.stage


## Giá giữ một ô mở rộng ở đầu ải (nửa giá ký của ải đó).
static func expansion_keep_price(run: RunState) -> int:
	return roundi(expansion_price(run) * float(cfg(run, "mo_rong")["keep_ratio"]))


## Ký hợp đồng `id`: áp phần thưởng và điều khoản tức thời. Chỉ ký 1 hợp đồng mỗi ải.
## Đủ điều kiện (đủ mực, còn chỗ ô thêm) mới ký được; nếu không thì không đổi gì.
static func sign(run: RunState, id: String, catalog: MaskCatalog = null) -> int:
	if not ids().has(id):
		return Result.INVALID
	if run.contract_id != "":
		return Result.ALREADY_SIGNED
	match id:
		"nhan_su":
			if slot_room(run) < int(cfg(run, id)["slots"]):
				return Result.SLOT_LIMIT
		"mo_rong":
			if slot_room(run) < 1:
				return Result.SLOT_LIMIT
			if run.ink < expansion_price(run):
				return Result.NOT_ENOUGH_INK
	run.contract_id = id
	run.signed_contracts.append(id)
	var c := cfg(run, id)
	match id:
		"thu_viec":
			run.add_ink(int(c["ink"]))
		"bao_mat":
			run.syringe_banned = true
		"hoa_hong":
			run.craft_extra_cost += int(c["craft_extra"])
			if catalog != null:
				var pool := MaskWorkshop.uncollected(run, catalog)
				if not pool.is_empty():
					var rng := RandomNumberGenerator.new()
					rng.seed = RunState.mix_seed(run.run_seed, run.stage, DRAW_SALT + 1)
					MaskWorkshop.take_blueprint(run, catalog, pool[rng.randi_range(0, pool.size() - 1)])
		"mat_mat":
			run.craft_no_wear = true
		"vay_nong":
			run.add_ink(int(c["ink"]))
		"nhan_su":
			run.temp_slots += int(c["slots"])
		"mo_rong":
			run.spend_ink(expansion_price(run))
			run.expansion_slots += 1
	refresh_slots(run)
	return Result.OK


## Hết hiệu lực: gọi sau khi kết toán xong trận boss của ải. Trả nợ Khoản vay nóng, gỡ mọi cờ tạm.
## Trả về mảng mô tả các việc đã xảy ra (để giao diện hiện).
static func expire(run: RunState) -> Array:
	var notes: Array = []
	var id := run.contract_id
	if id == "":
		return notes
	var c := cfg(run, id)
	match id:
		"bao_mat":
			run.syringe_banned = false
		"hoa_hong":
			run.craft_extra_cost = maxi(0, run.craft_extra_cost - int(c["craft_extra"]))
		"mat_mat":
			run.craft_no_wear = false
		"vay_nong":
			var repay := int(c["repay"])
			if run.ink >= repay:
				run.ink -= repay
				notes.append({"type": "repaid", "ink": repay})
			else:
				var paid := run.ink
				run.ink = 0
				var lost := run.lose_hp(int(c["hp_penalty"]))
				notes.append({"type": "defaulted", "ink": paid, "hp": lost})
		"nhan_su":
			run.temp_slots = maxi(0, run.temp_slots - int(c["slots"]))
	run.contract_id = ""
	refresh_slots(run)
	return notes


## Đầu ải mới (trước khi rút hợp đồng): trả phí để giữ `keep` ô mở rộng, các ô còn lại mất. Trả về số ô giữ được
## (bị giới hạn bởi số ô đang có và số mực).
static func maintain_expansion(run: RunState, keep: int) -> int:
	var price := expansion_keep_price(run)
	var kept := 0
	for i in mini(keep, run.expansion_slots):
		if run.spend_ink(price):
			kept += 1
		else:
			break
	run.expansion_slots = kept
	refresh_slots(run)
	return kept
