class_name BattleView
extends Control
## Màn trận đánh (mục 20 GDD): sân 3D trong một SubViewport, thanh máu và thanh chiêu cuối vẽ phủ lên,
## nút tăng tốc ×1/×2, đồng hồ trận, luật boss. Chạy RoomFlow đã bắt đầu trận (flow.state == BATTLE).
## Trận luôn chạy bằng bước cố định nên kết quả không đổi theo tốc độ; "Bỏ qua" chạy nốt trận tức thì.

const ALLY_TEXTURE := preload("res://assets/placeholder/ally.png")
const ENEMY_TEXTURE := preload("res://assets/placeholder/enemy.png")
const SPRITE_HEIGHT := 1.28
const HEAD_HEIGHT := 2.9
const BAR_SIZE := Vector2(64, 8)

var flow: RoomFlow
var clock := BattleClock.new()
var on_over: Callable = Callable()
var camera: Camera3D
var _stage: Node3D
var _sprites: Dictionary = {}   # BattleUnit -> Sprite3D
var _overlay: Control
var _time_label: Label
var _over := false
var stage_number := 1   # ải hiện tại (1 đến 5) để chọn nền


var _last_alive := -1
var _last_hp := 0.0


func setup(p_flow: RoomFlow, p_on_over: Callable) -> void:
	flow = p_flow
	on_over = p_on_over
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_stage()
	_build_hud()
	sync_units()


func _build_stage() -> void:
	var bg := ArtLibrary.stage_background(stage_number)
	if bg != null:
		var tr := TextureRect.new()
		tr.texture = bg
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(1232, 560)
	vp.transparent_bg = bg != null
	container.add_child(vp)
	_stage = Node3D.new()
	vp.add_child(_stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR if bg != null else Environment.BG_COLOR
	env.background_color = Color(0.82, 0.82, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	_stage.add_child(sun)
	camera = Camera3D.new()
	camera.fov = 40.0
	_stage.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 2.2, 10.0), Vector3(0.0, 1.2, 0.0), Vector3.UP)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(22, 8)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.25, 0.25)
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.material_override = mat
	if bg == null:
		_stage.add_child(floor_node)
	else:
		floor_node.free()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_bars)
	add_child(_overlay)


func _build_hud() -> void:
	var top := UiKit.hbox(16)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 0)
	add_child(top)
	var left := UiKit.vbox(4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_label = UiKit.label("", 28, Color(0.95, 0.95, 0.9))
	left.add_child(_time_label)
	var spec := flow.spec
	if spec.type == RoomSpec.Type.BOSS:
		var rule := UiKit.label("Boss %s: %s" % [spec.boss_name, spec.boss_rule], 20, Color(0.6, 0.1, 0.1))
		rule.name = "BossRule"
		left.add_child(rule)
	var syn := _synergy_text()
	if syn != "":
		left.add_child(UiKit.label(syn, 18, Color(0.95, 0.95, 0.9)))
	top.add_child(left)
	var skip := UiKit.button("Bỏ qua", Vector2(160, 80))
	skip.name = "SkipBattle"
	skip.pressed.connect(skip_to_end)
	top.add_child(skip)
	var speed := SpeedButton.new()
	speed.name = "SpeedButton"
	top.add_child(speed)
	speed.bind(clock)


func _synergy_text() -> String:
	var parts: PackedStringArray = []
	for s: Dictionary in flow.active_synergies:
		parts.append("%s %d" % [s["department"], int(s["count"])])
	return "Hiệp lực: " + ", ".join(parts) if not parts.is_empty() else ""


func _process(delta: float) -> void:
	advance(delta)
	_overlay.queue_redraw()


## Tiến trận theo thời gian thật `real_dt` (tách khỏi _process để test gọi được).
func advance(real_dt: float) -> void:
	if _over:
		return
	for i in clock.advance(real_dt):
		if not flow.update():
			break
	sync_units()
	_battle_sounds()
	_check_over()


## Tiếng đánh trúng (khi tổng máu giảm) và tiếng chết (khi số quân sống giảm).
func _battle_sounds() -> void:
	if flow.runner == null:
		return
	var alive := 0
	var hp := 0.0
	for u: BattleUnit in flow.runner.ctx.units:
		if u.alive:
			alive += 1
			hp += u.hp
	if _last_alive >= 0:
		if alive < _last_alive:
			Sfx.play("death", 80)
		elif hp < _last_hp - 0.5:
			Sfx.play("hit", 90)
	_last_alive = alive
	_last_hp = hp


func skip_to_end() -> void:
	if _over:
		return
	flow.run_battle_to_end()
	sync_units()
	_check_over()


func _check_over() -> void:
	if _over or flow.state == RoomFlow.State.BATTLE:
		return
	_over = true
	if on_over.is_valid():
		on_over.call()


func is_over() -> bool:
	return _over


## Dựng sprite cho quân mới (kể cả quân triệu hồi giữa trận), cập nhật vị trí và ẩn quân đã chết.
func sync_units() -> void:
	if flow.runner == null:
		return
	for unit: BattleUnit in flow.runner.ctx.units:
		var sprite: Sprite3D = _sprites.get(unit)
		if sprite == null:
			sprite = Sprite3D.new()
			var art := ArtLibrary.unit_texture(unit.data.id)
			sprite.texture = art if art != null else (ALLY_TEXTURE if unit.side == BattleUnit.Side.PLAYER else ENEMY_TEXTURE)
			# Hình vẽ tay mọi cỡ đều quy về cao 2,56 đơn vị như hình tạm.
			sprite.pixel_size = 2.56 / float(sprite.texture.get_height())
			sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sprite.flip_h = art == null and unit.side == BattleUnit.Side.ENEMY
			_stage.add_child(sprite)
			_sprites[unit] = sprite
		sprite.visible = unit.alive
		sprite.position = Vector3(unit.position.x, SPRITE_HEIGHT, unit.position.y)
	var t := flow.runner.ctx.time
	var limit := flow.runner.ctx.config.match_time_limit_s
	var warn := "  (hết giờ sắp tới, sát thương tăng dần)" if t >= flow.runner.ctx.config.overtime_start_s else ""
	_time_label.text = "Thời gian %d/%d giây%s" % [int(t), int(limit), warn]


func sprite_count() -> int:
	return _sprites.size()


func _draw_bars() -> void:
	if flow.runner == null or camera == null:
		return
	var energy_max := flow.runner.ctx.config.energy_max
	for unit: BattleUnit in flow.runner.ctx.units:
		if not unit.alive:
			continue
		var world := Vector3(unit.position.x, HEAD_HEIGHT, unit.position.y)
		if camera.is_position_behind(world):
			continue
		var p := camera.unproject_position(world)
		var origin := p - Vector2(BAR_SIZE.x * 0.5, 0.0)
		var ratio := clampf(unit.hp / maxf(unit.max_hp, 1.0), 0.0, 1.0)
		var back := Rect2(origin, BAR_SIZE)
		_overlay.draw_rect(back, Color(0, 0, 0, 0.6))
		var fill_color := Color(0.25, 0.75, 0.3) if unit.side == BattleUnit.Side.PLAYER else Color(0.85, 0.25, 0.25)
		_overlay.draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * ratio, BAR_SIZE.y)), fill_color)
		var eratio := clampf(unit.energy / maxf(energy_max, 1.0), 0.0, 1.0)
		var eorigin := origin + Vector2(0, BAR_SIZE.y + 2)
		_overlay.draw_rect(Rect2(eorigin, Vector2(BAR_SIZE.x, 5)), Color(0, 0, 0, 0.6))
		_overlay.draw_rect(Rect2(eorigin, Vector2(BAR_SIZE.x * eratio, 5)), Color(0.3, 0.6, 1.0))
