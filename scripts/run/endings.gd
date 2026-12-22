class_name Endings
extends RefCounted
## 5 kết thúc của ván (mục 10 GDD).
##   Hết máu trước trận boss cuối (kể cả do ống tiêm, sự kiện, vay nóng) -> Cướp ngân hàng.
##   Trận boss cuối xong là ván kết thúc: đủ mực (ví >= nợ lương, xét sau ống tiêm và kết toán mực mất do thua)
##   và thắng -> Good; đủ mực thua -> Ăn xin; thiếu mực thắng -> Chết đói; thiếu mực thua -> Viện tâm thần.
##   Máu về 0 ngay trong trận boss cuối vẫn xét theo mực và kết quả trận, không rơi vào Cướp ngân hàng.

enum Ending { GOOD, BEGGAR, STARVED, ASYLUM, ROBBERY }

const IDS: PackedStringArray = ["good", "beggar", "starved", "asylum", "robbery"]

static var _info: Dictionary = {}


class Outcome:
	extends RefCounted
	var ending: int = -1
	var ink: int = 0
	var needed: int = 0
	var won_final: bool = false
	var reason: String = ""   # lý do bằng tiếng Việt, hiện ở màn kết thúc


static func _load() -> Dictionary:
	if _info.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/endings.json"))
		if typeof(parsed) == TYPE_DICTIONARY:
			for e in parsed.get("endings", []):
				_info[e["id"]] = e
	return _info


static func title(ending: int) -> String:
	return str(_load().get(IDS[ending], {}).get("ten", IDS[ending]))


static func summary(ending: int) -> String:
	return str(_load().get(IDS[ending], {}).get("tom_tat", ""))


static func is_final_boss(spec: RoomSpec) -> bool:
	return spec.type == RoomSpec.Type.BOSS and spec.stage == RunRules.STAGE_COUNT


## Gọi sau khi phòng `spec` đã tổng kết xong (kể cả ống tiêm, hợp đồng hết hạn). `won_room`: người chơi thắng trận phòng đó.
## Trả về Outcome nếu ván kết thúc ở đây, ngược lại null (ván còn tiếp).
static func check(run: RunState, spec: RoomSpec, won_room: bool, min_price: int = -1) -> Outcome:
	var o := Outcome.new()
	o.ink = run.ink
	o.needed = run.rules.wage_debt
	if is_final_boss(spec):
		o.won_final = won_room
		var enough := run.ink >= run.rules.wage_debt
		if won_room:
			o.ending = Ending.GOOD if enough else Ending.STARVED
		else:
			o.ending = Ending.BEGGAR if enough else Ending.ASYLUM
		o.reason = _reason_final(o, enough)
		run.ending = o.ending
		return o
	if not run.alive:
		o.ending = Ending.ROBBERY
		o.reason = "Bạn hết máu trước khi gặp được Chủ tịch."
		run.ending = o.ending
		return o
	# Hết quân mà không đủ mực mua quân rẻ nhất thì không thể đánh tiếp: kết thúc ván thay vì kẹt.
	if min_price >= 0 and run.ink < min_price and run.roster.all(func(u: BattleUnit): return u.injured):
		o.ending = Ending.ROBBERY
		o.reason = "Bạn không còn quân nào ra trận được và chỉ có %d mực, không đủ mua quân rẻ nhất (%d mực)." % [run.ink, min_price]
		run.ending = o.ending
		return o
	return null


## Giá quân rẻ nhất đang bán (tính cả phụ phí hợp đồng).
static func cheapest_unit_price(run: RunState, db: UnitDatabase) -> int:
	var best := -1
	for u: UnitData in db.purchasable():
		var price := u.gia
		if ContractManager.active(run, "bao_hiem"):
			price = ceili(price * (1.0 + float(ContractManager.cfg(run, "bao_hiem")["price_up"])) - 0.000001)
		if best < 0 or price < best:
			best = price
	return best


static func _reason_final(o: Outcome, enough: bool) -> String:
	var parts: Array = []
	parts.append("Bạn đã hạ Chủ tịch." if o.won_final else "Bạn thua Chủ tịch.")
	if enough:
		parts.append("Ví có %d mực, đủ khoản nợ lương %d mực." % [o.ink, o.needed])
	else:
		parts.append("Ví chỉ có %d mực, thiếu %d mực so với khoản nợ lương %d." % [o.ink, o.needed - o.ink, o.needed])
	return " ".join(parts)
