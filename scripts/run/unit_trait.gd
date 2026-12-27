class_name UnitTrait
extends RefCounted
## Bản tính theo thất đại tội. Mỗi quân của người chơi có đúng một bản tính, gán ngẫu nhiên (theo hạt giống ván) khi vào đội.
## Mỗi tính vừa có lợi vừa có hại. Quân gộp giữ bản tính của quân đứng trước. Địch không có bản tính.

const NONE := "-"   # quân từ ván lưu cũ chưa có bản tính

const DATA := {
	"kieu_ngao": {"ten": "Kiêu ngạo", "mo_ta": "Sát thương +20%, máu tối đa -15%"},
	"tham_lam": {"ten": "Tham lam", "mo_ta": "Mỗi trận thắng còn sống: +12 mực lương. Sát thương -10%"},
	"dam_duc": {"ten": "Dục vọng", "mo_ta": "Né 12% đòn đánh, giáp -8 điểm %"},
	"do_ky": {"ten": "Đố kỵ", "mo_ta": "Nạp chiêu cuối nhanh +30%, máu tối đa -10%"},
	"pham_an": {"ten": "Phàm ăn", "mo_ta": "Máu tối đa +25%, tốc đánh -10%"},
	"thinh_no": {"ten": "Thịnh nộ", "mo_ta": "Tốc đánh +20%, giáp -10 điểm %"},
	"luoi_bieng": {"ten": "Lười biếng", "mo_ta": "Giáp +12 điểm %, nạp chiêu cuối chậm -30%"},
}
const SALT := 23
const GREED_INK := 12


static func ids() -> Array:
	var a: Array = DATA.keys()
	a.sort()
	return a


static func name_of(id: String) -> String:
	return String(DATA[id]["ten"]) if DATA.has(id) else ""


static func describe(id: String) -> String:
	return "%s: %s" % [DATA[id]["ten"], DATA[id]["mo_ta"]] if DATA.has(id) else ""


## Chọn bản tính cho quân thứ `counter` của ván.
static func roll(run_seed: int, counter: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(run_seed, counter, SALT)
	var all := ids()
	return String(all[rng.randi_range(0, all.size() - 1)])


## Số quân tham lam còn sống (kết toán lương).
static func greedy_alive(units: Array) -> int:
	var n := 0
	for u: BattleUnit in units:
		if u.trait_id == "tham_lam" and u.alive:
			n += 1
	return n
