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
