class_name SaveManager
extends RefCounted
## Ghi và đọc file lưu (mục 19 GDD): 1 ô lưu cho ván dở, tự lưu, xóa khi ván kết thúc, và hồ sơ kết thúc gần nhất.
## Ghi qua file tạm rồi đổi tên nên mất điện giữa chừng không làm hỏng file cũ.

const DEFAULT_RUN_PATH := "user://run_save.json"
const DEFAULT_RESULT_PATH := "user://last_result.json"

var run_path: String
var result_path: String


func _init(p_run_path: String = DEFAULT_RUN_PATH, p_result_path: String = DEFAULT_RESULT_PATH) -> void:
	run_path = p_run_path
	result_path = p_result_path


func has_save() -> bool:
	return FileAccess.file_exists(run_path)


## Lưu ván. Trả về true nếu ghi thành công.
func save_run(run: RunState, field: Array = [], extra: Dictionary = {}) -> bool:
	return _write(run_path, SaveData.to_dict(run, field, extra))


## Đọc ván dở. Trả về null nếu không có file, file hỏng hoặc khác phiên bản
## (giao diện khi đó hỏi người chơi bỏ ván cũ, xem `has_save()` để phân biệt "không có" với "không đọc được").
func load_run(rules: RunRules, db: UnitDatabase, out_field: Array = [], out_extra: Dictionary = {}) -> RunState:
	var d: Variant = _read(run_path)
	if d == null:
		return null
	return SaveData.from_dict(d, rules, db, out_field, out_extra)


func clear_run() -> void:
	if FileAccess.file_exists(run_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(run_path))


## Ván xong (một trong 5 kết thúc): xóa ô lưu và ghi hồ sơ cho màn hình kết thúc.
func finish_run(run: RunState, outcome: Endings.Outcome, rooms_played: int) -> bool:
	var best := ""
	var best_value := -1
	for u: BattleUnit in run.roster:
		if u.ink_value > best_value:
			best_value = u.ink_value
			best = u.data.id
	var summary := {
		"version": SaveData.VERSION, "seed": run.run_seed, "ending": outcome.ending,
		"reason": outcome.reason, "rooms": rooms_played, "ink": run.ink, "hp": run.hp,
		"best_unit": best, "best_unit_value": maxi(best_value, 0),
		"difficulty": run.difficulty, "stage": run.stage, "daily": run.daily, "relics": run.relics.size(), "won": int(run.stats.get("won", 0)), "lost": int(run.stats.get("lost", 0)),
		"top_damage": RunStats.top_damage(run.stats, 5),
		"hardest_stage": int(run.stats.get("hardest_stage", 0)), "hardest_layer": int(run.stats.get("hardest_layer", 0)),
		"hardest_type": int(run.stats.get("hardest_type", 0)), "hardest_ratio": float(run.stats.get("hardest_ratio", 2.0)),
	}
	clear_run()
	_append_history(summary)
	return _write(result_path, summary)


func history_path() -> String:
	return result_path.get_basename() + "_history.json"


## Các ván gần đây nhất, mới nhất ở đầu.
func load_history() -> Array:
	var d: Variant = _read(history_path())
	return d if typeof(d) == TYPE_ARRAY else []


func _append_history(summary: Dictionary) -> void:
	var h := load_history()
	h.push_front(summary)
	while h.size() > RunStats.KEEP_HISTORY:
		h.pop_back()
	var f := FileAccess.open(history_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(h, "", false))
		f.close()


func load_last_result() -> Dictionary:
	var d: Variant = _read(result_path)
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _write(path: String, data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "", false))  # không sắp xếp khóa: thứ tự Dictionary ảnh hưởng quyết định của game
	f.close()
	var g := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(g)
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), g) == OK


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))
