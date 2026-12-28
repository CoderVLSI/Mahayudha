extends SceneTree
## Bot duels for balance: godot --headless --path godot --fixed-fps 60 --script res://tests/mace_bots.gd -- [skill_player] [skill_foe] [n] [hero]
func _init() -> void: run()
func run() -> void:
	await process_frame
	var u := OS.get_cmdline_user_args()
	var gs := root.get_node("GameState")
	gs.mace_hero = u[3]
	var won := 0; var secs := 0.0; var n := int(u[2]); var tot := {}; var left := 0.0
	for i in n:
		seed(i * 77 + 5)
		change_scene_to_file("res://scenes/mace_duel.tscn")
		await process_frame
		await process_frame
		var a: Node = current_scene
		var p: MaceFighter = a.player_archer
		var o: MaceFighter = a.opponent_archer
		p.is_ai = true
		p.ai_skill = float(u[0])
		o.ai_skill = float(u[1])
		var t := 0
		while not a.match_ended and t < 60 * 300:
			await physics_frame
			t += 1
		won += int(o.is_dead)
		secs += t / 60.0
		left += (p.hp if o.is_dead else o.hp) / float(n)
		for k in p.stats: tot[k] = tot.get(k, 0) + p.stats[k] / float(n)
	print("BOTS %s skill %s vs %s: won %d/%d, avg %.0f s, winner had %.0f hp, stats %s" % [u[3], u[0], u[1], won, n, secs / n, left, tot])
	quit()
