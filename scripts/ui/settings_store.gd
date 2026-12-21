class_name SettingsStore
extends RefCounted
## Cài đặt người chơi (hiện chỉ có âm lượng tổng), lưu ở user://settings.json.

const PATH := "user://settings.json"

var volume: float = 0.8   # 0 đến 1


static func load_settings(path: String = PATH) -> SettingsStore:
	var s := SettingsStore.new()
	if FileAccess.file_exists(path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(d) == TYPE_DICTIONARY:
			s.volume = clampf(float(d.get("volume", s.volume)), 0.0, 1.0)
	return s


func save(path: String = PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"volume": volume}))
	return true


func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
