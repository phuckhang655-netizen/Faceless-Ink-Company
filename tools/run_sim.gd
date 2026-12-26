extends SceneTree
## Đo độ khó cả ván bằng bot:
##   godot --headless --script res://tools/run_sim.gd -- --n 300 --seed 1 --skill 1
## In tỉ lệ thắng ván, tỉ lệ sống tới từng ải, tỉ lệ thắng theo loại phòng.

func _init() -> void:
	var n := 300
	var p_seed := 1
	var skill := 1
	var diff := 0
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		match args[i]:
			"--n":
				n = int(args[i + 1])
			"--seed":
				p_seed = int(args[i + 1])
			"--diff":
				diff = int(args[i + 1])
			"--skill":
				skill = int(args[i + 1])
	AbilityRegistry.clear()
	AbilityLibrary.register_all()
	var db := UnitDatabase.load_from_file()
	var rules := RunRules.load_from_file()
	var config := BattleConfig.from_dict(db.config)
	var table := SynergyTable.load_from_file()
	var cleared := 0
	var endings := [0, 0, 0, 0, 0]
	var died_stage := [0, 0, 0, 0, 0, 0]
	var wins: Dictionary = {}
	var played: Dictionary = {}
	var hp_sum := 0
	var timeouts := 0
	var sw: Dictionary = {}
	var sp: Dictionary = {}
	var sv: Dictionary = {}
	var battles := 0
	var final_inks: Array = []
	rules.difficulty = diff
	for i in n:
		var o: RunBot.Outcome = RunBot.play(rules, db, config, table, p_seed * 100003 + i, skill)
		if o.ending >= 0:
			endings[o.ending] += 1
		if o.ending >= 0 and o.ending <= 3:
			final_inks.append(o.final_ink)
		if o.completed:
			cleared += 1
			hp_sum += o.final_hp
		else:
			died_stage[o.died_at_room / (RunRules.MAX_LAYERS * RunRules.MAX_NODES) + 1] += 1
		for k in o.played_by_type:
			played[k] = int(played.get(k, 0)) + int(o.played_by_type[k])
			wins[k] = int(wins.get(k, 0)) + int(o.wins_by_type.get(k, 0))
		timeouts += o.timeouts
		for e in o.stage_log:
			var k2: String = "ải %d %s" % [e[0], e[1]]
			sp[k2] = int(sp.get(k2, 0)) + 1
			sw[k2] = int(sw.get(k2, 0)) + (1 if e[2] else 0)
			sv[k2] = int(sv.get(k2, 0)) + int(e[5])
		battles += o.battles
	print("== %d ván, bot skill %d, độ khó %s ==" % [n, skill, Difficulty.level_name(diff)])
	print("Thắng cả ván: %.1f%% (HP còn lại trung bình khi thắng: %.0f)" % [100.0 * cleared / n, float(hp_sum) / maxf(cleared, 1)])
	for s in range(1, 6):
		print("Chết ở ải %d: %.1f%%" % [s, 100.0 * died_stage[s] / n])
	for k in played:
		print("%s: thắng %.1f%% (%d trận)" % [k, 100.0 * wins[k] / played[k], played[k]])
	var keys := sp.keys()
	keys.sort()
	for k2 in keys:
		print("  %s: thắng %.0f%% (%d trận, vốn mực ra trận TB %d)" % [k2, 100.0 * sw[k2] / sp[k2], sp[k2], sv[k2] / sp[k2]])
	for e in 5:
		print("Kết thúc %s: %.1f%%" % [Endings.title(e), 100.0 * endings[e] / n])
	if not final_inks.is_empty():
		final_inks.sort()
		print("Mực lúc kết thúc ván (%d ván tới boss cuối): trung vị %d, p75 %d, p90 %d, lớn nhất %d" % [final_inks.size(), final_inks[final_inks.size() / 2], final_inks[final_inks.size() * 3 / 4], final_inks[final_inks.size() * 9 / 10], final_inks[-1]])
	print("Hòa: %.1f%% số trận" % [100.0 * timeouts / maxf(battles, 1)])
	AbilityRegistry.clear()
	quit(0)
