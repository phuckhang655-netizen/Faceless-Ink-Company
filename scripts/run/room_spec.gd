class_name RoomSpec
extends RefCounted
## Mô tả một phòng trong ván: loại phòng, vị trí và hệ số lương.

enum Type { BATTLE, ELITE, BOSS, WATER_MACHINE, EVENT, SPECIAL_SHOP, REST }

## Tên loại phòng trong file JSON -> giá trị enum.
const TYPE_BY_NAME := {
	"battle": Type.BATTLE,
	"elite": Type.ELITE,
	"boss": Type.BOSS,
	"water_machine": Type.WATER_MACHINE,
	"event": Type.EVENT,
	"special_shop": Type.SPECIAL_SHOP,
	"rest": Type.REST,
}

const TYPE_LABEL := {
	Type.BATTLE: "Trận thường",
	Type.ELITE: "Trận tinh nhuệ",
	Type.BOSS: "Boss",
	Type.WATER_MACHINE: "Máy nước",
	Type.EVENT: "Sự kiện",
	Type.SPECIAL_SHOP: "Cửa hàng đặc biệt",
	Type.REST: "Phòng nghỉ",
}

var index: int = 0       # duy nhất trong ván, theo RunState.index_of(ải, lớp, lựa chọn)
var stage: int = 1       # 1 đến 5
var room: int = 1        # lớp trong ải (1 đến số lớp của ải)
var choice: int = 0      # vị trí lựa chọn trong lớp (0 đến 2)
var layers: int = 5      # tổng số lớp của ải này
var type: int = Type.BATTLE  # giá trị của enum Type
var seed: int = 0        # hạt giống riêng của phòng (dùng làm hạt giống trận)
var wage_mult: float = 1.0
var stage_name: String = ""
var boss_name: String = ""   # chỉ có ở phòng boss
var boss_rule: String = ""   # chỉ có ở phòng boss


## Phòng có trận đánh hay không.
func has_battle() -> bool:
	return type == Type.BATTLE or type == Type.ELITE or type == Type.BOSS


func label() -> String:
	return TYPE_LABEL[type]
