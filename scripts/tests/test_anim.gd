extends SceneTree
## Kiểm tra hoạt ảnh sprite sheet: tự nhận số khung theo kích thước ảnh, chọn đúng hoạt ảnh theo trạng thái.

var _f := 0
var _c := 0


func _sheet(frames: int) -> Texture2D:
	var img := Image.create(100 * frames, 200, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0, 0, 1))
	return ImageTexture.create_from_image(img)


func _init() -> void:
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var cat := MaskCatalog.load_from_file()
	_ex(ArtLibrary.anim("khong_co", "walk").is_empty(), "chưa có file thì rỗng")
	var store := SaveManager.new("user://an.json", "user://an_r.json")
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
	var id: String = f.run.roster[0].data.id
	for n in ["idle", "walk", "attack", "ultimate", "hit", "death"]:
		var frames: int = {"idle": 4, "walk": 6, "attack": 5, "ultimate": 8, "hit": 2, "death": 6}[n]
		ArtLibrary._cache["anim:%s:%s" % [id, n]] = {"tex": _sheet(frames), "frames": frames, "fps": ArtLibrary.ANIMS[n]["fps"], "loop": ArtLibrary.ANIMS[n]["loop"]}
	f.begin_battle()
	var v: BattleView = root.find_children("*", "BattleView", true, false)[0]
	var seen := {}
	for i in 500:
		v.advance(0.05)
		for u: BattleUnit in v._sprites.keys():
			if u.data.id == id and u.side == BattleUnit.Side.PLAYER:
				var sp: Sprite3D = v._sprites[u]
				if v._uses_sheet.get(u, false):
					seen[sp.hframes] = true
					_ex(sp.frame >= 0 and sp.frame < sp.hframes, "khung hình nằm trong số khung")
		if i == 10:
			for u: BattleUnit in f.room_flow.runner.ctx.units:
				u.energy = f.room_flow.runner.ctx.config.energy_max
		if v.is_over():
			break
	_ex(seen.has(6) or seen.has(4), "dùng hoạt ảnh đi hoặc đứng")
	_ex(seen.has(5) or seen.has(8), "dùng hoạt ảnh đánh hoặc chiêu cuối")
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
