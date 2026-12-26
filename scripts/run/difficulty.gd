class_name Difficulty
extends RefCounted
## Độ khó của ván (5 cấp). Dễ = số liệu gốc của game (hệ số 1.0); các cấp sau nhân thêm:
## power: sức mạnh quân địch (máu, sát thương), hp_loss: máu mất khi thua trận, ink_loss: khả năng và mức mất mực khi thua,
## recovery: tỉ lệ thu hồi vốn quân địch chết, start_ink: mực khởi đầu, extra_enemies: quân địch thêm mỗi trận (trừ boss).

const EASY := 0
const COUNT := 5
const NAMES: PackedStringArray = ["Dễ", "Bình thường", "Khó", "Siêu khó", "Địa ngục"]
const DESCS: PackedStringArray = [
	"Số liệu gốc. Dành cho người mới làm quen.",
	"Địch mạnh hơn 10%, thua trận mất máu và mực nhiều hơn một chút.",
	"Địch mạnh hơn 22%, thu hồi vốn ít hơn, mực khởi đầu giảm.",
	"Địch mạnh hơn 35%, thua trận đau gấp đôi, tiền eo hẹp.",
	"Địch mạnh hơn 70% và thêm 1 quân mỗi trận. Thua một trận là tổn thất nặng. Chỉ dành cho người liều.",
]
const COLORS: Array[Color] = [Color(0.55, 0.80, 0.50), Color(0.93, 0.89, 0.78), Color(0.95, 0.72, 0.30), Color(0.95, 0.45, 0.30), Color(0.85, 0.15, 0.15)]
const TABLE: Array[Dictionary] = [
	{"power": 1.0, "hp_loss": 1.0, "ink_loss": 1.0, "recovery": 1.0, "start_ink": 1.0, "extra_enemies": 0},
	{"power": 1.1, "hp_loss": 1.25, "ink_loss": 1.25, "recovery": 0.95, "start_ink": 1.0, "extra_enemies": 0},
	{"power": 1.22, "hp_loss": 1.55, "ink_loss": 1.7, "recovery": 0.88, "start_ink": 0.95, "extra_enemies": 0},
	{"power": 1.35, "hp_loss": 1.9, "ink_loss": 2.2, "recovery": 0.8, "start_ink": 0.85, "extra_enemies": 0},
	{"power": 1.7, "hp_loss": 2.6, "ink_loss": 3.2, "recovery": 0.65, "start_ink": 0.75, "extra_enemies": 1},
]


static func clamp_level(level: int) -> int:
	return clampi(level, 0, COUNT - 1)


static func factor(level: int, key: String) -> float:
	return float(TABLE[clamp_level(level)][key])


static func level_name(level: int) -> String:
	return NAMES[clamp_level(level)]
