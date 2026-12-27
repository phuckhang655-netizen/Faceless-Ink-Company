class_name GameRoot
extends Control
## Cảnh gốc của game: giữ GameFlow, dựng thanh trên và màn hiện tại, tự lưu khi thoát hoặc xuống nền.

var flow: GameFlow
var settings: SettingsStore
var _bar: PanelContainer
var _content: Control
var _in_settings := false
var _in_howto := false
var _in_history := false
var _in_profile := false
var _confirm_exit := false   # nút Thoát ván cần bấm hai lần
var _in_workshop := false
var _in_contracts := false
var sfx: Sfx
var _last_ink := -1
var _low_hp := false
var _last_phase := -1


func _ready() -> void:
	if flow != null:   # đã được setup trước khi vào cây (test)
		return
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	settings = SettingsStore.load_settings()
	settings.apply()
	setup(GameFlow.new(RunRules.load_from_file(), UnitDatabase.load_from_file(), MaskCatalog.load_from_file(), SaveManager.new()))


## Tách khỏi _ready để test truyền GameFlow riêng (file lưu thử).
var _backdrop: TextureRect


func setup(p_flow: GameFlow) -> void:
	flow = p_flow
	sfx = Sfx.new()
	add_child(sfx)
	if settings == null:
		settings = SettingsStore.new()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiKit.COLOR_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_backdrop = TextureRect.new()
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.modulate = Color(0.30, 0.28, 0.26)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	var column := UiKit.vbox(0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	_bar = UiKit.panel(UiKit.COLOR_INK, 8)
	column.add_child(_bar)
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	column.add_child(margin)
	_content = Control.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(_content)
	flow.screen_changed.connect(func(_s: int): _refresh())
	flow.ink_changed.connect(func(): _build_bar())
	_refresh()


func _music_for_screen() -> String:
	var stage := flow.run.stage if flow.run != null and flow.screen != GameFlow.Screen.MENU else 0
	if flow.screen == GameFlow.Screen.ROOM and flow.phase == GameFlow.Phase.BATTLE and flow.special == null:
		var boss := flow.current_spec != null and flow.current_spec.type == RoomSpec.Type.BOSS
		if stage >= 1 and stage <= 5:
			return ("music_boss%d" if boss else "music_battle%d") % stage
		return "music_boss" if boss else "music_battle"
	if flow.screen == GameFlow.Screen.ENDING:
		return ""
	if stage >= 1 and stage <= 5:
		return "music_stage%d" % stage   # mỗi ải một nhạc riêng khi đi đường, mua sắm, chuẩn bị
	return "music_menu"


## Tiền và máu đổi thì kêu; kết thúc trận thì phát nhạc thắng hay thua.
func _sound_cues() -> void:
	var run := flow.run
	if run != null and flow.screen != GameFlow.Screen.MENU:
		if _last_ink >= 0 and run.ink != _last_ink:
			Sfx.play("ink_gain" if run.ink > _last_ink else "ink_spend", 60)
		_last_ink = run.ink
		var low := run.hp <= 30
		if low and not _low_hp:
			Sfx.play("warning")
		_low_hp = low
	else:
		_last_ink = -1
		_low_hp = false
	if flow.screen == GameFlow.Screen.ROOM and flow.phase == GameFlow.Phase.SETTLE and flow.room_flow != null and _last_phase != GameFlow.Phase.SETTLE:
		Sfx.play("win" if flow.room_flow.player_won() else "lose")
	_last_phase = flow.phase if flow.screen == GameFlow.Screen.ROOM else -1
	Sfx.music(_music_for_screen())


## Chữ thanh trên cùng dùng font poster.
func _hud(l: Label) -> Label:
	var f := UiKit.display_font()
	if f != null:
		l.add_theme_font_override("font", f)
	return l


func _refresh() -> void:
	_confirm_exit = false
	if _backdrop != null:
		var st := 1
		if flow.run != null and flow.screen != GameFlow.Screen.MENU:
			st = flow.run.stage
		_backdrop.texture = ArtLibrary.stage_background(st)
	UiKit.clear(_content)
	_build_bar()
	_sound_cues()
	if _in_howto:
		Screens.howto(_content, func():
			_in_howto = false
			_refresh()
		)
		return
	if _in_profile:
		Screens.profile(_content, flow, func():
			_in_profile = false
			_refresh()
		, func():
			_in_profile = false
			_in_history = true
			_refresh()
		)
		return
	if _in_history:
		Screens.history(_content, flow, func():
			_in_history = false
			_in_profile = true
			_refresh()
		)
		return
	if _in_settings:
		Screens.settings(_content, settings, func():
			_in_settings = false
			_refresh()
		)
		return
	if _in_contracts:
		ContractsScreen.build(_content, flow, close_contracts)
		return
	if _in_workshop:
		WorkshopScreen.build(_content, flow.run, flow.catalog, flow.db, close_workshop, func(): _build_bar())
		return
	if flow.story_pending():
		Screens.story(_content, flow, func():
			flow.mark_story_seen()
			_refresh()
		)
		return
	match flow.screen:
		GameFlow.Screen.MENU:
			Screens.menu(_content, flow, settings, func():
				_in_settings = true
				_refresh()
			, func():
				_in_howto = true
				_refresh()
			, func():
				_in_profile = true
				_refresh()
			)
		GameFlow.Screen.CONTRACT:
			Screens.contract(_content, flow)
		GameFlow.Screen.PATH:
			Screens.path(_content, flow)
		GameFlow.Screen.ROOM:
			_build_room()
		GameFlow.Screen.ENDING:
			Screens.ending(_content, flow, func(): flow.to_menu())


func _build_room() -> void:
	if flow.special != null:
		SpecialScreens.build(_content, flow)
		return
	if flow.room_flow == null:
		Screens.room_stub(_content, flow)
		return
	match flow.phase:
		GameFlow.Phase.PREP:
			var prep_screen := PrepScreen.new()
			_content.add_child(prep_screen)
			prep_screen.on_changed = func(): _build_bar()
			prep_screen.setup(flow.prep, func(): flow.begin_battle())
		GameFlow.Phase.BATTLE:
			var view := BattleView.new()
			view.stage_number = flow.run.stage
			_content.add_child(view)
			view.setup(flow.room_flow, flow.on_battle_over)
		_:
			BattleReport.build(_content, flow)


## Xưởng mặt nạ mở được ở màn đường đi và ở phòng chưa vào trận (chuẩn bị hoặc phòng đặc biệt).
func can_open_workshop() -> bool:
	if flow.run == null or _in_settings:
		return false
	if flow.screen == GameFlow.Screen.PATH:
		return true
	return flow.screen == GameFlow.Screen.ROOM and (flow.special != null or flow.phase == GameFlow.Phase.PREP)


func open_workshop() -> void:
	if can_open_workshop():
		_in_workshop = true
		_refresh()


func open_contracts() -> void:
	if flow.run != null and not _in_settings:
		_in_contracts = true
		_refresh()


func close_contracts() -> void:
	_in_contracts = false
	_refresh()


func close_workshop() -> void:
	_in_workshop = false
	flow.checkpoint()
	_refresh()


## Thanh trên: mực, máu, ải/phòng, hợp đồng. Ẩn ở menu và màn kết thúc.
func _build_bar() -> void:
	UiKit.clear(_bar)
	if flow.screen == GameFlow.Screen.MENU or flow.screen == GameFlow.Screen.ENDING:
		_in_workshop = false
		_in_contracts = false
	var show := flow.run != null and flow.screen != GameFlow.Screen.MENU and flow.screen != GameFlow.Screen.ENDING and not _in_settings
	_bar.visible = show
	if not show:
		return
	var run := flow.run
	var row := UiKit.hbox(24)
	row.add_child(UiKit.label("Mực: %d" % run.ink, UiKit.FONT_SMALL, UiKit.COLOR_ACCENT, false))
	row.add_child(_hud(UiKit.label("Máu: %d/%d" % [run.hp, run.max_hp], UiKit.FONT_SMALL, UiKit.COLOR_BAD if run.hp <= 30 else Color.WHITE, false)))
	row.add_child(_hud(UiKit.label("Ải %d, lớp %d · %s" % [run.stage, run.room, Difficulty.level_name(run.difficulty)], UiKit.FONT_SMALL, Color.WHITE, false)))
	row.add_child(_hud(UiKit.label("Ống tiêm: %d" % run.syringes, UiKit.FONT_SMALL, Color.WHITE, false)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var in_battle := flow.screen == GameFlow.Screen.ROOM and flow.phase == GameFlow.Phase.BATTLE and flow.special == null
	if not _in_contracts and not in_battle and flow.screen != GameFlow.Screen.CONTRACT:
		var cb := UiKit.button("Hợp đồng", Vector2(150, 44))
		cb.name = "OpenContracts"
		cb.pressed.connect(open_contracts)
		row.add_child(cb)
	if can_open_workshop() and not _in_workshop and not _in_contracts:
		var wb := UiKit.button("Xưởng", Vector2(120, 44))
		wb.name = "OpenWorkshop"
		wb.pressed.connect(open_workshop)
		row.add_child(wb)
	var xb := UiKit.button("Bấm lần nữa để thoát" if _confirm_exit else "Thoát ván", Vector2(150 if not _confirm_exit else 260, 44))
	xb.name = "ExitRun"
	xb.pressed.connect(func():
		if not _confirm_exit:
			_confirm_exit = true
			_build_bar()
			return
		_confirm_exit = false
		_in_contracts = false
		_in_workshop = false
		flow.checkpoint()   # ván đã lưu: vào lại bằng nút Tiếp tục
		flow.to_menu()
	)
	if _confirm_exit:
		UiKit.primary(xb)
	row.add_child(xb)
	_bar.add_child(row)


func _notification(what: int) -> void:
	if flow == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_WM_CLOSE_REQUEST:
		flow.checkpoint()
