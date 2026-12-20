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


func _init(p_run: RunState, p_db: UnitDatabase, room_index: int = -1) -> void:
	run = p_run
	db = p_db
	var pool: Array = []
	for u: UnitData in db.purchasable():
		pool.append(u.id)
	pool.sort()  # thứ tự cố định để cùng hạt giống ra cùng hàng
	var rng := run.room_rng(room_index, SHOP_SALT)
	for i in run.rules.shop_offer_size:
		offers.append(pool[rng.randi_range(0, pool.size() - 1)])


func roster_capacity() -> int:
	return run.field_slots() + run.rules.bench_size


func price(slot: int) -> int:
	if slot < 0 or slot >= offers.size() or offers[slot] == "":
		return -1
	return db.get_unit(offers[slot]).gia


func sell_value(unit: BattleUnit) -> int:
	return roundi(unit.ink_value * run.rules.sell_ratio)


## Mua quân ở ô `slot`. Thành công thì quân mới (phe người chơi) nằm trong đội hình và ô đó hết hàng.
func buy(slot: int) -> int:
	last_merges = []
	if slot < 0 or slot >= offers.size():
		return Result.INVALID_SLOT
	if offers[slot] == "":
		return Result.SOLD_OUT
	if run.roster.size() >= roster_capacity():
		return Result.ROSTER_FULL
	var data := db.get_unit(offers[slot])
	if not run.spend_ink(data.gia):
		return Result.NOT_ENOUGH_INK
	run.add_unit(BattleUnit.new(data, BattleUnit.Side.PLAYER))
	offers[slot] = ""
	last_merges = UnitMerge.auto_merge(run)
	return Result.OK


## Bán một quân trong đội hình, nhận lại 70% vốn mực (làm tròn).
func sell(unit: BattleUnit) -> int:
	if unit == null or not run.roster.has(unit):
		return Result.NOT_OWNED
	if unit.data.cap >= 3:  # quân cấp 3 không bán lại (GDD)
		return Result.NOT_SELLABLE
	var value := sell_value(unit)
	MaskWorkshop.stash_from_unit(run, unit)  # mặt nạ về kho nếu còn chỗ, hết chỗ thì mất
	run.remove_unit(unit)
	unit.release_refs()
	run.add_ink(value)
	return Result.OK
