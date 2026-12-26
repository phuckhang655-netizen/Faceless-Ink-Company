extends SceneTree
## Tỉ lệ giao diện: lưu, đọc lại, giới hạn 0.8 đến 1.3.

var errs := 0
var checks := 0

func ok(c: bool, m: String) -> void:
	checks += 1
	if not c:
		errs += 1
		print("LỖI: ", m)

func _init() -> void:
	var path := "user://settings_scale_test.json"
	var s := SettingsStore.new()
	ok(s.ui_scale == 1.0, "mặc định 100%")
	s.ui_scale = 1.15
	ok(s.save(path), "lưu được")
	var r := SettingsStore.load_settings(path)
	ok(is_equal_approx(r.ui_scale, 1.15), "đọc lại đúng")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"volume":0.5,"ui_scale":9}')
	f.close()
	ok(is_equal_approx(SettingsStore.load_settings(path).ui_scale, SettingsStore.UI_SCALE_MAX), "kẹp trần")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"volume":0.5}')
	f.close()
	ok(SettingsStore.load_settings(path).ui_scale == 1.0, "file cũ không có ui_scale")
	await process_frame
	s.ui_scale = 1.2
	s.apply()
	ok(is_equal_approx(get_root().content_scale_factor, 1.2), "áp dụng vào cửa sổ")
	s.ui_scale = 1.0
	s.apply()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [checks, errs])
	quit(errs)
