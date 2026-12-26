class_name SettingsStore
extends RefCounted
## Cài đặt người chơi (âm lượng tổng, tỉ lệ giao diện), lưu ở user://settings.json.

const PATH := "user://settings.json"

var volume: float = 0.8   # 0 đến 1
var difficulty: int = 0   # độ khó chọn cho ván mới (Difficulty.*), mặc định Dễ
var ui_scale: float = 1.0  # tỉ lệ giao diện (HUD), 0.8 đến 1.3

const UI_SCALE_MIN := 0.8
const UI_SCALE_MAX := 1.3


static func load_settings(path: String = PATH) -> SettingsStore:
	var s := SettingsStore.new()
	if FileAccess.file_exists(path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(d) == TYPE_DICTIONARY:
			s.volume = clampf(float(d.get("volume", s.volume)), 0.0, 1.0)
			s.difficulty = Difficulty.clamp_level(int(d.get("difficulty", 0)))
			s.ui_scale = clampf(float(d.get("ui_scale", s.ui_scale)), UI_SCALE_MIN, UI_SCALE_MAX)
	return s


func save(path: String = PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"volume": volume, "ui_scale": ui_scale, "difficulty": difficulty}))
	return true


func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.content_scale_factor = ui_scale
