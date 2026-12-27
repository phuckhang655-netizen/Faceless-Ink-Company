extends SceneTree
## Kiểm tra âm thanh (mục 22), chạy: godot --headless --script res://scripts/tests/test_audio.gd

var _failures := 0
var _checks := 0


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	for n in Sfx.EFFECTS + Sfx.MUSIC:
		_expect(ResourceLoader.exists(Sfx.DIR + n + ".ogg"), "có file âm thanh " + n)
	Sfx.play("click")   # chưa có nút: không lỗi
	var store := SaveManager.new("user://au.json", "user://au_r.json")
	store.clear_run()
	var f := GameFlow.new(rules, db, cat, store)
	var root := GameRoot.new()
	root.setup(f)
	get_root().add_child(root)
	_expect(Sfx.instance != null and Sfx.instance.current_music == "music_menu", "menu phát nhạc menu")
	f.new_game("3")
	f.sign_contract(f.contract_offers()[0])
	f.enter_room()
	_expect(Sfx.instance.current_music == "music_stage1", "chuẩn bị phát nhạc của ải 1")
	f.run.ink = 500
	f.prep.buy(0)
	_expect(Sfx.instance.played.has("buy"), "mua quân có tiếng")
	root.find_child("AutoArrange", true, false).pressed.emit()
	_expect(Sfx.instance.played.has("click"), "bấm nút có tiếng click")
	f.begin_battle()
	_expect(Sfx.instance.current_music == "music_battle1", "vào trận phát nhạc trận của ải 1")
	var v: BattleView = root.find_children("*", "BattleView", true, false)[0]
	for i in 600:
		v.advance(0.05)
		if v.is_over():
			break
	_expect(Sfx.instance.played.has("hit") or Sfx.instance.played.has("death"), "đánh nhau có tiếng")
	_expect(Sfx.instance.played.has("win") or Sfx.instance.played.has("lose"), "hết trận có tiếng thắng hoặc thua")
	f.to_menu()
	_expect(Sfx.instance.current_music == "music_menu", "về menu phát nhạc menu")
	root.queue_free()
	store.clear_run()
	AbilityRegistry.clear()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)
