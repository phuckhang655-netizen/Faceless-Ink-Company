class_name Difficulty
extends RefCounted
## Độ khó của ván (5 cấp). Dễ = số liệu gốc của game (hệ số 1.0); các cấp sau nhân thêm:
## power: sức mạnh quân địch (máu, sát thương), hp_loss: máu mất khi thua trận, ink_loss: khả năng và mức mất mực khi thua,
## recovery: tỉ lệ thu hồi vốn quân địch chết, start_ink: mực khởi đầu.

const EASY := 0
const COUNT := 5
const NAMES: PackedStringArray = ["Dễ", "Bình thường", "Khó", "Siêu khó", "Địa ngục"]
const DESCS: PackedStringArray = [
	"Số liệu gốc. Dành cho người mới làm quen.",
	"Địch mạnh hơn 8%, thua trận mất máu và mực nhiều hơn một chút.",
	"Địch mạnh hơn 17%, thu hồi vốn ít hơn, mực khởi đầu giảm.",
	"Địch mạnh hơn 28%, thua trận đau gấp đôi, tiền eo hẹp.",
	"Địch mạnh hơn 42%, thua một trận là tổn thất nặng. Chỉ dành cho người liều.",
]
const COLORS: Array[Color] = [Color(0.55, 0.80, 0.50), Color(0.93, 0.89, 0.78), Color(0.95, 0.72, 0.30), Color(0.95, 0.45, 0.30), Color(0.85, 0.15, 0.15)]
const TABLE: Array[Dictionary] = [
	{"power": 1.0, "hp_loss": 1.0, "ink_loss": 1.0, "recovery": 1.0, "start_ink": 1.0},
	{"power": 1.08, "hp_loss": 1.2, "ink_loss": 1.2, "recovery": 0.95, "start_ink": 1.0},
	{"power": 1.17, "hp_loss": 1.4, "ink_loss": 1.5, "recovery": 0.9, "start_ink": 0.95},
	{"power": 1.28, "hp_loss": 1.7, "ink_loss": 1.9, "recovery": 0.82, "start_ink": 0.9},
	{"power": 1.42, "hp_loss": 2.0, "ink_loss": 2.4, "recovery": 0.75, "start_ink": 0.8},
]


static func clamp_level(level: int) -> int:
	return clampi(level, 0, COUNT - 1)


static func factor(level: int, key: String) -> float:
	return float(TABLE[clamp_level(level)][key])


static func level_name(level: int) -> String:
	return NAMES[clamp_level(level)]
