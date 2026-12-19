extends Node3D
## Cảnh thử nghiệm: chạy liên tiếp các trận 4v4 ngẫu nhiên giữa hai đội để xem quân di chuyển,
## đánh nhau trên nền 3D, và thử nút tăng tốc x1/x2. Đây chưa phải màn chơi thật.

const ALLY_TEXTURE := preload("res://assets/placeholder/ally.png")
const ENEMY_TEXTURE := preload("res://assets/placeholder/enemy.png")
const SPRITE_HEIGHT := 1.28   # nửa chiều cao sprite, để chân đứng trên sàn
const RESTART_DELAY := 2.5    # giây chờ giữa hai trận
const TEAM_SIZE := 4

var _db: UnitDatabase
var _driver: BattleDriver
var _units: Array = []        # mọi quân của trận hiện tại
var _sprites: Dictionary = {} # BattleUnit -> Sprite3D
var _result_label: Label
var _battle_index := 0


func _ready() -> void:
	# Ánh sáng chiếu chéo từ trên xuống, camera cố định nhìn ngang vào sân đấu.
	$Sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	$Camera3D.look_at(Vector3(0.0, 1.2, 0.0), Vector3.UP)
	_db = UnitDatabase.load_from_file()
	AbilityLibrary.register_all()
	_driver = BattleDriver.new()
	add_child(_driver)
	_driver.battle_finished.connect(_on_battle_finished)
	_build_ui()
	_start_battle()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var button := SpeedButton.new()
	layer.add_child(button)
	button.bind(_driver.clock)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_result_label = Label.new()
	_result_label.add_theme_font_size_override("font_size", 48)
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_result_label)
	_result_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 24)


func _start_battle() -> void:
	_battle_index += 1
	_result_label.text = ""
	for sprite: Sprite3D in _sprites.values():
		sprite.queue_free()
	_sprites.clear()
	_units.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = _battle_index
	var ids: Array = _db.ids()
	var player_units := _make_team(ids, rng, BattleUnit.Side.PLAYER)
	var enemy_units := _make_team(ids, rng, BattleUnit.Side.ENEMY)
	var ctx := BattleContext.new(BattleConfig.from_dict(_db.config), _battle_index)
	_driver.start(BattleRunner.new(ctx, player_units, enemy_units))


func _make_team(ids: Array, rng: RandomNumberGenerator, side: int) -> Array:
	var grid := FormationGrid.new(side)
	var team: Array = []
	for i in TEAM_SIZE:
		var unit := BattleUnit.new(_db.get_unit(ids[rng.randi_range(0, ids.size() - 1)]), side)
		grid.place(unit, floori(float(i) / 3.0), i % 3)
		team.append(unit)
		_units.append(unit)
		var sprite := Sprite3D.new()
		sprite.texture = ALLY_TEXTURE if side == BattleUnit.Side.PLAYER else ENEMY_TEXTURE
		sprite.pixel_size = 0.01
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.flip_h = side == BattleUnit.Side.ENEMY
		add_child(sprite)
		_sprites[unit] = sprite
	grid.place_units_on_ground()
	return team


func _process(_delta: float) -> void:
	# Đồng bộ sprite với vị trí và trạng thái quân trong trận.
	for unit: BattleUnit in _units:
		var sprite: Sprite3D = _sprites[unit]
		sprite.visible = unit.alive
		sprite.position = Vector3(unit.position.x, SPRITE_HEIGHT, unit.position.y)


func _on_battle_finished(result: BattleRunner.BattleResult) -> void:
	match result.winner:
		BattleUnit.Side.PLAYER:
			_result_label.text = "WIN"
		BattleUnit.Side.ENEMY:
			_result_label.text = "LOSE"
		_:
			_result_label.text = "DRAW"
	print("Tran %d: %s sau %.1f giay (x%d)" % [_battle_index, _result_label.text, result.duration, int(_driver.clock.speed)])
	await get_tree().create_timer(RESTART_DELAY).timeout
	_start_battle()
