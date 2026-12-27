class_name UnitMerge
extends RefCounted
## Gộp quân: 3 quân cùng loại và cùng số sao gộp thành 1 quân sao kế tiếp (tối đa ★3).
## Chỉ số của quân mới = chỉ số gốc × hệ số sao (★2 ×1.8, ★3 ×3.24). Vốn mực = tổng vốn ba quân thành phần.
## Quân thành phần là 3 quân đầu tiên theo thứ tự trong đội hình. Gộp được nối tiếp (3 quân ★2 mới sinh ra gộp tiếp).

const GROUP_SIZE := 3


## Các quân của đội hình khớp loại và sao, theo thứ tự đội hình.
static func matching(run: RunState, id: String, star: int) -> Array:
	var out: Array = []
	for u: BattleUnit in run.roster:
		if u.data.id == id and u.star == star and not u.injured and u.data.cap < 3:
			out.append(u)
	return out


## Có nhóm nào gộp được không: trả về [id, sao] của nhóm đầu tiên, hoặc mảng rỗng.
static func find_group(run: RunState) -> Array:
	var counts: Dictionary = {}
	for u: BattleUnit in run.roster:
		if u.star >= run.rules.max_star() or u.injured or u.data.cap >= 3:  # quân cấp 3 không hợp nhất
			continue
		var key := "%s|%d" % [u.data.id, u.star]
		counts[key] = int(counts.get(key, 0)) + 1
		if counts[key] >= GROUP_SIZE:
			return [u.data.id, u.star]
	return []


## Gộp 3 quân đầu tiên của nhóm. Trả về quân mới, hoặc null nếu không gộp được.
static func merge(run: RunState, id: String, star: int) -> BattleUnit:
	if star < 1 or star >= run.rules.max_star():
		return null
	var group := matching(run, id, star)
	if group.size() < GROUP_SIZE:
		return null
	group = group.slice(0, GROUP_SIZE)
	var total := 0
	var side: int = group[0].side
	var data: UnitData = group[0].data
	var first_index := run.roster.find(group[0])
	var cell := -1  # quân mới đứng ở ô của quân đầu tiên trong nhóm đang đứng trên lưới
	for u: BattleUnit in group:
		if run.layout.has(u):
			cell = run.layout.find(u)
			break
	# Quân mới giữ mặt nạ tốt nhất (chất lượng cao hơn thắng, bằng nhau lấy quân đứng trước); mặt nạ khác về kho.
	var any_exemplary := false
	var best_mask: Mask = null
	for u: BattleUnit in group:
		any_exemplary = any_exemplary or u.exemplary
		if u.mask != null and (best_mask == null or u.mask.quality > best_mask.quality):
			best_mask = u.mask
	for u: BattleUnit in group:
		if u.mask != null and u.mask != best_mask:
			MaskWorkshop.stash_from_unit(run, u)
		total += u.ink_value
		run.remove_unit(u)
		u.release_refs()
	var merged := BattleUnit.new(data, side, run.rules.star_multiplier(star + 1))
	merged.star = star + 1
	merged.ink_value = total
	merged.mask = best_mask
	merged.trait_id = UnitTrait.roll(run.run_seed, run.traits_assigned)   # gộp sao thì quay lại bản tính ngẫu nhiên
	run.traits_assigned += 1
	if any_exemplary:  # quân gộp giữ thưởng Nhân viên gương mẫu
		EventRoom.apply_exemplary(merged, run.rules)
	run.roster.insert(mini(first_index, run.roster.size()), merged)
	if cell >= 0:
		run.layout[cell] = merged
	return merged


## Gộp liên tục tới khi không còn nhóm nào. Trả về danh sách các lần gộp {"id", "star"} (sao của quân mới).
static func auto_merge(run: RunState) -> Array:
	var done: Array = []
	var group := find_group(run)
	while not group.is_empty():
		var merged := merge(run, group[0], group[1])
		if merged == null:
			break
		done.append({"id": group[0], "star": merged.star})
		group = find_group(run)
	return done
