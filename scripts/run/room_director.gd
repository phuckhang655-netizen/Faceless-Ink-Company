class_name RoomDirector
extends RefCounted
## Điểm vào duy nhất cho một phòng: tạo đúng bộ xử lý theo loại phòng.
##   Trận thường / Elite / Boss -> RoomFlow (đã gắn synergy, thư viện mặt nạ để có phần thưởng)
##   Máy nước -> WaterMachine, Sự kiện -> EventRoom, Cửa hàng đặc biệt -> BlackMarket, Phòng nghỉ -> RestRoom
## Nơi gọi chịu trách nhiệm gọi run.advance_room() khi xong phòng.

var run: RunState
var db: UnitDatabase
var catalog: MaskCatalog
var config: BattleConfig
var table: SynergyTable


func _init(p_run: RunState, p_db: UnitDatabase, p_catalog: MaskCatalog, p_config: BattleConfig, p_table: SynergyTable = null) -> void:
	run = p_run
	db = p_db
	catalog = p_catalog
	config = p_config
	table = p_table


## Mở phòng. Trả về bộ xử lý của loại phòng đó.
func open(spec: RoomSpec) -> Object:
	match spec.type:
		RoomSpec.Type.WATER_MACHINE:
			return WaterMachine.new(run, spec.index)
		RoomSpec.Type.EVENT:
			return EventRoom.new(run, catalog, spec.index)
		RoomSpec.Type.SPECIAL_SHOP:
			return BlackMarket.new(run, db, catalog, spec.index)
		RoomSpec.Type.REST:
			return RestRoom.new(run, spec.index)
	var flow := RoomFlow.new(run, spec, config)
	flow.synergy_table = table
	flow.unit_db = db
	flow.mask_catalog = catalog
	return flow
