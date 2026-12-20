class_name MaskWorkshop
extends RefCounted
## Bản vẽ, chế, sửa và gắn mặt nạ (mục 8 và 17 GDD). Mọi hàm là static trên RunState.

const OFFER_SALT := 11
const CRAFT_SALT := 12
const OFFER_SIZE := 3

enum Result { OK, NO_BLUEPRINT, INVENTORY_FULL, NOT_ENOUGH_INK, INVALID, ALREADY_MASKED, NOT_OWNED, NO_MASK, SAME_UNIT }


# --- Bản vẽ ---

## Các bản vẽ chưa từng nhặt, theo thứ tự cố định.
static func uncollected(run: RunState, catalog: MaskCatalog) -> Array:
	var out: Array = []
	for id: String in catalog.ids():
		if not run.blueprints_collected.has(id):
			out.append(id)
	return out


## Đề nghị tối đa 3 bản vẽ chưa nhặt cho phòng này (cố định theo hạt giống phòng, không reroll).
static func offer_blueprints(run: RunState, catalog: MaskCatalog, room_index: int) -> Array:
	var pool := uncollected(run, catalog)
	var rng := run.room_rng(room_index, OFFER_SALT)
	var out: Array = []
	while out.size() < OFFER_SIZE and not pool.is_empty():
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out


## Nhận bản vẽ (độ mòn 0). Mỗi loại chỉ nhặt 1 lần mỗi ván.
static func take_blueprint(run: RunState, catalog: MaskCatalog, id: String) -> bool:
	if not catalog.has(id) or run.blueprints_collected.has(id):
		return false
	run.blueprints_collected.append(id)
	run.blueprint_wear[id] = 0
	return true


# --- Chế ---

static func craft_cost(run: RunState) -> int:
	return int(run.rules.masks["craft_cost"]) + run.craft_extra_cost


## Xác suất [Thường, Hiếm, Truyền thuyết] (tổng 100) theo độ mòn hiện tại.
static func quality_chances(run: RunState, wear: int) -> Array:
	for band in run.rules.masks["quality_bands"]:
		if wear <= int(band["max_wear"]):
			return band["chance"]
	return run.rules.masks["quality_bands"].back()["chance"]


## Một lần chế có thể làm bản vẽ hỏng không (có kết quả khả dĩ đẩy độ mòn lên 100). Giao diện dùng để cảnh báo.
static func may_break(run: RunState, id: String) -> bool:
	if run.craft_no_wear or not run.blueprint_wear.has(id):
		return false
	var wear: int = run.blueprint_wear[id]
	var chances := quality_chances(run, wear)
	for q in 3:
		if int(chances[q]) > 0 and wear + int(run.rules.masks["wear_add"][q]) >= 100:
			return true
	return false


## Chế 1 mặt nạ từ bản vẽ `id`. Thành công thì mặt nạ vào kho; bản vẽ mòn thêm (hỏng và mất nếu đạt 100).
## Trả về Result; mặt nạ mới ở run.mask_inventory.back() khi OK.
static func craft(run: RunState, id: String) -> int:
	if not run.blueprint_wear.has(id):
		return Result.NO_BLUEPRINT
	if run.mask_inventory.size() >= int(run.rules.masks["inventory_max"]):
		return Result.INVENTORY_FULL
	if run.ink < craft_cost(run):
		return Result.NOT_ENOUGH_INK
	var wear: int = run.blueprint_wear[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run.run_seed, run.masks_crafted, CRAFT_SALT)
	var chances := quality_chances(run, wear)
	var roll := rng.randi_range(1, 100)
	var quality := Mask.Quality.NORMAL
	var acc := 0
	for q in 3:
		acc += int(chances[q])
		if roll <= acc:
			quality = q
			break
	run.spend_ink(craft_cost(run))
	run.masks_crafted += 1
	run.mask_inventory.append(Mask.new(id, quality))
	if not run.craft_no_wear:
		wear += int(run.rules.masks["wear_add"][quality])
		if wear >= 100:
			run.blueprint_wear.erase(id)
		else:
			run.blueprint_wear[id] = wear
	return Result.OK


## Sửa bản vẽ: giảm `percent` độ mòn (bội của 10), 6 mực mỗi 10%.
static func repair(run: RunState, id: String, percent: int) -> int:
	if not run.blueprint_wear.has(id):
		return Result.NO_BLUEPRINT
	var wear: int = run.blueprint_wear[id]
	if percent <= 0 or percent % 10 != 0 or percent > wear:
		return Result.INVALID
	var cost := percent / 10 * int(run.rules.masks["repair_cost_per_10"])
	if not run.spend_ink(cost):
		return Result.NOT_ENOUGH_INK
	run.blueprint_wear[id] = wear - percent
	return Result.OK


# --- Gắn / gỡ ---

## Gắn mặt nạ từ kho lên quân: miễn phí.
static func attach(run: RunState, mask: Mask, unit: BattleUnit) -> int:
	if mask == null or not run.mask_inventory.has(mask):
		return Result.NO_MASK
	if unit == null or not run.roster.has(unit):
		return Result.NOT_OWNED
	if unit.mask != null:
		return Result.ALREADY_MASKED
	run.mask_inventory.erase(mask)
	unit.mask = mask
	return Result.OK


## Gỡ mặt nạ khỏi quân về kho: tốn 10 mực, cần chỗ trong kho.
static func detach(run: RunState, unit: BattleUnit) -> int:
	if unit == null or not run.roster.has(unit):
		return Result.NOT_OWNED
	if unit.mask == null:
		return Result.NO_MASK
	if run.mask_inventory.size() >= int(run.rules.masks["inventory_max"]):
		return Result.INVENTORY_FULL
	if not run.spend_ink(int(run.rules.masks["swap_cost"])):
		return Result.NOT_ENOUGH_INK
	run.mask_inventory.append(unit.mask)
	unit.mask = null
	return Result.OK


## Chuyển mặt nạ trực tiếp từ quân này sang quân khác (quân đích chưa đeo): tốn 10 mực.
static func move(run: RunState, from: BattleUnit, to: BattleUnit) -> int:
	if from == null or to == null or not run.roster.has(from) or not run.roster.has(to):
		return Result.NOT_OWNED
	if from == to:
		return Result.SAME_UNIT
	if from.mask == null:
		return Result.NO_MASK
	if to.mask != null:
		return Result.ALREADY_MASKED
	if not run.spend_ink(int(run.rules.masks["swap_cost"])):
		return Result.NOT_ENOUGH_INK
	to.mask = from.mask
	from.mask = null
	return Result.OK


## Bỏ một mặt nạ trong kho (miễn phí).
static func discard(run: RunState, mask: Mask) -> bool:
	return _erase(run.mask_inventory, mask)


static func _erase(arr: Array, item: Variant) -> bool:
	var i := arr.find(item)
	if i < 0:
		return false
	arr.remove_at(i)
	return true


## Mặt nạ của quân rời đội (bán): về kho nếu còn chỗ, hết chỗ thì mất. Trả về true nếu về được kho.
static func stash_from_unit(run: RunState, unit: BattleUnit) -> bool:
	if unit.mask == null:
		return true
	var kept := run.mask_inventory.size() < int(run.rules.masks["inventory_max"])
	if kept:
		run.mask_inventory.append(unit.mask)
	unit.mask = null
	return kept
