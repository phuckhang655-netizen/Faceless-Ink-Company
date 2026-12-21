class_name SpeedButton
extends Button
## Nút đổi tốc độ trận (x1 / x2). Gắn với một BattleClock bằng bind().

var _clock: BattleClock = null


func _init() -> void:
	custom_minimum_size = Vector2(160, 80)
	add_theme_font_size_override("font_size", 36)
	focus_mode = Control.FOCUS_NONE
	UiKit.style_button(self)


func bind(clock: BattleClock) -> void:
	_clock = clock
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	_refresh()


func _on_pressed() -> void:
	if _clock == null:
		return
	_clock.toggle()
	_refresh()


func _refresh() -> void:
	text = _clock.label() if _clock != null else "x1"
