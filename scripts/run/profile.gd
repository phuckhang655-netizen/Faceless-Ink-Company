class_name PlayerProfile
extends RefCounted
## Hồ sơ nhân viên (tiến trình qua nhiều ván): kinh nghiệm, cấp bậc, thống kê, kết thúc đã thấy, thành tựu.
## Cấp bậc cho thưởng nhỏ: mỗi cấp +15 mực khởi đầu (tối đa cấp 10 = +135).
## Ghi một lần khi ván kết thúc (record_run); file lưu riêng, không dính ván.

const XP_PER_LEVEL := 150
const MAX_LEVEL := 10
const START_INK_PER_LEVEL := 15
const XP_PER_ROOM := 10
const XP_GOOD_ENDING := 100
const XP_OTHER_ENDING := 20
const RANKS := ["Thực tập sinh", "Nhân viên", "Nhân viên chính thức", "Tổ phó", "Tổ trưởng", "Trưởng nhóm", "Phó phòng", "Trưởng phòng", "Phó giám đốc", "Cựu nhân viên huyền thoại"]

## id -> [tên, mô tả]
const ACHIEVEMENTS := {
	"an_tuong": ["Ấn tượng ban đầu", "Kết thúc một ván bất kỳ."],
	"doi_luong": ["Đòi được lương", "Đạt kết thúc Good ending."],
	"du_ket_thuc": ["Sưu tầm kết thúc", "Xem đủ 5 kết thúc."],
	"khong_thua": ["Bách chiến bách thắng", "Thắng cả ván mà không thua trận nào."],
	"dia_nguc": ["Sống sót địa ngục", "Đạt Good ending ở độ khó Địa ngục."],
	"qua_ai_3": ["Đi sâu vào công ty", "Tới được ải 3."],
	"suu_tam": ["Nhà sưu tập", "Có 4 di vật trong một ván."],
	"sat_nut": ["Thoát hiểm", "Thắng một trận mà chỉ còn dưới 10% máu."],
	"cap_5": ["Lên chức", "Đạt cấp bậc thứ 5."],
	"hang_ngay": ["Đi làm đều đặn", "Chơi xong một màn hằng ngày."],
	"hang_ngay_thang": ["Nhân viên của ngày", "Đạt Good ending ở màn hằng ngày."],
}

var path: String
var xp: int = 0
var runs: int = 0
var good_runs: int = 0
var best_rooms: int = 0
var endings_seen: Array = []
var unlocked: Array = []
var daily_started: int = 0     # ngày (YYYYMMDD) đã bắt đầu màn hằng ngày gần nhất
var daily_results: Dictionary = {}   # "YYYYMMDD" -> {rooms, ending}

const DAILY_DIFFICULTY := 2   # Khó
const DAILY_XP_MULT := 2


static func today() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d["year"]) * 10000 + int(d["month"]) * 100 + int(d["day"])


static func daily_seed(date: int) -> int:
	return (date * 2654435761) & 0x7FFFFFFF


func daily_available(date: int) -> bool:
	return daily_started != date


func _init(p_path: String) -> void:
	path = p_path
	load_file()


func level() -> int:
	return mini(1 + xp / XP_PER_LEVEL, MAX_LEVEL)


func rank_name() -> String:
	return String(RANKS[level() - 1])


func start_ink_bonus() -> int:
	return (level() - 1) * START_INK_PER_LEVEL


## Kinh nghiệm còn thiếu để lên cấp kế (0 nếu đã tối đa).
func xp_to_next() -> int:
	return 0 if level() >= MAX_LEVEL else level() * XP_PER_LEVEL - xp


static func xp_for(rec: Dictionary) -> int:
	var good := int(rec.get("ending", -1)) == Endings.Ending.GOOD
	var xp := int(rec.get("rooms", 0)) * XP_PER_ROOM + (XP_GOOD_ENDING if good else XP_OTHER_ENDING)
	return xp * DAILY_XP_MULT if int(rec.get("daily", 0)) > 0 else xp


## Ghi kết quả một ván. Trả về {"xp": số kinh nghiệm nhận, "new": [id thành tựu mới], "level_up": bool}.
func record_run(rec: Dictionary) -> Dictionary:
	var gained := xp_for(rec)
	var old_level := level()
	xp += gained
	runs += 1
	var e := int(rec.get("ending", -1))
	if e == Endings.Ending.GOOD:
		good_runs += 1
	best_rooms = maxi(best_rooms, int(rec.get("rooms", 0)))
	if int(rec.get("daily", 0)) > 0:
		daily_results[str(int(rec["daily"]))] = {"rooms": int(rec.get("rooms", 0)), "ending": e}
	if not endings_seen.has(e):
		endings_seen.append(e)
	var fresh: Array = []
	for id in ACHIEVEMENTS:
		if not unlocked.has(id) and _earned(String(id), rec):
			unlocked.append(id)
			fresh.append(id)
	save_file()
	return {"xp": gained, "new": fresh, "level_up": level() > old_level}


func _earned(id: String, rec: Dictionary) -> bool:
	var good := int(rec.get("ending", -1)) == Endings.Ending.GOOD
	match id:
		"an_tuong":
			return true
		"doi_luong":
			return good
		"du_ket_thuc":
			return endings_seen.size() >= 5
		"khong_thua":
			return good and int(rec.get("lost", 0)) == 0
		"dia_nguc":
			return good and int(rec.get("difficulty", 0)) >= Difficulty.COUNT - 1
		"qua_ai_3":
			return int(rec.get("stage", 1)) >= 3
		"suu_tam":
			return int(rec.get("relics", 0)) >= 4
		"sat_nut":
			var r := float(rec.get("hardest_ratio", 2.0))
			return r > 0.0 and r < 0.1
		"cap_5":
			return level() >= 5
		"hang_ngay":
			return int(rec.get("daily", 0)) > 0
		"hang_ngay_thang":
			return good and int(rec.get("daily", 0)) > 0
	return false


func save_file() -> bool:
	var d := {"xp": xp, "runs": runs, "good_runs": good_runs, "best_rooms": best_rooms, "endings_seen": endings_seen, "unlocked": unlocked, "daily_started": daily_started, "daily_results": daily_results}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "", false))
	f.close()
	return true


func load_file() -> void:
	if not FileAccess.file_exists(path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		return
	xp = int(d.get("xp", 0))
	runs = int(d.get("runs", 0))
	good_runs = int(d.get("good_runs", 0))
	best_rooms = int(d.get("best_rooms", 0))
	daily_started = int(d.get("daily_started", 0))
	daily_results = d.get("daily_results", {}).duplicate() if typeof(d.get("daily_results", {})) == TYPE_DICTIONARY else {}
	endings_seen = _ints(d.get("endings_seen", []))
	unlocked = d.get("unlocked", []).duplicate() if typeof(d.get("unlocked", [])) == TYPE_ARRAY else []


static func _ints(v: Variant) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for x in v:
			out.append(int(x))
	return out
