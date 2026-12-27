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


var fx_hook := BattleFx.new()
var _fx: Array = []                 # hiệu ứng đang chạy (vẽ trên _overlay)
var _lunge: Dictionary = {}         # BattleUnit -> {t0, dir}
var _hit: Dictionary = {}           # BattleUnit -> thời điểm bị trúng
var _pulse: Dictionary = {}         # BattleUnit -> thời điểm tung chiêu
var _shake_until := 0.0
var _anim_override: Dictionary = {}   # BattleUnit -> {name, t0}: hoạt ảnh một lần đang chạy
var _last_pos: Dictionary = {}        # BattleUnit -> vị trí lần trước (để biết đang di chuyển)
var _static_tex: Dictionary = {}      # BattleUnit -> hình tĩnh gốc
var _dying: Dictionary = {}           # BattleUnit -> thời điểm bắt đầu chết
var _uses_sheet: Dictionary = {}      # BattleUnit -> đang dùng sprite sheet
var _cam_home := Vector3.ZERO
var _last_alive := -1
var _last_hp := 0.0


func setup(p_flow: RoomFlow, p_on_over: Callable) -> void:
	flow = p_flow
	on_over = p_on_over
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_stage()
	_build_hud()
	if flow.runner != null:
		flow.runner.hooks.append(fx_hook)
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
	_cam_home = camera.position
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
	var pause := UiKit.button("Dừng", Vector2(140, 80))
	pause.name = "PauseButton"
	pause.pressed.connect(func():
		pause.text = "Tiếp" if clock.toggle_pause() else "Dừng"
	)
	top.add_child(pause)
	var order := UiKit.button("Lệnh sếp", Vector2(170, 80))
	order.name = "OrderButton"
	top.add_child(order)
	var menu := UiKit.vbox(8)
	menu.name = "OrderMenu"
	menu.visible = false
	menu.anchor_left = 1.0
	menu.anchor_right = 1.0
	menu.offset_left = -760
	menu.offset_right = -20
	menu.offset_top = 104
	add_child(menu)
	for o: Dictionary in BossOrder.ORDERS:
		var price := BossOrder.cost(String(o["id"]), flow.run.stage)
		var b := UiKit.button("%s (%d mực): %s" % [o["ten"], price, o["mo_ta"]], Vector2(0, 64))
		b.name = "Order_%s" % o["id"]
		b.add_theme_font_size_override("font_size", 22)
		b.disabled = flow.run.ink < price
		b.pressed.connect(func():
			if BossOrder.issue(String(o["id"]), flow.runner, flow.run):
				flow.ink_changed.emit()
				order.disabled = true
				order.text = "Đã ra lệnh"
			menu.visible = false
		)
		menu.add_child(b)
	order.pressed.connect(func(): menu.visible = not menu.visible)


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
	_consume_fx()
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
	fx_hook.enabled = false
	fx_hook.events.clear()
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
			_static_tex[unit] = sprite.texture
		if not unit.alive and not _dying.has(unit):
			_dying[unit] = _now()
		sprite.visible = unit.alive or _death_visible(unit)
		sprite.position = Vector3(unit.position.x, SPRITE_HEIGHT, unit.position.y) + _sprite_offset(unit)
		_apply_anim(unit, sprite)
		_style_sprite(unit, sprite)
	var t := flow.runner.ctx.time
	var limit := flow.runner.ctx.config.match_time_limit_s
	var warn := "  (hết giờ sắp tới, sát thương tăng dần)" if t >= flow.runner.ctx.config.overtime_start_s else ""
	_time_label.text = "Thời gian %d/%d giây%s" % [int(t), int(limit), warn]


func sprite_count() -> int:
	return _sprites.size()


# ---------- Hiệu ứng đánh và chiêu cuối ----------
func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _world_to_screen(u: BattleUnit, height: float = SPRITE_HEIGHT) -> Vector2:
	return camera.unproject_position(Vector3(u.position.x, height, u.position.y))


## Đọc các lượt đánh mới và dựng hiệu ứng tương ứng.
func _consume_fx() -> void:
	var now := _now()
	for e: Dictionary in fx_hook.take():
		var a: BattleUnit = e["attacker"]
		var t: BattleUnit = e["target"]
		if bool(e["ability"]):
			_ultimate_fx(a, now)
			_set_anim(a, "ultimate", now)
			continue
		if t == null:
			continue
		var dir := Vector3(t.position.x - a.position.x, 0.0, t.position.y - a.position.y).normalized()
		_lunge[a] = {"t0": now, "dir": dir}
		_set_anim(a, "attack", now)
		var ranged := a.attack_range > 1
		if ranged:
			_fx.append({"type": "proj", "from": a, "to": t, "t0": now, "dur": 0.16})
		if bool(e["dodged"]):
			_fx.append({"type": "num", "unit": t, "text": "Né", "t0": now, "dur": 0.7, "color": Color(0.7, 0.9, 1.0)})
		elif bool(e["blocked"]):
			_fx.append({"type": "num", "unit": t, "text": "Chặn", "t0": now, "dur": 0.7, "color": Color(0.6, 0.8, 1.0)})
		else:
			_hit[t] = now
			if not _anim_override.has(t):
				_set_anim(t, "hit", now)
			_fx.append({"type": "spark", "unit": t, "t0": now + (0.12 if ranged else 0.0), "dur": 0.28, "enemy": t.side == BattleUnit.Side.ENEMY})
			_fx.append({"type": "num", "unit": t, "text": str(roundi(float(e["damage"]))), "t0": now + (0.12 if ranged else 0.0), "dur": 0.75,
				"color": Color(1.0, 0.85, 0.3) if t.side == BattleUnit.Side.ENEMY else Color(1.0, 0.45, 0.4)})
		if bool(e["killed"]):
			_fx.append({"type": "splat", "unit": t, "pos": Vector2(t.position.x, t.position.y), "t0": now, "dur": 0.7, "seed": randi()})
	if _fx.size() > 150:
		_fx = _fx.slice(_fx.size() - 150)


func _ultimate_fx(a: BattleUnit, now: float) -> void:
	Sfx.play("ultimate", 150)
	_pulse[a] = now
	_shake_until = now + 0.3
	var kind: String = BattleFx.KIND.get(a.data.id, "self")
	var col := Color(1.0, 0.85, 0.3)
	match kind:
		"allies": col = Color(0.4, 1.0, 0.6)
		"enemies": col = Color(0.8, 0.4, 1.0)
		"dash", "snipe": col = Color(1.0, 0.45, 0.35)
	_fx.append({"type": "flash", "t0": now, "dur": 0.25, "color": col})
	_fx.append({"type": "ring", "unit": a, "t0": now, "dur": 0.6, "color": col, "size": 150.0})
	_fx.append({"type": "banner", "text": BattleFx.ability_title(a), "t0": now, "dur": 1.2, "color": col, "enemy": a.side == BattleUnit.Side.ENEMY})
	for u: BattleUnit in flow.runner.ctx.units:
		if not u.alive or u == a:
			continue
		var same := u.side == a.side
		if (kind == "allies" and same) or (kind == "enemies" and not same):
			_fx.append({"type": "ring", "unit": u, "t0": now + 0.15, "dur": 0.55, "color": col, "size": 90.0})
		elif (kind == "snipe" or kind == "dash") and u == a.target:
			_fx.append({"type": "proj", "from": a, "to": u, "t0": now, "dur": 0.2})
			_fx.append({"type": "spark", "unit": u, "t0": now + 0.15, "dur": 0.4, "enemy": not same})
	if kind == "snipe":
		for u: BattleUnit in flow.runner.ctx.units:
			if u.alive and u.side != a.side and u != a.target and a.position.distance_to(u.position) < 6.0:
				_fx.append({"type": "proj", "from": a, "to": u, "t0": now + 0.05, "dur": 0.2})
				_fx.append({"type": "spark", "unit": u, "t0": now + 0.2, "dur": 0.3, "enemy": true})


func _set_anim(unit: BattleUnit, anim_name: String, now: float) -> void:
	if not ArtLibrary.anim(unit.data.id, anim_name).is_empty():
		_anim_override[unit] = {"name": anim_name, "t0": now}


func _death_visible(unit: BattleUnit) -> bool:
	var a := ArtLibrary.anim(unit.data.id, "death")
	return not a.is_empty() and _now() - float(_dying.get(unit, 0.0)) < ArtLibrary.anim_duration(a)


## Chọn hoạt ảnh cho quân: chết, rồi hoạt ảnh một lần đang chạy (đánh, chiêu cuối, trúng đòn), rồi đi, rồi đứng.
## Thiếu file nào thì rơi về hình tĩnh (kèm hiệu ứng lao tới và nháy đỏ ở dưới).
func _apply_anim(unit: BattleUnit, sprite: Sprite3D) -> void:
	var now := _now()
	var want := "idle"
	var t0 := 0.0
	if not unit.alive:
		want = "death"
		t0 = float(_dying.get(unit, now))
	else:
		var moved := unit.position.distance_to(_last_pos.get(unit, unit.position)) > 0.002
		_last_pos[unit] = unit.position
		var ov: Dictionary = _anim_override.get(unit, {})
		if not ov.is_empty():
			var a0 := ArtLibrary.anim(unit.data.id, str(ov["name"]))
			if not a0.is_empty() and now - float(ov["t0"]) < ArtLibrary.anim_duration(a0):
				want = str(ov["name"])
				t0 = float(ov["t0"])
			else:
				_anim_override.erase(unit)
		if want == "idle":
			want = "walk" if moved else "idle"
			if ArtLibrary.anim(unit.data.id, want).is_empty():
				want = "idle"
	var a := ArtLibrary.anim(unit.data.id, want)
	if a.is_empty():
		if _uses_sheet.get(unit, false):
			sprite.texture = _static_tex[unit]
			sprite.hframes = 1
			sprite.frame = 0
			sprite.flip_h = false
			sprite.pixel_size = 2.56 / float(sprite.texture.get_height())
			_uses_sheet[unit] = false
		return
	var tex: Texture2D = a["tex"]
	if sprite.texture != tex:
		sprite.texture = tex
		sprite.hframes = int(a["frames"])
		sprite.pixel_size = 2.56 / float(tex.get_height())
	var n := int(a["frames"])
	var f := int((now - t0) * float(a["fps"]))
	sprite.frame = f % n if bool(a["loop"]) else mini(f, n - 1)
	sprite.flip_h = unit.side == BattleUnit.Side.ENEMY   # hình vẽ nhìn sang phải, địch nhìn sang trái
	_uses_sheet[unit] = true


func _sprite_offset(unit: BattleUnit) -> Vector3:
	if _uses_sheet.get(unit, false) and not ArtLibrary.anim(unit.data.id, "attack").is_empty():
		return Vector3.ZERO   # đã có hoạt ảnh đánh thật, không cần lao tới giả
	var l: Dictionary = _lunge.get(unit, {})
	if l.is_empty():
		return Vector3.ZERO
	var p := (_now() - float(l["t0"])) / 0.18
	if p >= 1.0:
		_lunge.erase(unit)
		return Vector3.ZERO
	return (l["dir"] as Vector3) * 0.45 * sin(p * PI)


## Nháy đỏ khi trúng đòn, phồng lên và ánh vàng khi tung chiêu.
func _style_sprite(unit: BattleUnit, sprite: Sprite3D) -> void:
	var now := _now()
	var tint := Color.WHITE
	var h: float = float(_hit.get(unit, -10.0))
	if now - h < 0.2:
		tint = Color.WHITE.lerp(Color(1.0, 0.35, 0.3), 1.0 - (now - h) / 0.2)
	var scale_k := 1.0
	var pu: float = float(_pulse.get(unit, -10.0))
	if now - pu < 0.45:
		var q := (now - pu) / 0.45
		scale_k = 1.0 + 0.22 * sin(q * PI)
		tint = tint.lerp(Color(1.6, 1.4, 0.8), sin(q * PI) * 0.7)
	sprite.modulate = tint
	sprite.scale = Vector3.ONE * scale_k


func _update_shake() -> void:
	if camera == null:
		return
	var now := _now()
	if now < _shake_until:
		var k := (_shake_until - now) / 0.3
		camera.position = _cam_home + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.12 * k
	elif camera.position != _cam_home:
		camera.position = _cam_home


func _draw_fx() -> void:
	if camera == null:
		return
	_update_shake()
	var now := _now()
	var keep: Array = []
	var size := _overlay.size
	var font := ThemeDB.fallback_font
	var banner_slot := 0
	for e: Dictionary in _fx:
		var age := now - float(e["t0"])
		var dur := float(e["dur"])
		if age >= dur:
			continue
		keep.append(e)
		if age < 0.0:
			continue
		var q := age / dur
		match str(e["type"]):
			"spark":
				var u: BattleUnit = e["unit"]
				var c := _world_to_screen(u)
				var col := Color(1.0, 0.95, 0.7, 1.0 - q) if bool(e["enemy"]) else Color(1.0, 0.6, 0.55, 1.0 - q)
				for i in 8:
					var ang := i * TAU / 8.0 + 0.3
					var d := Vector2(cos(ang), sin(ang))
					_overlay.draw_line(c + d * (10.0 + 30.0 * q), c + d * (22.0 + 44.0 * q), col, 4.0 * (1.0 - q) + 1.0)
				_overlay.draw_circle(c, 18.0 * (1.0 - q), Color(1, 1, 1, 0.8 * (1.0 - q)))
			"num":
				var u: BattleUnit = e["unit"]
				var c := _world_to_screen(u, HEAD_HEIGHT - 0.3) + Vector2(0, -50.0 * q)
				var col: Color = e["color"]
				col.a = 1.0 - maxf(0.0, (q - 0.6) / 0.4)
				var txt := str(e["text"])
				_overlay.draw_string_outline(font, c - Vector2(14, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, col.a))
				_overlay.draw_string(font, c - Vector2(14, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, col)
			"proj":
				var a: BattleUnit = e["from"]
				var b: BattleUnit = e["to"]
				var pa := _world_to_screen(a)
				var pb := _world_to_screen(b)
				var head := pa.lerp(pb, q)
				var tail := pa.lerp(pb, maxf(0.0, q - 0.35))
				_overlay.draw_line(tail, head, Color(1.0, 0.95, 0.6, 0.9), 5.0)
				_overlay.draw_circle(head, 6.0, Color.WHITE)
			"ring":
				var u: BattleUnit = e["unit"]
				var c := _world_to_screen(u)
				var col: Color = e["color"]
				col.a = 0.9 * (1.0 - q)
				var r := lerpf(20.0, float(e["size"]), 1.0 - pow(1.0 - q, 3.0))
				_overlay.draw_arc(c, r, 0.0, TAU, 40, col, 6.0 * (1.0 - q) + 2.0)
				_overlay.draw_circle(c, r * 0.6, Color(col.r, col.g, col.b, 0.18 * (1.0 - q)))
			"flash":
				var col: Color = e["color"]
				_overlay.draw_rect(Rect2(Vector2.ZERO, size), Color(col.r, col.g, col.b, 0.28 * (1.0 - q)))
			"banner":
				var col: Color = e["color"]
				var a := minf(1.0, q * 6.0) * (1.0 - maxf(0.0, (q - 0.7) / 0.3))
				var fs := int(lerpf(56.0, 42.0, minf(1.0, q * 5.0)))
				var txt := str(e["text"])
				var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				var y := size.y * 0.2 + banner_slot * 58.0
				banner_slot += 1
				_overlay.draw_rect(Rect2(0, y - ts.y * 0.8, size.x, ts.y * 1.1), Color(0, 0, 0, 0.55 * a))
				var pos := Vector2((size.x - ts.x) * 0.5, y)
				_overlay.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0, 0, 0, a))
				_overlay.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.r, col.g, col.b, a))
			"splat":
				var u: BattleUnit = e["unit"]
				var c := _world_to_screen(u, SPRITE_HEIGHT * 0.8)
				var rng := RandomNumberGenerator.new()
				rng.seed = int(e["seed"])
				for i in 9:
					var ang := rng.randf() * TAU
					var dist := (20.0 + rng.randf() * 60.0) * (1.0 - pow(1.0 - minf(q * 2.0, 1.0), 2.0))
					var rad := (4.0 + rng.randf() * 9.0) * (1.0 - q * 0.6)
					_overlay.draw_circle(c + Vector2(cos(ang), sin(ang) * 0.7) * dist + Vector2(0, 14.0 * q), rad, Color(0.05, 0.05, 0.07, 0.9 * (1.0 - q * q)))
	_fx = keep


func _draw_bars() -> void:
	_draw_fx()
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
