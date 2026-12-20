class_name BlackMarket
extends RefCounted
## Chợ đen (phòng 3, mục 16 GDD): 5 ô hàng rút theo seed phòng, mỗi ô mua một lần, không làm mới.
##   3 quân cấp 1 hoặc 2 (giá thường −30%), 1 bản vẽ chưa nhặt (150 mực), 1 ống tiêm (120 mực, không tính vào giới hạn mỗi ải
##   nhưng vẫn giữ tối đa 2). Bảo hiểm rủi ro (+20% giá mua quân) cũng áp vào quân ở đây.

const MARKET_SALT := 18

enum Result { OK, INVALID_SLOT, SOLD_OUT, NOT_ENOUGH_INK, ROSTER_FULL, UNAVAILABLE }
enum SlotKind { UNIT, BLUEPRINT, SYRINGE }

var run: RunState
var db: UnitDatabase
var catalog: MaskCatalog
var slots: Array = []   # mỗi ô {"kind", "id", "sold"}
var last_merges: Array = []


func _init(p_run: RunState, p_db: UnitDatabase, p_catalog: MaskCatalog, room_index: int = -1) -> void:
	run = p_run
	db = p_db
	catalog = p_catalog
	var rng := run.room_rng(room_index, MARKET_SALT)
	var pool: Array = []
	for u: UnitData in db.purchasable():
		pool.append(u.id)
	pool.sort()
	for i in int(run.rules.black_market["unit_slots"]):
		slots.append({"kind": SlotKind.UNIT, "id": pool[rng.randi_range(0, pool.size() - 1)], "sold": false})
	var bp := MaskWorkshop.uncollected(run, catalog)
	slots.append({"kind": SlotKind.BLUEPRINT, "id": bp[rng.randi_range(0, bp.size() - 1)] if not bp.is_empty() else "", "sold": bp.is_empty()})
	slots.append({"kind": SlotKind.SYRINGE, "id": "syringe", "sold": false})


func price(slot: int) -> int:
	if slot < 0 or slot >= slots.size():
		return -1
	var s: Dictionary = slots[slot]
	match s["kind"]:
		SlotKind.UNIT:
			var base := float(db.get_unit(s["id"]).gia)
			if ContractManager.active(run, "bao_hiem"):
				base *= 1.0 + float(ContractManager.cfg(run, "bao_hiem")["price_up"])
			return roundi(base * (1.0 - float(run.rules.black_market["unit_discount"])))
		SlotKind.BLUEPRINT:
			return int(run.rules.black_market["blueprint_price"])
		SlotKind.SYRINGE:
			return int(run.rules.black_market["syringe_price"])
	return -1


func buy(slot: int) -> int:
	last_merges = []
	if slot < 0 or slot >= slots.size():
		return Result.INVALID_SLOT
	var s: Dictionary = slots[slot]
	if s["sold"]:
		return Result.SOLD_OUT
	match s["kind"]:
		SlotKind.UNIT:
			if run.roster.size() >= run.field_slots() + run.rules.bench_size:
				return Result.ROSTER_FULL
		SlotKind.SYRINGE:
			if run.syringes >= int(run.rules.syringe["hold_max"]):
				return Result.UNAVAILABLE
	if not run.spend_ink(price(slot)):
		return Result.NOT_ENOUGH_INK
	match s["kind"]:
		SlotKind.UNIT:
			run.add_unit(BattleUnit.new(db.get_unit(s["id"]), BattleUnit.Side.PLAYER))
			last_merges = UnitMerge.auto_merge(run)
		SlotKind.BLUEPRINT:
			MaskWorkshop.take_blueprint(run, catalog, s["id"])
		SlotKind.SYRINGE:
			run.syringes += 1
	s["sold"] = true
	return Result.OK
