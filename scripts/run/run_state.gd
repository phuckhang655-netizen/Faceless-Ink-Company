class_name RunState
extends RefCounted
## Trạng thái một ván: mực, máu, vị trí (ải/phòng), đội hình đang có và hạt giống để mọi phép ngẫu nhiên tái lập được.

var rules: RunRules
var run_seed: int = 0
var difficulty: int = 0   # Difficulty.*, lấy từ rules lúc tạo ván và được lưu cùng ván
var ink: int = 0
var hp: int = 0
var max_hp: int = 0
var stage: int = 1  # 1 đến 5
var room: int = 1   # 1 đến 5
## Toàn bộ quân người chơi đang sở hữu (BattleUnit, cả quân ra trận lẫn quân ghế dự bị).
var roster: Array = []
## Ô ra trận thêm từ hợp đồng quỷ (cộng vào số ô theo ải).
var extra_field_slots: int = 0
## Số ống tiêm đang giữ và số ống đã nhận trong ải hiện tại.
var syringes: int = 0
var syringes_gained_this_stage: int = 0
## Bản vẽ: id mặt nạ -> độ mòn (0 đến 99, phần trăm nguyên). Bản vẽ hỏng (100) bị xóa khỏi đây nhưng vẫn nằm trong blueprints_collected.
var blueprint_wear: Dictionary = {}
var blueprints_collected: Array = []  # id mọi bản vẽ đã từng nhặt (mỗi loại chỉ nhặt 1 lần mỗi ván)
var mask_inventory: Array = []         # Mask chưa đeo lên quân nào (tối đa inventory_max)
var masks_crafted: int = 0             # đếm số lần chế, làm hạt giống tung chất lượng
## Hợp đồng quỷ: chế mặt nạ tốn thêm mực / không làm mòn bản vẽ.
var craft_extra_cost: int = 0
var craft_no_wear: bool = false
## Hợp đồng quỷ đang hiệu lực ("" nếu chưa ký), danh sách đã ký trong ván, ô thêm giữ lại từ Mở rộng biên chế
## và ô thêm tạm của Điều khoản nhân sự. extra_field_slots = expansion_slots + temp_slots (ContractManager cập nhật).
## Sự kiện đã gặp trong ván và hệ số máu địch cộng thêm ở trận kế tiếp (Quỹ đen của sếp).
## Kết thúc đạt được (Endings.Ending), -1 nếu ván chưa kết thúc.
var ending: int = -1
var tier3_received: Array = []  # id quân cấp 3 đã nhận làm thưởng (mỗi quân 1 lần mỗi ván, dù đã chết)
var seen_events: Array = []
var next_battle_enemy_hp: float = 0.0
var contract_id: String = ""
var signed_contracts: Array = []
var expansion_slots: int = 0
var temp_slots: int = 0
## Hợp đồng quỷ khác dùng cờ này: Thỏa thuận bảo mật đặt true
## Hợp đồng Thỏa thuận bảo mật đặt true: không dùng được ống tiêm trong ải.
var syringe_banned: bool = false
## Xếp đội hình: 12 ô (4 hàng × 3 cột, ô = hàng * 3 + cột, hàng 0 là hàng trước), mỗi ô là BattleUnit thuộc roster hoặc null.
## Rỗng nghĩa là chưa xếp lần nào (Formation.sync tạo). Quân trong roster mà không nằm trong ô nào là quân ở hàng chờ.
var layout: Array = []
## Lớp hiện tại có nhiều lối rẽ và người chơi chưa chọn (choice mới là mặc định 0).
var choice_pending: bool = false
var choice: int = 0
## Thống kê cả ván cho màn tổng kết (xem RunStats). Không ảnh hưởng luật chơi.
var stats: Dictionary = {}
## Di vật đã nhặt (id, xem Relic).
var relics: Array = []
## Ngày (YYYYMMDD) nếu là ván "màn hằng ngày", 0 nếu là ván thường.
var daily: int = 0
## Lối rẽ đã đi ở từng lớp của ải hiện tại (chỉ số lớp-1), dùng để vẽ sơ đồ.
var picks: Array = []
## Ải cao nhất đã xem đoạn cốt truyện mở đầu (StoryText).
var story_stage: int = 0
## Số quân đã được gán bản tính (làm hạt giống cho quân kế tiếp).
var traits_assigned: int = 0
## Đặt true khi vượt qua phòng cuối của ải 5.
var completed: bool = false


func _init(p_rules: RunRules, p_seed: int = 0) -> void:
	rules = p_rules
	run_seed = p_seed
	difficulty = p_rules.difficulty
	ink = roundi(p_rules.start_ink * Difficulty.factor(difficulty, "start_ink"))
	max_hp = p_rules.max_hp
	hp = p_rules.max_hp


var alive: bool:
	get:
		return hp > 0


## Mã phòng duy nhất trong ván (dùng làm muối hạt giống và khóa lưu): theo ải, lớp và lựa chọn.
static func index_of(p_stage: int, p_layer: int, p_choice: int = 0) -> int:
	return ((p_stage - 1) * RunRules.MAX_LAYERS + (p_layer - 1)) * RunRules.MAX_NODES + p_choice


func room_index() -> int:
	return index_of(stage, room, choice)


## Số phòng đã đi qua tính cả phòng hiện tại (để ghi vào hồ sơ kết thúc).
func rooms_done() -> int:
	var n := room
	for st in range(1, stage):
		n += RunPlan.layer_count(rules, run_seed, st)
	return n


func field_slots() -> int:
	return rules.field_slots(stage, extra_field_slots)


## Hạt giống riêng của một phòng: chỉ phụ thuộc hạt giống ván và số thứ tự phòng, nên
## kết quả ở mỗi phòng không đổi dù người chơi đã làm gì ở các phòng trước.
func room_seed(index: int = -1, salt: int = 0) -> int:
	return mix_seed(run_seed, room_index() if index < 0 else index, salt)


## Trộn hạt giống ván với số thứ tự phòng và muối (chỉ dùng XOR và mặt nạ bit nên không tràn).
static func mix_seed(p_seed: int, index: int, salt: int = 0) -> int:
	return (p_seed ^ ((index + 1) * 0x9E3779B1) ^ (salt * 0x85EBCA6B)) & 0x7FFFFFFF


func room_rng(index: int = -1, salt: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = room_seed(index, salt)
	return rng


func add_ink(amount: int) -> void:
	ink += maxi(amount, 0)


## Trừ mực nếu đủ; không đủ thì không trừ và trả về false.
func spend_ink(amount: int) -> bool:
	if amount < 0 or amount > ink:
		return false
	ink -= amount
	return true


## Trừ máu (không xuống dưới 0). Trả về lượng máu thực sự mất.
func lose_hp(amount: int) -> int:
	var lost := clampi(amount, 0, hp)
	hp -= lost
	return lost


## Hồi máu (không vượt tối đa). Trả về lượng máu thực sự hồi.
func heal(amount: int) -> int:
	var gained := clampi(amount, 0, max_hp - hp)
	hp += gained
	return gained


## Nhận 1 ống tiêm. Vượt giới hạn mỗi ải hoặc giới hạn giữ thì đổi thành mực. Trả về true nếu nhận được ống.
func grant_syringe() -> bool:
	var cfg := rules.syringe
	if syringes_gained_this_stage >= int(cfg["per_stage_gain"]) or syringes >= int(cfg["hold_max"]):
		add_ink(int(cfg["excess_ink"]))
		return false
	syringes += 1
	syringes_gained_this_stage += 1
	return true


func add_unit(unit: BattleUnit) -> void:
	if not roster.has(unit):
		if unit.trait_id == "" and unit.side == BattleUnit.Side.PLAYER:
			unit.trait_id = UnitTrait.roll(run_seed, traits_assigned)
			traits_assigned += 1
		roster.append(unit)


func remove_unit(unit: BattleUnit) -> bool:
	var i := roster.find(unit)
	if i < 0:
		return false
	roster.remove_at(i)
	for c in layout.size():
		if layout[c] == unit:
			layout[c] = null
	return true


## Sang lớp kế tiếp (hết lớp cuối thì sang ải sau). Trả về false nếu đã hết ván.
func advance_room() -> bool:
	if completed:
		return false
	picks.append(choice)
	choice = 0
	if room < RunPlan.layer_count(rules, run_seed, stage):
		room += 1
		choice_pending = RunPlan.node_count(rules, run_seed, stage, room) > 1
		return true
	if stage < RunRules.STAGE_COUNT:
		stage += 1
		room = 1
		picks.clear()
		choice_pending = false
		syringes_gained_this_stage = 0
		return true
	completed = true
	return false


## Giải phóng tham chiếu của các quân (tránh rò rỉ khi quân từng nhắm lẫn nhau).
func release() -> void:
	for u: BattleUnit in roster:
		u.release_refs()
	roster.clear()
	layout.clear()
