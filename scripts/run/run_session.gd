class_name RunSession
extends RefCounted
## Vòng đời một ván gắn với file lưu (mục 19 GDD): ván mới, tiếp tục ván dở, tự lưu mỗi khi qua phòng, kết thúc.
## Giao diện chỉ cần: new_game() hoặc resume(), chơi phòng, rồi complete_room() sau khi nhận thưởng xong.
## Thoát giữa trận: không có gì để lưu thêm. Lần mở lại đọc điểm lưu của đầu phòng nên quay về pha chuẩn bị của cùng phòng.

var rules: RunRules
var db: UnitDatabase
var store: SaveManager
var run: RunState = null


func _init(p_rules: RunRules, p_db: UnitDatabase, p_store: SaveManager) -> void:
	rules = p_rules
	db = p_db
	store = p_store


func has_unfinished() -> bool:
	return store.has_save()


## Bắt đầu ván mới (bỏ ô lưu cũ nếu có; giao diện phải hỏi xác nhận trước). seed < 0 nghĩa là chọn ngẫu nhiên.
func new_game(seed: int = -1, difficulty: int = 0) -> RunState:
	_drop_current()
	store.clear_run()
	var s := seed if seed >= 0 else (Time.get_ticks_usec() ^ int(Time.get_unix_time_from_system())) & 0x7FFFFFFF
	rules.difficulty = Difficulty.clamp_level(difficulty)
	run = RunState.new(rules, s)
	checkpoint()
	return run


## Tiếp tục ván dở. Trả về null nếu không có hoặc file không đọc được (giao diện hỏi bỏ ván cũ).
func resume(out_field: Array = [], out_extra: Dictionary = {}) -> RunState:
	_drop_current()
	run = store.load_run(rules, db, out_field, out_extra)
	return run


## Lưu ngay (đầu mỗi phòng, khi thoát hoặc đưa app xuống nền).
func checkpoint(field: Array = [], extra: Dictionary = {}) -> bool:
	return run != null and store.save_run(run, field, extra)


## Gọi khi phòng `spec` đã xong hẳn (sau tổng kết, ống tiêm và nhận thưởng). Ván kết thúc thì xóa ô lưu và trả về Outcome;
## chưa kết thúc thì sang phòng kế, lưu, và trả về null.
func complete_room(spec: RoomSpec, won: bool) -> Endings.Outcome:
	var eo := Endings.check(run, spec, won, Endings.cheapest_unit_price(run, db))
	if eo != null:
		store.finish_run(run, eo, run.rooms_done())
		return eo
	run.advance_room()
	checkpoint()
	return null


func _drop_current() -> void:
	if run != null:
		run.release()
		run = null
