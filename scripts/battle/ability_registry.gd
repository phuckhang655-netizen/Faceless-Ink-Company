class_name AbilityRegistry
extends RefCounted
## Sổ đăng ký chiêu cuối theo id quân. Mỗi chiêu là một Callable nhận (caster: BattleUnit, ctx: BattleContext).
## Dữ liệu tĩnh dùng chung cho cả tiến trình, nên các test phải gọi clear() khi xong.

static var _abilities: Dictionary = {}  # id quân (String) -> Callable


static func register(unit_id: String, ability: Callable) -> void:
	_abilities[unit_id] = ability


static func unregister(unit_id: String) -> void:
	_abilities.erase(unit_id)


static func clear() -> void:
	_abilities.clear()


static func has_ability(unit_id: String) -> bool:
	return _abilities.has(unit_id)


## Thi triển chiêu của quân. Trả về false nếu quân chưa có chiêu đăng ký.
static func cast(caster: BattleUnit, ctx: BattleContext) -> bool:
	var ability: Callable = _abilities.get(caster.data.id, Callable())
	if not ability.is_valid():
		return false
	ability.call(caster, ctx)
	return true
