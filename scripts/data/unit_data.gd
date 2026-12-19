class_name UnitData
extends RefCounted
## Dữ liệu tĩnh của một loại quân, đọc từ data/units.json.

const REQUIRED_KEYS: PackedStringArray = [
	"id", "ten", "phong_ban", "cap", "vai_tro", "gia",
	"mau", "sat_thuong", "toc_danh", "tam_danh", "giap",
]

var id: String = ""
var ten: String = ""
var phong_ban: String = ""
var cap: int = 1
var vai_tro: String = ""
var gia: int = 0
var mau: float = 0.0
var sat_thuong: float = 0.0
var toc_danh: float = 1.0
var tam_danh: int = 1
var giap: float = 0.0
var chieu_cuoi: String = ""


## Tạo UnitData từ một mục trong JSON. Trả về null nếu thiếu trường bắt buộc.
static func from_dict(d: Dictionary) -> UnitData:
	for key in REQUIRED_KEYS:
		if not d.has(key):
			push_error("UnitData: thiếu trường '%s' trong %s" % [key, str(d)])
			return null
	var u := UnitData.new()
	u.id = String(d["id"])
	u.ten = String(d["ten"])
	u.phong_ban = String(d["phong_ban"])
	u.cap = int(d["cap"])
	u.vai_tro = String(d["vai_tro"])
	u.gia = int(d["gia"])
	u.mau = float(d["mau"])
	u.sat_thuong = float(d["sat_thuong"])
	u.toc_danh = float(d["toc_danh"])
	u.tam_danh = int(d["tam_danh"])
	u.giap = float(d["giap"])
	u.chieu_cuoi = String(d.get("chieu_cuoi", ""))
	return u
