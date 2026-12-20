extends SceneTree
## Kiểm tra việc 3.7 (sự kiện), chạy:
##   godot --headless --script res://scripts/tests/test_events.gd

var _failures := 0
var _checks := 0
var _db: UnitDatabase
var _rules: RunRules
var _config: BattleConfig
var _cat: MaskCatalog


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	_db = UnitDatabase.load_from_file()
	_rules = RunRules.load_from_file()
	_config = BattleConfig.from_dict(_db.config)
	_cat = MaskCatalog.load_from_file()
	_test_draw()
	_test_common()
	_test_meeting()
	_test_photocopy()
	_test_envelope()
	_test_medicine()
	_test_betting()
	_test_storage()
	_test_audit()
	_test_leave()
	_test_exemplary()
	_test_slush()
	_test_deterministic()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("LỖI: " + message)


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func _unit(id: String) -> BattleUnit:
	return BattleUnit.new(_db.get_unit(id), BattleUnit.Side.PLAYER)


func _ev(run: RunState, id: String, room: int = 2) -> EventRoom:
	return EventRoom.new(run, _cat, room, id)


func _test_draw() -> void:
	var run := RunState.new(_rules, 1)
	var seen: Array = []
	for i in 10:
		var e := EventRoom.new(run, _cat, i)
		_check(not seen.has(e.event_id), "không lặp sự kiện trong ván")
		seen.append(e.event_id)
	_check(EventRoom.ids().size() == 10 and seen.size() == 10, "10 sự kiện, rút đủ 10 lần không trùng")
	var e11 := EventRoom.new(run, _cat, 11)
	_check(EventRoom.ids().has(e11.event_id), "hết kho thì cho phép lặp")
	var a := RunState.new(_rules, 5)
	var b := RunState.new(_rules, 5)
	_check(EventRoom.new(a, _cat, 7).event_id == EventRoom.new(b, _cat, 7).event_id, "cùng seed cùng sự kiện")
	_check(EventRoom.display_name("quy_den") == "Quỹ đen của sếp", "tên sự kiện")


func _test_common() -> void:
	var run := RunState.new(_rules, 2)
	var e := _ev(run, "phong_bi")
	var ch := e.choices()
	_check(ch.back()["id"] == "leave" and ch.size() == 2, "luôn có lựa chọn Bỏ đi ở cuối")
	_check(e.choose("khong_co") == EventRoom.Result.INVALID, "lựa chọn lạ bị từ chối")
	var ink := run.ink
	_check(e.choose("leave") == EventRoom.Result.OK and run.ink == ink and e.done, "Bỏ đi không đổi gì")
	_check(e.choose("open") == EventRoom.Result.ALREADY_DONE, "chỉ chọn một lần mỗi phòng")


func _test_meeting() -> void:
	var run := RunState.new(_rules, 3)
	var e := _ev(run, "hop_bat_tan")
	_check(e.choose("stay") == EventRoom.Result.OK and run.hp == 92 and run.blueprints_collected.size() == 1, "Cuộc họp: mất 8 máu, nhận 1 bản vẽ")
	var low := RunState.new(_rules, 3)
	low.hp = 8
	_check(_ev(low, "hop_bat_tan").choose("stay") == EventRoom.Result.UNAVAILABLE and low.hp == 8, "máu quá thấp thì không chọn ở lại họp")
	var all := RunState.new(_rules, 3)
	for id: String in _cat.ids():
		MaskWorkshop.take_blueprint(all, _cat, id)
	_check(_ev(all, "hop_bat_tan").choose("stay") == EventRoom.Result.UNAVAILABLE, "hết bản vẽ chưa nhặt thì không chọn")


func _test_photocopy() -> void:
	var wins := 0
	var jams := 0
	for i in 200:
		var run := RunState.new(_rules, 100 + i)
		var u := _unit("ke_toan_vien")
		run.add_unit(u)
		var e := _ev(run, "photocopy", 3)
		e.choose("copy", u)
		if run.roster.size() == 2:
			wins += 1
		elif run.ink == 90:
			jams += 1
		_check(run.ink == 90, "photocopy luôn tốn 60 mực")
	_check(wins + jams == 200 and absf(wins / 200.0 - 0.6) < 0.1, "photocopy ~60%% thành công (%d/200)" % wins)
	var run2 := RunState.new(_rules, 7)
	var star2 := _unit("ke_toan_vien")
	star2.star = 2
	run2.add_unit(star2)
	var e2 := _ev(run2, "photocopy", 3)
	_check(e2.choose("copy", star2) == EventRoom.Result.UNAVAILABLE, "chỉ photocopy quân ★1")
	var run3 := RunState.new(_rules, 7)
	run3.ink = 59
	var u3 := _unit("ke_toan_vien")
	run3.add_unit(u3)
	_check(_ev(run3, "photocopy", 3).choose("copy", u3) == EventRoom.Result.UNAVAILABLE and run3.ink == 59, "thiếu mực không photocopy")
	var run4 := RunState.new(_rules, 7)
	for i in 9:
		run4.add_unit(_unit("ke_toan_vien" if i % 2 == 0 else "luat_su"))
	_check(run4.roster.size() == 9, "thiết lập: đội đầy 9 (4 ô + 5 ghế)")
	_check(_ev(run4, "photocopy", 3).choose("copy", run4.roster[0]) == EventRoom.Result.UNAVAILABLE, "đội đầy thì không photocopy")
	_check(not _ev(run4, "photocopy", 3).is_available("copy"), "is_available báo đội đầy")


func _test_envelope() -> void:
	var fake := 0
	var lo := 9999
	var hi := 0
	for i in 400:
		var run := RunState.new(_rules, 1000 + i)
		var e := _ev(run, "phong_bi")
		e.choose("open")
		if run.hp == 92:
			fake += 1
			_check(run.ink == 150, "phong bì giả không có mực")
		else:
			lo = mini(lo, run.ink - 150)
			hi = maxi(hi, run.ink - 150)
	_check(absf(fake / 400.0 - 0.25) < 0.07, "phong bì giả ~25%% (%d/400)" % fake)
	_check(lo >= 40 and hi <= 120 and hi > 100 and lo < 60, "mực phong bì trong 40 đến 120 (%d..%d)" % [lo, hi])
	var low := RunState.new(_rules, 3)
	low.hp = 3
	var hurt := 0
	for i in 40:
		var r := RunState.new(_rules, 2000 + i)
		r.hp = 3
		_ev(r, "phong_bi").choose("open")
		_check(r.alive, "sự kiện không bao giờ làm chết")
		hurt += 1 if r.hp == 1 else 0
	_check(hurt > 0, "phong bì giả làm máu xuống còn 1")


func _test_medicine() -> void:
	var run := RunState.new(_rules, 4)
	run.hp = 50
	_check(_ev(run, "tu_thuoc").choose("drink") == EventRoom.Result.OK and run.hp == 62, "uống thuốc hồi 12 máu")
	var r2 := RunState.new(_rules, 4)
	_check(_ev(r2, "tu_thuoc").choose("drink") == EventRoom.Result.UNAVAILABLE, "đầy máu thì không uống")
	_check(_ev(r2, "tu_thuoc").choose("syringe") == EventRoom.Result.OK and r2.syringes == 1 and r2.syringes_gained_this_stage == 1, "lấy ống tiêm, tính vào giới hạn ải")
	_check(_ev(r2, "tu_thuoc").choose("syringe") == EventRoom.Result.UNAVAILABLE, "đã nhận 1 ống trong ải thì không lấy tiếp")
	var r3 := RunState.new(_rules, 4)
	r3.hp = 95
	_ev(r3, "tu_thuoc").choose("drink")
	_check(r3.hp == 100, "hồi không vượt máu tối đa")


func _test_betting() -> void:
	var wins := 0
	var n := 600
	for i in n:
		var run := RunState.new(_rules, 3000 + i)
		run.ink = 500
		_ev(run, "ca_cuoc").choose("bet_100")
		if run.ink == 600:
			wins += 1
		else:
			_check(run.ink == 400, "thua mất tiền cược")
	_check(absf(wins / float(n) - 0.45) < 0.06, "cược thắng ~45%% (%d/%d)" % [wins, n])
	var r2 := RunState.new(_rules, 5)
	r2.ink = 99
	_check(_ev(r2, "ca_cuoc").choose("bet_100") == EventRoom.Result.UNAVAILABLE and r2.ink == 99, "không đủ mực để cược")
	_check(_ev(r2, "ca_cuoc").is_available("bet_50"), "vẫn cược được mức thấp hơn")


func _test_storage() -> void:
	var got := 0
	var n := 300
	for i in n:
		var run := RunState.new(_rules, 4000 + i)
		_ev(run, "kho_do_cu").choose("search")
		if run.mask_inventory.size() == 1:
			got += 1
			_check(run.mask_inventory[0].quality == Mask.Quality.NORMAL and _cat.has(run.mask_inventory[0].id), "mặt nạ Thường, đúng loại")
		else:
			_check(run.hp == 94, "sập kệ mất 6 máu")
	_check(absf(got / float(n) - 0.75) < 0.07, "lục kho ~75%% có mặt nạ (%d/%d)" % [got, n])
	var full := RunState.new(_rules, 6)
	for i in 6:
		full.mask_inventory.append(Mask.new("trang"))
	_check(_ev(full, "kho_do_cu").choose("search") == EventRoom.Result.UNAVAILABLE, "kho mặt nạ đầy thì không lục")


func _test_audit() -> void:
	var run := RunState.new(_rules, 5)
	_check(_ev(run, "soat_so").choose("audit") == EventRoom.Result.UNAVAILABLE, "không có Kế toán thì không soát sổ")
	run.add_unit(_unit("ke_toan_vien"))
	run.add_unit(_unit("luat_su"))
	var e := _ev(run, "soat_so")
	_check(e.choose("audit") == EventRoom.Result.OK and run.ink == 150 + 80, "1 Kế toán thì 40 + 40 = 80")
	var r2 := RunState.new(_rules, 5)
	for i in 4:
		r2.add_unit(_unit("ke_toan_vien"))
	_ev(r2, "soat_so").choose("audit")
	_check(r2.ink == 150 + 160, "4 quân Kế toán: 40 + 160 bị chặn ở 160")
	var r3 := RunState.new(_rules, 5)
	var inj := _unit("ke_toan_vien")
	inj.injured = true
	r3.add_unit(inj)
	_check(_ev(r3, "soat_so").choose("audit") == EventRoom.Result.UNAVAILABLE, "quân bị thương không tính")


func _test_leave() -> void:
	var run := RunState.new(_rules, 6)
	var u := _unit("luat_su")
	u.ink_value = 100
	u.mask = Mask.new("guong")
	run.add_unit(u)
	var m := u.mask
	var e := _ev(run, "nghi_phep")
	_check(e.choose("release") == EventRoom.Result.INVALID, "thiếu quân thì sai tham số")
	_check(e.choose("release", u) == EventRoom.Result.OK and run.ink == 250 and run.roster.is_empty(), "nghỉ phép nhận 100%% vốn")
	_check(run.mask_inventory.has(m), "mặt nạ của quân nghỉ phép về kho")
	var r2 := RunState.new(_rules, 6)
	var t3 := _unit("ke_toan_truong")
	r2.add_unit(t3)
	var e2 := _ev(r2, "nghi_phep")
	_check(e2.choose("release", t3) == EventRoom.Result.UNAVAILABLE and r2.roster.has(t3), "quân cấp 3 không nghỉ phép được")
	_check(not e2.is_available("release"), "chỉ có quân cấp 3 thì lựa chọn không khả dụng")
	var stranger := _unit("luat_su")
	_check(_ev(r2, "nghi_phep").choose("release", stranger) == EventRoom.Result.UNAVAILABLE, "quân ngoài đội không nghỉ phép")


func _test_exemplary() -> void:
	var run := RunState.new(_rules, 7)
	var u := _unit("luat_su")
	var hp0 := u.max_hp
	var atk0 := u.attack
	run.add_unit(u)
	var e := _ev(run, "guong_mau")
	_check(e.choose("reward", u) == EventRoom.Result.OK and run.ink == 70, "thưởng tốn 80")
	_check(_near(u.max_hp, hp0 * 1.1) and _near(u.attack, atk0 * 1.1) and u.exemplary, "+10%% máu và sát thương")
	_check(not _ev(run, "guong_mau", 5).is_available("reward", u), "không cộng dồn")
	# gộp giữ thưởng
	var r2 := RunState.new(_rules, 7)
	var a := _unit("ke_toan_vien")
	var b := _unit("ke_toan_vien")
	var c := _unit("ke_toan_vien")
	EventRoom.apply_exemplary(b, _rules)
	for x in [a, b, c]:
		r2.add_unit(x)
	var merged := UnitMerge.merge(r2, "ke_toan_vien", 1)
	_check(merged.exemplary and _near(merged.max_hp, _db.get_unit("ke_toan_vien").mau * 1.8 * 1.1), "quân gộp giữ thưởng gương mẫu")
	# quân chết thì mất (bị xóa khỏi đội) và qua trận vẫn giữ chỉ số
	var r3 := RunState.new(_rules, 7)
	var v := _unit("truong_phong_phap_che")
	EventRoom.apply_exemplary(v, _rules)
	r3.add_unit(v)
	var plan := RunPlan.generate(_rules, 2024)
	var flow := RoomFlow.new(r3, plan.get_room(0), _config)
	flow.set_field([v])
	var atk := v.attack
	flow.start_battle([BattleUnit.new(_db.get_unit("thu_ky_phap_che"), BattleUnit.Side.ENEMY)])
	flow.run_battle_to_end()
	_check(_near(v.attack, atk) and v.exemplary, "sau trận quân gương mẫu giữ chỉ số")
	flow.release()
	r3.release()


func _test_slush() -> void:
	var run := RunState.new(_rules, 8)
	_ev(run, "quy_den").choose("take")
	_check(run.ink == 300 and _near(run.next_battle_enemy_hp, 0.15), "Quỹ đen: +150 mực, địch trận sau +15%% máu")
	var plan := RunPlan.generate(_rules, 2024)
	var strong := BattleUnit.new(_db.get_unit("truong_phong_phap_che"), BattleUnit.Side.PLAYER, 5.0)
	run.add_unit(strong)
	var foe := BattleUnit.new(_db.get_unit("bao_ve_ca_dem"), BattleUnit.Side.ENEMY)
	var base := foe.max_hp
	var flow := RoomFlow.new(run, plan.get_room(0), _config)
	flow.set_field([strong])
	flow.start_battle([foe])
	_check(_near(foe.max_hp, base * 1.15) and _near(foe.hp, foe.max_hp), "trận kế tiếp địch +15%% máu")
	_check(run.next_battle_enemy_hp == 0.0, "chỉ áp một trận")
	flow.run_battle_to_end()
	flow.release()
	var foe2 := BattleUnit.new(_db.get_unit("bao_ve_ca_dem"), BattleUnit.Side.ENEMY)
	var flow2 := RoomFlow.new(run, plan.get_room(0), _config)
	flow2.set_field([strong])
	flow2.start_battle([foe2])
	_check(_near(foe2.max_hp, base), "trận sau nữa không còn bị tăng")
	flow2.run_battle_to_end()
	flow2.release()
	run.release()


func _test_deterministic() -> void:
	var a := RunState.new(_rules, 9)
	var b := RunState.new(_rules, 9)
	a.ink = 500
	b.ink = 500
	_ev(a, "ca_cuoc", 6).choose("bet_100")
	_ev(b, "ca_cuoc", 6).choose("bet_100")
	_check(a.ink == b.ink, "cùng seed, cùng phòng, cùng lựa chọn cho cùng kết quả")
	# vào lại phòng không reroll được
	var results: Array = []
	for i in 3:
		var r := RunState.new(_rules, 9)
		r.ink = 500
		_ev(r, "phong_bi", 6).choose("open")
		results.append([r.ink, r.hp])
	_check(results[0] == results[1] and results[1] == results[2], "thoát vào lại không đổi kết quả")
