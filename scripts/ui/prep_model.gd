class_name PrepModel
extends RefCounted
## Logic màn chuẩn bị (cửa hàng + xếp đội hình), không chứa giao diện để test được.
## Chọn quân: chạm quân để chọn; chạm ô trống để dời quân đang chọn tới đó; kéo thả để đổi chỗ.

var run: RunState
var db: UnitDatabase
var shop: Shop
var table: SynergyTable
var selected: BattleUnit = null
var message: String = ""


func _init(p_run: RunState, p_db: UnitDatabase, p_shop: Shop, p_table: SynergyTable) -> void:
	run = p_run
	db = p_db
	shop = p_shop
	table = p_table
	Formation.sync(run)


func field_units() -> Array:
	return Formation.field_units(run)


func bench_units() -> Array:
	return Formation.bench_units(run)


func can_start() -> bool:
	return not field_units().is_empty()


# ---------- Cửa hàng ----------

func reroll() -> void:
	if shop.reroll() == Shop.Result.OK:
		Sfx.play("buy")
		message = "Đã làm mới cửa hàng."
	else:
		message = "Không đủ mực để làm mới."


func buy(slot: int) -> bool:
	var bought_id: String = str(shop.offers[slot]) if slot >= 0 and slot < shop.offers.size() else ""
	var r := shop.buy(slot)
	var ok := r == Shop.Result.OK
	match r:
		Shop.Result.OK:
			Sfx.play("buy")
			message = "Đã mua %s." % db.get_unit(bought_id).ten
			if not shop.last_merges.is_empty():
				var m: Dictionary = shop.last_merges[0]
				message += " Gộp thành %s ★%d." % [db.get_unit(str(m["id"])).ten, int(m["star"])]
		Shop.Result.NOT_ENOUGH_INK:
			message = "Không đủ mực."
		Shop.Result.ROSTER_FULL:
			message = "Đội hình đã đầy (lưới và hàng chờ)."
		Shop.Result.SOLD_OUT:
			message = "Ô này đã bán hết."
		_:
			message = "Không mua được."
	if ok:
		Formation.sync(run)
		if selected != null and not run.roster.has(selected):
			selected = null
	return ok


func sell_selected() -> bool:
	if selected == null:
		message = "Chưa chọn quân."
		return false
	var name := selected.data.ten
	var value := shop.sell_value(selected)
	var r := shop.sell(selected)
	if r == Shop.Result.OK:
		message = "Đã bán %s, nhận %d mực." % [name, value]
		selected = null
		Formation.sync(run)
		return true
	message = "Quân cấp 3 không bán lại được." if r == Shop.Result.NOT_SELLABLE else "Không bán được."
	return false


# ---------- Xếp đội hình ----------

func select(unit: BattleUnit) -> void:
	selected = unit if selected != unit else null


## Chạm một ô trên lưới (0 đến 11).
func tap_cell(cell: int) -> void:
	var u: BattleUnit = run.layout[cell]
	if u != null:
		select(u)
		return
	if selected != null:
		_report(Formation.move_to_cell(run, selected, cell))


## Chạm vùng hàng chờ (ô trống): đưa quân đang chọn xuống hàng chờ.
func tap_bench(unit: BattleUnit = null) -> void:
	if unit != null:
		select(unit)
		return
	if selected != null:
		Formation.to_bench(run, selected)
		message = ""


func drop_on_cell(unit: BattleUnit, cell: int) -> void:
	_report(Formation.move_to_cell(run, unit, cell))


func drop_on_bench(unit: BattleUnit) -> void:
	Formation.to_bench(run, unit)
	message = ""


## Đưa quân đang chọn lên ô trống đầu tiên (thứ tự tự động) hoặc xuống hàng chờ nếu đang ở trên lưới.
func toggle_selected() -> void:
	if selected == null:
		return
	if run.layout.has(selected):
		Formation.to_bench(run, selected)
		return
	for v in FormationGrid.AUTO_ORDER:
		var c := Formation.cell_index(v.x, v.y)
		if run.layout[c] == null:
			_report(Formation.move_to_cell(run, selected, c))
			return
	_report(Formation.Result.FIELD_FULL)


func auto_arrange() -> void:
	Formation.auto_arrange(run)
	message = "Đã xếp tự động."


func _report(r: int) -> void:
	match r:
		Formation.Result.FIELD_FULL:
			message = "Đã đủ %d quân ra trận. Hãy đổi chỗ với một quân trên lưới." % run.field_slots()
		Formation.Result.CANNOT_FIELD:
			message = "Quân bị thương chỉ ở hàng chờ."
		Formation.Result.INVALID:
			message = "Không dời được."
		_:
			message = ""


# ---------- Hiển thị ----------

## Dòng mô tả hiệp lực: kích hoạt hay chưa và còn thiếu bao nhiêu quân.
func synergy_lines() -> Array:
	var out: Array = []
	var counts := Synergy.count_by_department(field_units())
	for dep: String in table.by_department:
		var tiers: Array = table.by_department[dep]
		var have := int(counts.get(dep, 0))
		var best: Dictionary = table.tier_for(dep, have)
		if not best.is_empty():
			out.append({"text": "%s %d: %s" % [dep, have, tier_text(best)], "active": true})
		elif have > 0:
			out.append({"text": "%s %d/%d: %s" % [dep, have, int(tiers[0]["count"]), tier_text(tiers[0])], "active": false})
	return out


static func tier_text(tier: Dictionary) -> String:
	var parts: PackedStringArray = []
	if tier.has("max_hp_mult"):
		parts.append("+%d%% máu" % roundi((float(tier["max_hp_mult"]) - 1.0) * 100.0))
	if tier.has("attack_speed_mult"):
		parts.append("+%d%% tốc đánh" % roundi((float(tier["attack_speed_mult"]) - 1.0) * 100.0))
	if tier.has("armor_mult"):
		parts.append("+%d%% giáp" % roundi((float(tier["armor_mult"]) - 1.0) * 100.0))
	if tier.has("shield_charges"):
		parts.append("khiên chặn %d đòn" % int(tier["shield_charges"]))
	if tier.has("ultimate_slow_bonus"):
		parts.append("+%d%% làm chậm của chiêu cuối" % roundi(float(tier["ultimate_slow_bonus"]) * 100.0))
	return ", ".join(parts)


func unit_text(u: BattleUnit) -> String:
	var lines: PackedStringArray = []
	lines.append("%s ★%d (%s, %s)" % [u.data.ten, u.star, u.data.phong_ban, u.data.vai_tro])
	lines.append("Máu %d, sát thương %d, tốc đánh %.2f, tầm %d, giáp %d%%" % [roundi(u.max_hp), roundi(u.attack), u.attack_speed, u.attack_range, roundi(u.armor * 100.0)])
	if u.data.chieu_cuoi != "":
		lines.append("Chiêu cuối: " + u.data.chieu_cuoi)
	lines.append("Vốn mực %d. Bán được %d mực." % [u.ink_value, shop.sell_value(u)] if u.data.cap < 3 or u.injured else "Vốn mực %d. Không bán lại được." % u.ink_value)
	if UnitTrait.DATA.has(u.trait_id):
		lines.append("Bản tính — " + UnitTrait.describe(u.trait_id))
	if u.mask != null:
		lines.append("Mặt nạ: %s (%s)" % [u.mask.id, u.mask.quality_name()])
	if u.injured:
		lines.append("Đang bị thương: chỉ ở hàng chờ.")
	if u.exemplary:
		lines.append("Nhân viên gương mẫu.")
	return "\n".join(lines)
