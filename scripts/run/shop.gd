class_name Shop
extends RefCounted
## Cửa hàng quân: bày bán vài quân cấp 1 và 2 (cấp 3 không bán), mua bằng mực, bán lại 70% vốn.
## Đội hình tối đa = số ô ra trận của ải + 5 ghế dự bị. Danh sách bán sinh từ hạt giống của phòng
## (cộng muối) nên mở lại cùng phòng thì thấy cùng hàng.
## Kết quả mua/bán là mã lỗi để giao diện báo đúng lý do.

enum Result { OK, INVALID_SLOT, SOLD_OUT, NOT_ENOUGH_INK, ROSTER_FULL, NOT_OWNED, NOT_SELLABLE }

const SHOP_SALT := 4

var run: RunState
var db: UnitDatabase
## Các lần gộp xảy ra sau lần mua gần nhất: mỗi phần tử {"id": String, "star": int}.
var last_merges: Array = []
var offers: Array = []  # id quân ở mỗi ô; "" nếu đã bán hết ô đó
var rerolls: int = 0     # số lần làm mới ở phòng này (mỗi lần ra hàng khác, vẫn xác định theo hạt giống)
var _room_index: int = -1


func _init(p_run: RunState, p_db: UnitDatabase, room_index: int = -1) -> void:
	run = p_run
	db = p_db
	_room_index = room_index
	_roll()


func _roll() -> void:
	var pool: Array = []
	for u: UnitData in db.purchasable():
		pool.append(u.id)
	pool.sort()  # thứ tự cố định để cùng hạt giống ra cùng hàng
	var rng := run.room_rng(_room_index, SHOP_SALT + 1000 * rerolls)
	offers = []
	for i in run.rules.shop_offer_size:
		offers.append(pool[rng.randi_range(0, pool.size() - 1)])


## Giá làm mới tăng dần theo số lần đã làm mới ở phòng này, có trần.
func reroll_cost() -> int:
	return mini(run.rules.shop_reroll_cost + run.rules.shop_reroll_step * rerolls, run.rules.shop_reroll_max)


## Làm mới cả hàng (kể cả ô đã mua), tốn mực.
func reroll() -> int:
	if not run.spend_ink(reroll_cost()):
		return Result.NOT_ENOUGH_INK
	rerolls += 1
	_roll()
	return Result.OK


func roster_capacity() -> int:
	return run.field_slots() + run.rules.bench_size


func price(slot: int) -> int:
	if slot < 0 or slot >= offers.size() or offers[slot] == "":
		return -1
	var base := db.get_unit(offers[slot]).gia
	if ContractManager.active(run, "bao_hiem"):
		return ceili(base * (1.0 + float(ContractManager.cfg(run, "bao_hiem")["price_up"])) - 0.000001)
	return base


func sell_value(unit: BattleUnit) -> int:
	if unit.injured:
		return roundi(unit.ink_value * float(ContractManager.cfg(run, "bao_hiem").get("sell_ratio", 0.5)))
	return roundi(unit.ink_value * run.rules.sell_ratio)


## Mua quân ở ô `slot`. Thành công thì quân mới (phe người chơi) nằm trong đội hình và ô đó hết hàng.
func buy(slot: int) -> int:
	last_merges = []
	if slot < 0 or slot >= offers.size():
		return Result.INVALID_SLOT
	if offers[slot] == "":
		return Result.SOLD_OUT
	var data := db.get_unit(offers[slot])
	if run.roster.size() >= roster_capacity() and not would_merge(data):
		return Result.ROSTER_FULL
	if not run.spend_ink(price(slot)):
		return Result.NOT_ENOUGH_INK
	run.add_unit(BattleUnit.new(data, BattleUnit.Side.PLAYER))
	offers[slot] = ""
	last_merges = UnitMerge.auto_merge(run)
	return Result.OK


## Mua thêm quân này có tự gộp (đã có 2 quân ★1 cùng loại) thì đội hình đầy vẫn mua được.
func would_merge(data: UnitData) -> bool:
	return data.cap < 3 and UnitMerge.matching(run, data.id, 1).size() >= UnitMerge.GROUP_SIZE - 1


## Bán một quân trong đội hình, nhận lại 70% vốn mực (làm tròn).
func sell(unit: BattleUnit) -> int:
	if unit == null or not run.roster.has(unit):
		return Result.NOT_OWNED
	if unit.data.cap >= 3 and not unit.injured:  # quân cấp 3 không bán lại (GDD), trừ khi đã bị thương do Bảo hiểm rủi ro
		return Result.NOT_SELLABLE
	var value := sell_value(unit)
	MaskWorkshop.stash_from_unit(run, unit)  # mặt nạ về kho nếu còn chỗ, hết chỗ thì mất
	run.remove_unit(unit)
	unit.release_refs()
	run.add_ink(value)
	return Result.OK
