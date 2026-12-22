extends SceneTree
## Kiểm tra hiệu ứng đánh và chiêu cuối trong trận.

var _f := 0
var _c := 0


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	var store := SaveManager.new("user://fx.json", "user://fx_r.json")
	store.clear_run()
	var f := GameFlow.new(rules, db, cat, store)
	var root := GameRoot.new()
	root.setup(f)
	get_root().add_child(root)
	f.new_game("3")
	f.sign_contract(f.contract_offers()[0])
	f.enter_room()
	f.run.ink = 500
	f.prep.buy(0)
	f.prep.auto_arrange()
	f.begin_battle()
	var v: BattleView = root.find_children("*", "BattleView", true, false)[0]
	var kinds := {}
	var max_fx := 0
	for i in 400:
		v.advance(0.05)
		for e: Dictionary in v._fx:
			kinds[e["type"]] = true
		max_fx = maxi(max_fx, v._fx.size())
		if i == 20:
			for u: BattleUnit in f.room_flow.runner.ctx.units:
				u.energy = f.room_flow.runner.ctx.config.energy_max
		if v.is_over():
			break
	_ex(kinds.has("spark") and kinds.has("num"), "đánh thường tạo tia lửa và số sát thương")
	_ex(kinds.has("ring") and kinds.has("banner") and kinds.has("flash"), "chiêu cuối tạo vòng sáng, biểu ngữ và chớp màn hình")
	_ex(max_fx < 200, "số hiệu ứng đồng thời được giới hạn")
	_ex(BattleFx.ability_title(f.run.roster[0]).ends_with("!"), "tên chiêu hiện đúng")
	# bỏ qua trận: không tích hiệu ứng
	root.queue_free()
	store.clear_run()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_c, _f])
	quit(1 if _f > 0 else 0)


func _ex(ok: bool, m: String) -> void:
	_c += 1
	if not ok:
		_f += 1
		print("LỖI: ", m)
