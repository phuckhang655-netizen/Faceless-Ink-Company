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
