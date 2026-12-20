class_name BattleRunner
extends RefCounted
## Chạy một trận từ đầu đến cuối: di chuyển, đánh thường, chiêu cuối, luật quá giờ,
## giới hạn thời gian và xác định bên thắng.
##
## Cách dùng:
##   var ctx := BattleContext.new(config, seed)
##   var runner := BattleRunner.new(ctx, player_units, enemy_units)
##   var result := runner.run_to_end()
## Hoặc gọi runner.step(0.1) nhiều lần (giao diện dùng cách này, tăng tốc ×2 bằng cách gọi gấp đôi mỗi khung).
## Trước khi tạo runner, người gọi phải đặt vị trí xuất phát cho quân
## (FormationGrid.place_units_on_ground) và đăng ký chiêu (AbilityLibrary.register_all).
##
## Luật của trận:
## - Bên nào hết quân trước thì thua.
## - Từ giây overtime_start_s, sát thương cả hai bên tăng dần (BattleConfig.overtime_multiplier).
## - Hết match_time_limit_s mà chưa phân thắng bại: bên có tổng máu còn lại cao hơn thắng,
##   bằng nhau thì hòa (DRAW). Cách xử lý hòa do hệ thống phòng quyết định.
## - Quân được hồi đầy máu khi vào trận; quân chết trong trận thì ở lại trạng thái chết
##   để người gọi tính phần mất vốn và thu hồi mực.

const DRAW := -1
## Bước thời gian chuẩn của vòng lặp trận.
const DEFAULT_STEP := 0.1


## Kết quả cuối trận.
class BattleResult:
	extends RefCounted
	var winner: int = DRAW            # BattleUnit.Side.PLAYER, BattleUnit.Side.ENEMY hoặc DRAW
	var duration: float = 0.0
	var timed_out: bool = false       # true nếu phải xét theo tổng máu khi hết giờ
	var player_survivors: Array = []
	var player_dead: Array = []
	var enemy_survivors: Array = []
	var enemy_dead: Array = []
	var player_hp_left: float = 0.0
	var enemy_hp_left: float = 0.0
	var ability_casts: Dictionary = {}  # id quân -> số lần thi triển chiêu cuối
	var mask_recovery_bonus: float = 0.0  # điểm cộng vào tỉ lệ thu hồi từ mặt nạ Kẻ trộm (RoomFlow đặt)


var ctx: BattleContext
var finished: bool = false
var result: BattleResult = null
var _player_units: Array = []
var _enemy_units: Array = []
var _casts: Dictionary = {}
var _started: bool = false
## Các hook của luật boss (BattleHook): gọi on_start khi trận bắt đầu và on_step mỗi bước.
var hooks: Array = []


## Chỉ nhận quân còn sống và đúng phe. Runner quản lý danh sách quân của ctx nên cần một ctx mới.
## Quân hai phe được xếp xen kẽ để thứ tự hành động không nghiêng hẳn về phe nào.
func _init(p_ctx: BattleContext, player_units: Array, enemy_units: Array) -> void:
	ctx = p_ctx
	_player_units = _filter(player_units, BattleUnit.Side.PLAYER)
	_enemy_units = _filter(enemy_units, BattleUnit.Side.ENEMY)
	ctx.units.clear()
	for i in maxi(_player_units.size(), _enemy_units.size()):
		if i < _player_units.size():
			ctx.add_unit(_player_units[i])
		if i < _enemy_units.size():
			ctx.add_unit(_enemy_units[i])


## Thêm một quân vào trận đang chạy (quân triệu hồi). Quân vào đầy máu và bắt đầu đánh ngay.
func add_unit(unit: BattleUnit) -> void:
	if unit == null or ctx.units.has(unit):
		return
	if unit.side == BattleUnit.Side.PLAYER:
		_player_units.append(unit)
	else:
		_enemy_units.append(unit)
	ctx.add_unit(unit)
	if _started:
		unit.begin_battle()
		var speed := unit.current_attack_speed()
		unit.attack_cooldown = ctx.rng.randf() / speed if speed > 0.0 else 0.0


func _filter(units: Array, expected_side: int) -> Array:
	var out: Array = []
	for u: BattleUnit in units:
		if u == null or not u.alive:
			continue
		if u.side != expected_side:
			push_error("BattleRunner: quân %s sai phe" % u.data.id)
			continue
		out.append(u)
	return out


## Đưa mọi quân về trạng thái đầu trận và đặt hồi đánh ban đầu ngẫu nhiên (theo hạt giống của trận)
## trong khoảng một nhịp đánh, để các quân không đồng loạt ra đòn cùng lúc.
func start() -> void:
	if _started:
		return
	_started = true
	for u: BattleUnit in ctx.units:
		u.begin_battle()
		var speed := u.current_attack_speed()
		u.attack_cooldown = ctx.rng.randf() / speed if speed > 0.0 else 0.0
	for h: BattleHook in hooks:
		h.on_start(self)
	_check_end()


## Chạy một bước. Trả về true nếu trận còn tiếp tục, false nếu đã kết thúc.
func step(dt: float = DEFAULT_STEP) -> bool:
	if not _started:
		start()
	if finished:
		return false
	ctx.advance(dt)
	ctx.damage_multiplier = ctx.config.overtime_multiplier(ctx.time)
	for h: BattleHook in hooks:
		h.on_step(self, dt)
	for u: BattleUnit in ctx.units:
		if not u.alive or u.sleeping:
			continue
		BattleMovement.update_target(u, ctx.enemies_of(u))
		if BattleMovement.step(u, dt):
			var r := BattleCombat.tick_attack(u, dt, 1.0, ctx)
			if r != null and r.is_ability:
				_casts[u.data.id] = int(_casts.get(u.data.id, 0)) + 1
			if r != null:
				for h: BattleHook in hooks:
					h.on_attack(self, r)
	_check_end()
	return not finished


## Chạy tới khi trận kết thúc và trả về kết quả.
func run_to_end(dt: float = DEFAULT_STEP) -> BattleResult:
	start()
	while not finished:
		step(dt)
	return result


func _alive_count(units: Array) -> int:
	var n := 0
	for u: BattleUnit in units:
		if u.alive:
			n += 1
	return n


func _hp_total(units: Array) -> float:
	var total := 0.0
	for u: BattleUnit in units:
		if u.alive:
			total += u.hp
	return total


func _check_end() -> void:
	if finished:
		return
	if _alive_count(_player_units) == 0 or _alive_count(_enemy_units) == 0:
		_finish(false)
	elif ctx.time >= ctx.config.match_time_limit_s:
		_finish(true)


func _finish(timed_out: bool) -> void:
	finished = true
	var r := BattleResult.new()
	r.duration = ctx.time
	r.timed_out = timed_out
	r.player_hp_left = _hp_total(_player_units)
	r.enemy_hp_left = _hp_total(_enemy_units)
	for u: BattleUnit in _player_units:
		(r.player_survivors if u.alive else r.player_dead).append(u)
	for u: BattleUnit in _enemy_units:
		(r.enemy_survivors if u.alive else r.enemy_dead).append(u)
	var player_alive := r.player_survivors.size()
	var enemy_alive := r.enemy_survivors.size()
	if player_alive == 0 and enemy_alive == 0:
		r.winner = DRAW
	elif player_alive == 0:
		r.winner = BattleUnit.Side.ENEMY
	elif enemy_alive == 0:
		r.winner = BattleUnit.Side.PLAYER
	elif r.player_hp_left > r.enemy_hp_left:
		r.winner = BattleUnit.Side.PLAYER
	elif r.enemy_hp_left > r.player_hp_left:
		r.winner = BattleUnit.Side.ENEMY
	else:
		r.winner = DRAW
	r.ability_casts = _casts.duplicate()
	result = r
	# Dọn trạng thái tạm thời và vòng tham chiếu giữa các quân.
	for u: BattleUnit in ctx.units:
		u.end_battle()
	ctx.release()
