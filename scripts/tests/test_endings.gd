extends SceneTree
## Kiểm tra việc 3.11 (5 kết thúc), chạy: godot --headless --script res://scripts/tests/test_endings.gd

var _failures := 0
var _checks := 0


func _init() -> void:
	var rules := RunRules.load_from_file()
	var boss := RoomSpec.new()
	boss.type = RoomSpec.Type.BOSS
	boss.stage = 5
	var mid := RoomSpec.new()
	mid.type = RoomSpec.Type.BATTLE
	mid.stage = 3
	var boss3 := RoomSpec.new()
	boss3.type = RoomSpec.Type.BOSS
	boss3.stage = 3
	var d: int = rules.wage_debt
	_expect(_end(rules, boss, true, d, 50) == Endings.Ending.GOOD, "đủ mực thắng -> Good")
	_expect(_end(rules, boss, false, d, 50) == Endings.Ending.BEGGAR, "đủ mực thua -> Ăn xin")
	_expect(_end(rules, boss, true, d - 1, 50) == Endings.Ending.STARVED, "thiếu mực thắng -> Chết đói")
	_expect(_end(rules, boss, false, 0, 50) == Endings.Ending.ASYLUM, "thiếu mực thua -> Viện tâm thần")
	_expect(_end(rules, boss, false, d, 0) == Endings.Ending.BEGGAR, "hết máu trong boss cuối, đủ mực -> Ăn xin")
	_expect(_end(rules, boss, false, 0, 0) == Endings.Ending.ASYLUM, "hết máu trong boss cuối, thiếu mực -> Viện tâm thần")
	_expect(_end(rules, mid, false, d, 0) == Endings.Ending.ROBBERY, "hết máu trước boss cuối -> Cướp ngân hàng")
	_expect(_end(rules, boss3, true, 0, 0) == Endings.Ending.ROBBERY, "hết máu sau boss ải 3 -> Cướp ngân hàng")
	_expect(_end(rules, mid, true, d, 50) == -1, "còn máu giữa ván -> chưa kết thúc")
	_expect(_end(rules, boss3, true, 0, 50) == -1, "boss ải 3 không phải kết thúc")
	for e in 5:
		_expect(Endings.title(e) != Endings.IDS[e], "có tên kết thúc %d" % e)
	var run := RunRules.load_from_file()
	print("Đã kiểm tra %d điều kiện, %d lỗi." % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _end(rules: RunRules, spec: RoomSpec, won: bool, ink: int, hp: int) -> int:
	var run := RunState.new(rules, 1)
	run.ink = ink
	run.hp = hp
	var o := Endings.check(run, spec, won)
	return -1 if o == null else o.ending


func _expect(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("LỖI: ", msg)
