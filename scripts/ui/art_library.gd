class_name ArtLibrary
extends RefCounted
## Tìm hình vẽ tay theo quy ước tên file: assets/art/units/<id quân>.png (xem assets/art/README.md).
## Chưa có file thì trả null để nơi dùng rơi về hình tạm.

const UNIT_DIR := "res://assets/art/units/"
static var _cache: Dictionary = {}


static func unit_texture(unit_id: String) -> Texture2D:
	if not _cache.has(unit_id):
		var path := UNIT_DIR + unit_id + ".png"
		_cache[unit_id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[unit_id]


const BG_FILES := ["stage_1_xuong_in", "stage_2_thu_vien", "stage_3_toa_soan", "stage_4_phong_tai_chinh", "stage_5_phong_chu_tich"]
const BG_DIR := "res://assets/art/backgrounds/"
const MASK_DIR := "res://assets/art/masks/"


## Nền trận của ải `stage` (1 đến 5), null nếu chưa có file.
static func stage_background(stage: int) -> Texture2D:
	if stage < 1 or stage > BG_FILES.size():
		return null
	return _load_cached(BG_DIR + BG_FILES[stage - 1] + ".jpg")


## Icon mặt nạ theo id (assets/art/masks/<id>.png), null nếu chưa có.
static func mask_texture(mask_id: String) -> Texture2D:
	return _load_cached(MASK_DIR + mask_id + ".png")


static func _load_cached(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


# ---------- Hoạt ảnh (sprite sheet) ----------
const ANIM_DIR := "res://assets/art/anims/"
## Tốc độ khung hình cho từng hoạt ảnh; loop = lặp, ngược lại chạy một lần rồi về trạng thái cũ.
const ANIMS := {
	"idle": {"fps": 6.0, "loop": true},
	"walk": {"fps": 10.0, "loop": true},
	"attack": {"fps": 14.0, "loop": false},
	"ultimate": {"fps": 12.0, "loop": false},
	"hit": {"fps": 10.0, "loop": false},
	"death": {"fps": 10.0, "loop": false},
}


## Sprite sheet ngang assets/art/anims/<id quân>/<tên>.png, mọi khung cùng cỡ tỉ lệ 1:2 (rộng : cao).
## Trả về {tex, frames, fps, loop} hoặc rỗng nếu chưa có file. Số khung = rộng ảnh / (cao ảnh / 2).
static func anim(unit_id: String, anim_name: String) -> Dictionary:
	var key := "anim:%s:%s" % [unit_id, anim_name]
	if not _cache.has(key):
		var tex := _load_cached(ANIM_DIR + unit_id + "/" + anim_name + ".webp")
		if tex == null:
			tex = _load_cached(ANIM_DIR + unit_id + "/" + anim_name + ".png")
		var d: Dictionary = {}
		if tex != null and tex.get_height() > 0:
			var frames := maxi(1, roundi(float(tex.get_width()) / (float(tex.get_height()) * 0.5)))
			var meta := _frames_meta(unit_id)
			if meta.has(anim_name):
				frames = int(meta[anim_name].get("frames", frames))
			d = {"tex": tex, "frames": frames, "fps": ANIMS[anim_name]["fps"], "loop": ANIMS[anim_name]["loop"]}
		_cache[key] = d
	return _cache[key]


## frames.json (tuỳ chọn) trong thư mục hoạt ảnh của quân: {"attack": {"frames": 6}} cho sheet có khung rộng hơn 1:2.
static func _frames_meta(unit_id: String) -> Dictionary:
	var key := "meta:" + unit_id
	if not _cache.has(key):
		var d: Dictionary = {}
		var path := ANIM_DIR + unit_id + "/frames.json"
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				d = parsed
		_cache[key] = d
	return _cache[key]


static func anim_duration(a: Dictionary) -> float:
	return float(a["frames"]) / float(a["fps"])
