class_name Relic
extends RefCounted
## Di vật: vật phẩm nhặt được trong ván (thưởng sau tinh nhuệ hoặc boss ải 2, 4), có tác dụng cố định đến hết ván.
## Chia hai loại: kinh tế (lương, thu hồi mực, đọc trực tiếp ở RoomEconomy) và chiến đấu (RelicEffects đổi chỉ số quân ta đầu trận).

const DATA := {
	"but_may_vang": {"ten": "Bút máy mạ vàng", "mo_ta": "Lương phòng +15%"},
	"may_tinh_tien": {"ten": "Máy tính tiền cũ", "mo_ta": "Thu hồi mực từ quân địch +5 điểm %"},
	"ao_giap_van_phong": {"ten": "Áo giáp văn phòng", "mo_ta": "Quân ta +5 điểm % giáp"},
	"ly_ca_phe": {"ten": "Ly cà phê đậm", "mo_ta": "Quân ta +10% tốc đánh"},
	"con_dau_do": {"ten": "Con dấu đỏ", "mo_ta": "Quân ta +10% sát thương"},
	"the_ra_vao": {"ten": "Thẻ ra vào VIP", "mo_ta": "Quân ta +10% máu tối đa"},
}
const WAGE_BONUS := 0.15
const RECOVERY_BONUS := 0.05
const ARMOR_BONUS := 0.05
const SPEED_FACTOR := 1.1
const DAMAGE_FACTOR := 1.1
const HP_FACTOR := 1.1


static func ids() -> Array:
	var a: Array = DATA.keys()
	a.sort()
	return a


static func has(run: RunState, id: String) -> bool:
	return run.relics.has(id)


static func name_of(id: String) -> String:
	return String(DATA[id]["ten"]) if DATA.has(id) else id


static func describe(id: String) -> String:
	return "%s\n%s" % [name_of(id), String(DATA[id]["mo_ta"])] if DATA.has(id) else id


static func unowned(run: RunState) -> Array:
	var out: Array = []
	for id in ids():
		if not run.relics.has(id):
			out.append(id)
	return out


static func wage_factor(run: RunState) -> float:
	return 1.0 + (WAGE_BONUS if has(run, "but_may_vang") else 0.0)


static func recovery_bonus(run: RunState) -> float:
	return RECOVERY_BONUS if has(run, "may_tinh_tien") else 0.0
