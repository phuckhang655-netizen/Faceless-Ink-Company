class_name RestRoom
extends RefCounted
## Phòng nghỉ (phòng 4): bán máu lấy mực, tỉ giá 1 máu = 1 đến 5 mực cố định theo hạt giống phòng.
## Tối đa 20 máu mỗi lần ghé, không bán khi máu còn từ 10 trở xuống và không bán để máu xuống dưới 10.

const RATE_SALT := 10

enum Result { OK, TOO_LOW, LIMIT_REACHED, INVALID }

var run: RunState
var rate: int = 1
var sold: int = 0


func _init(p_run: RunState, room_index: int = -1) -> void:
	run = p_run
	var cfg := run.rules.rest_room
	rate = run.room_rng(room_index, RATE_SALT).randi_range(int(cfg["rate_min"]), int(cfg["rate_max"]))


## Còn bán được tối đa bao nhiêu máu.
func max_sellable() -> int:
	var cfg := run.rules.rest_room
	var floor_hp := int(cfg["hp_floor"])
	return maxi(0, mini(int(cfg["max_hp_per_visit"]) - sold, run.hp - floor_hp))


func sell(amount: int) -> int:
	if amount <= 0:
		return Result.INVALID
	if run.hp <= int(run.rules.rest_room["hp_floor"]):
		return Result.TOO_LOW
	if sold + amount > int(run.rules.rest_room["max_hp_per_visit"]):
		return Result.LIMIT_REACHED
	if amount > max_sellable():
		return Result.TOO_LOW
	run.lose_hp(amount)
	run.add_ink(amount * rate)
	sold += amount
	return Result.OK
