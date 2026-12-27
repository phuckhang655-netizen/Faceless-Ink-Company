class_name EliteAffix
extends RefCounted
## Tiền tố của địch tinh nhuệ: một vài quân trong phòng tinh nhuệ mang tiền tố làm chúng mạnh theo một hướng riêng.
## Ải 1-2: 1 quân; ải 3-5: 2 quân. Dùng luồng số ngẫu nhiên riêng nên không làm đổi đội hình địch.
## Mỗi quân một tiền tố, các quân trong cùng trận khác tiền tố nhau.

const AFFIX_SALT := 9
## id -> [tên, mô tả]
const NAMES := {
	"hung_han": ["Hung hãn", "Sát thương +30%"],
	"thep": ["Thép", "Giáp +15 điểm %, máu +10%"],
	"nhanh_nhen": ["Nhanh nhẹn", "Tốc đánh +30%"],
	"gai_goc": ["Gai góc", "Phản 20% sát thương nhận"],
	"lanh_le": ["Lanh lẹ", "Né 15% đòn đánh"],
}
const IDS: Array = ["hung_han", "thep", "nhanh_nhen", "gai_goc", "lanh_le"]


static func count_for(stage: int) -> int:
	return 1 if stage <= 2 else 2


## Gán tiền tố cho đội địch của phòng tinh nhuệ.
static func apply(spec: RoomSpec, enemies: Array) -> void:
	if spec.type != RoomSpec.Type.ELITE or enemies.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.mix_seed(spec.seed, 0, AFFIX_SALT)
	var ids := IDS.duplicate()
	var picks: Array = []
	for i in mini(count_for(spec.stage), enemies.size()):
		var k := rng.randi_range(0, enemies.size() - 1)
		while picks.has(k):
			k = (k + 1) % enemies.size()
		picks.append(k)
		var a := rng.randi_range(0, ids.size() - 1)
		apply_to(enemies[k], String(ids[a]))
		ids.remove_at(a)


static func apply_to(u: BattleUnit, id: String) -> void:
	match id:
		"hung_han":
			u.attack *= 1.3
		"thep":
			u.armor = minf(u.armor + 0.15, 0.8)
			u.max_hp *= 1.1
			u.hp = u.max_hp
		"nhanh_nhen":
			u.attack_speed *= 1.3
		"gai_goc":
			u.reflect_ratio = 0.2
		"lanh_le":
			u.dodge_chance = 0.15
		_:
			return
	u.prefix = id


static func prefix_name(id: String) -> String:
	return String(NAMES[id][0]) if NAMES.has(id) else ""
