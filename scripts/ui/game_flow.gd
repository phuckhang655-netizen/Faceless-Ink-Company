class_name GameFlow
extends RefCounted
## Luồng màn hình của cả ván (mục 20 GDD), không chứa giao diện nên chạy và kiểm tra được không cần màn hình.
## Menu -> (Chọn hợp đồng ở phòng 1 mỗi ải) -> Đường đi -> Phòng -> ... -> Kết thúc -> Menu.
## Mọi điểm chuyển đều tự lưu qua RunSession.

signal screen_changed(screen: int)

enum Screen { MENU, CONTRACT, PATH, ROOM, ENDING }

var rules: RunRules
var db: UnitDatabase
var catalog: MaskCatalog
var store: SaveManager
var session: RunSession
var plan: RunPlan = null
var screen: int = Screen.MENU
var current_spec: RoomSpec = null
var ending: Endings.Outcome = null
var last_seed: int = -1
var table: SynergyTable
## Phòng chiến đấu đang mở: cửa hàng, mô hình xếp đội hình, và đã bấm Bắt đầu trận chưa.
var shop: Shop = null
var prep: PrepModel = null
var battle_started: bool = false
var _pending_extra: Dictionary = {}   # dữ liệu phòng đọc từ file lưu, áp khi vào lại đúng phòng


func _init(p_rules: RunRules, p_db: UnitDatabase, p_catalog: MaskCatalog, p_store: SaveManager) -> void:
	rules = p_rules
	db = p_db
	catalog = p_catalog
	store = p_store
	session = RunSession.new(rules, db, store)
	table = SynergyTable.load_from_file()


var run: RunState:
	get:
		return session.run


func has_save() -> bool:
	return store.has_save()


## Ván mới. `seed_text` là chuỗi người chơi nhập ("" = ngẫu nhiên). Trả về false nếu chuỗi không phải số nguyên không âm.
func new_game(seed_text: String = "") -> bool:
	var s := -1
	var t := seed_text.strip_edges()
	if t != "":
		if not t.is_valid_int() or t.to_int() < 0:
			return false
		s = t.to_int() & 0x7FFFFFFF
	session.new_game(s)
	last_seed = run.run_seed
	_after_load()
	return true


## Tiếp tục ván dở. false nếu không có hoặc file hỏng (giao diện hỏi bỏ ván cũ).
func continue_game() -> bool:
	_pending_extra = {}
	if session.resume([], _pending_extra) == null:
		return false
	last_seed = run.run_seed
	_after_load()
	return true


## Bỏ ván dở (sau khi người chơi xác nhận).
func abandon() -> void:
	store.clear_run()


func _after_load() -> void:
	ending = null
	plan = RunPlan.generate(rules, run.run_seed)
	_go(Screen.CONTRACT if needs_contract() else Screen.PATH)


func needs_contract() -> bool:
	return run != null and run.room == 1 and run.contract_id == ""


# ---------- Chọn hợp đồng ----------

func contract_offers() -> Array:
	return ContractManager.draw_offers(run)


## Đầu ải 2 trở đi: số ô mở rộng đang giữ và giá giữ mỗi ô (0 nếu không có).
func expansion_to_keep() -> int:
	return run.expansion_slots if run.stage > 1 else 0


func keep_price() -> int:
	return ContractManager.expansion_keep_price(run)


## Quyết định giữ bao nhiêu ô mở rộng (trả phí). Gọi một lần, trước khi ký.
func keep_expansion(count: int) -> int:
	return ContractManager.maintain_expansion(run, count)


func sign_contract(id: String) -> int:
	var r := ContractManager.sign(run, id, catalog)
	if r == ContractManager.Result.OK:
		session.checkpoint()
		_go(Screen.PATH)
	return r


# ---------- Đường đi ----------

## 5 phòng của ải hiện tại. Mỗi phần tử: {room, label, state ("done", "current", "future"), hidden}.
## Phòng 3 và 4 hiện dấu hỏi cho tới khi tới nơi.
func path_rooms() -> Array:
	var out: Array = []
	for rm in range(1, RunRules.ROOMS_PER_STAGE + 1):
		var spec := plan.get_room_at(run.stage, rm)
		var state := "future"
		if rm < run.room:
			state = "done"
		elif rm == run.room:
			state = "current"
		var hidden := (rm == 3 or rm == 4) and rm > run.room
		out.append({"room": rm, "label": "?" if hidden else spec.label(), "state": state, "hidden": hidden, "spec": spec})
	return out


func stage_name() -> String:
	return plan.get_room_at(run.stage, 1).stage_name


func enter_room() -> void:
	current_spec = plan.get_room(run.room_index())
	battle_started = false
	shop = null
	prep = null
	if current_spec.has_battle():
		shop = Shop.new(run, db, current_spec.index)
		if int(_pending_extra.get("room", -1)) == current_spec.index:
			SaveData.restore_room(shop, _pending_extra)
		prep = PrepModel.new(run, db, shop, table)
	_pending_extra = {}
	_go(Screen.ROOM)


## Bấm Bắt đầu trận ở màn chuẩn bị. Màn trận thật làm ở việc sau; hiện chuyển sang màn tạm.
func begin_battle() -> void:
	battle_started = true
	_go(Screen.ROOM)


## Phòng hiện tại đã xong hẳn (sau tổng kết và nhận thưởng). `won`: thắng trận (phòng không đánh nhau tính là true).
func finish_room(won: bool = true) -> void:
	shop = null
	prep = null
	var eo := session.complete_room(current_spec, won)
	if eo != null:
		ending = eo
		_go(Screen.ENDING)
		return
	_go(Screen.CONTRACT if needs_contract() else Screen.PATH)


## Hồ sơ ván vừa kết thúc (kết thúc, lý do, seed, số phòng, mực, quân mạnh nhất).
func ending_record() -> Dictionary:
	return store.load_last_result()


func to_menu() -> void:
	_go(Screen.MENU)


## Lưu ngay (khi thoát hoặc đưa app xuống nền). Chỉ lưu khi đang giữa ván.
func checkpoint() -> void:
	if run != null and screen != Screen.MENU and screen != Screen.ENDING:
		var extra: Dictionary = {}
		if screen == Screen.ROOM and shop != null and current_spec != null:
			extra = SaveData.room_extra(shop)
			extra["room"] = current_spec.index
		session.checkpoint([], extra)


func _go(s: int) -> void:
	screen = s
	screen_changed.emit(s)
