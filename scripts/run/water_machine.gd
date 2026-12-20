class_name WaterMachine
extends RefCounted
## Máy nước (phòng 3): đổi mực lấy máu. Giá 8-10 mực mỗi 1 máu, cố định theo hạt giống phòng;
## tối đa 25 máu mỗi lần ghé.

const PRICE_SALT := 9

enum Result { OK, FULL_HP, NOT_ENOUGH_INK, LIMIT_REACHED, INVALID }

var run: RunState
var price: int = 0
var bought: int = 0


func _init(p_run: RunState, room_index: int = -1) -> void:
	run = p_run
	var cfg := run.rules.water_machine
	price = run.room_rng(room_index, PRICE_SALT).randi_range(int(cfg["price_min"]), int(cfg["price_max"]))


## Còn mua được tối đa bao nhiêu máu ở lần ghé này (tính cả máu thiếu và mực hiện có).
func max_purchasable() -> int:
	var cap := int(run.rules.water_machine["max_hp_per_visit"]) - bought
	return maxi(0, mini(mini(cap, run.max_hp - run.hp), run.ink / price))


## Mua `amount` máu. Từ chối cả lần mua nếu vượt giới hạn.
func buy(amount: int) -> int:
	if amount <= 0:
		return Result.INVALID
	if run.hp >= run.max_hp:
		return Result.FULL_HP
	if bought + amount > int(run.rules.water_machine["max_hp_per_visit"]):
		return Result.LIMIT_REACHED
	if run.hp + amount > run.max_hp:
		return Result.INVALID
	if not run.spend_ink(amount * price):
		return Result.NOT_ENOUGH_INK
	run.heal(amount)
	bought += amount
	return Result.OK
