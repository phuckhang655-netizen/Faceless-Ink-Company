extends SceneTree
## Kiểm tra cơ chế nhận hình vẽ tay theo tên file.

var _f := 0
var _c := 0


func _init() -> void:
	_ex(ArtLibrary.unit_texture("khong_ton_tai") == null, "không có file thì trả null")
	var path := "res://assets/art/units/_test_unit.png"
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color.RED)
	img.save_png(path)
	_ex(FileAccess.file_exists(path), "tạo file thử")
	var tex := ImageTexture.create_from_image(img)
	ArtLibrary._cache["_test_unit"] = tex
	_ex(ArtLibrary.unit_texture("_test_unit").get_height() == 128, "đọc được hình theo id")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_c, _f])
	quit(1 if _f > 0 else 0)


func _ex(ok: bool, m: String) -> void:
	_c += 1
	if not ok:
		_f += 1
		print("LỖI: ", m)
