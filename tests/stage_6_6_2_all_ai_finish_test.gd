extends SceneTree
## Stage 6.6.2 Real-Physics Complete Three-Lap AI Race Verification
## Tests:
##   1. All 3 AI (Speedy, Turbo, Nitro) complete Lap 1, Lap 2, Lap 3 via real Area3D checkpoints & finish line.
##   2. No AI is prematurely marked finished before Lap 3.
##   3. Each finished AI stops racing cleanly and records exactly one valid finish time.
##   4. CRITICAL: Player finishes FIRST while AI are still racing -> unfinished AI CONTINUE until all 3 finish!
##   5. Final standings contain Player + all 3 AI ordered by actual finish time.
##   6. Restart resets all AI to Lap 1 / CP 0 / unfinished with zero duplicate registrations.

var _passed: int = 0
var _failed: int = 0
var _ai_laps_seen: Dictionary = {"Speedy": [], "Turbo": [], "Nitro": []}
var _ai_finish_events: Dictionary = {"Speedy": 0, "Turbo": 0, "Nitro": 0}


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _on_ai_lap(ai_name: String, lap_num: int, _total_laps: int) -> void:
	if _ai_laps_seen.has(ai_name):
		(_ai_laps_seen[ai_name] as Array).append(lap_num)
	print("  [LAP] %s completed lap %d/3" % [ai_name, lap_num])


func _on_ai_finish(ai_name: String, fin_time: float) -> void:
	if _ai_finish_events.has(ai_name):
		_ai_finish_events[ai_name] = int(_ai_finish_events[ai_name]) + 1
	print("  [FINISH] %s finished 3/3 laps in %.3fs" % [ai_name, fin_time])


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var gd := root.get_node("GameData")
	var orig_diff: int = gd.ai_difficulty
	var orig_mode: int = gd.current_mode
	gd.set_ai_difficulty(1) # MEDIUM
	gd.current_mode = 0 # QUICK_RACE

	var g: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(g)
	for _i in 6:
		await physics_frame

	var rm := g.get_node("RaceManager")
	var ai_root := g.get_node("AIOpponents")
	var player := g.get_node("Kart")
	var speedy = ai_root.get_node("AIKart_Speedy")
	var turbo = ai_root.get_node("AIKart_Turbo")
	var nitro = ai_root.get_node("AIKart_Nitro")

	rm.ai_lap_completed.connect(_on_ai_lap)
	rm.ai_race_finished.connect(_on_ai_finish)

	_check(ai_root.get_child_count() == 3, "Quick Race spawns 3 AI opponents")
	_check(rm.get_all_ai_progress().size() == 3, "RaceManager tracks all 3 AI independently")

	# Park player off the racing line initially, start the race, and let AI race cleanly
	rm._begin_race()
	player.controls_enabled = false
	player.global_position = Vector3(450.0, 0.2, 450.0)

	# Simulate until Speedy finishes Lap 1, then trigger a legitimate Player 3-lap finish
	# using real finish-line crossing so we verify unfinished AI KEEP RACING after player finishes!
	var player_finished_early: bool = false
	var premature_ai_finish: bool = false
	var max_frames: int = 12000 # 200s simulated ceiling
	var all_ai_finished: bool = false

	for f in max_frames:
		await physics_frame

		# Check no AI marked finished before completing 3 laps
		for ai in [speedy, turbo, nitro]:
			var p = rm.get_ai_progress(ai)
			if p.finished and p.completed_laps < 3:
				premature_ai_finish = true

		# Once at least one AI completes Lap 1 (all 3 still unfinished!), simulate player finishing P1
		if not player_finished_early and rm.get_ai_progress(speedy).completed_laps >= 1:
			# Verify all 3 AI are still unfinished when player finishes
			var still_racing_count: int = 0
			for ai in [speedy, turbo, nitro]:
				if not rm.get_ai_progress(ai).finished:
					still_racing_count += 1
			_check(still_racing_count == 3, "All 3 AI still unfinished when Player finishes P1 (%d/3)" % still_racing_count)

			# Legitimately finalize player's 3-lap finish via RaceManager finish handler
			rm.current_lap = rm.total_laps
			rm.next_checkpoint_index = rm.total_checkpoints
			rm._on_finish_line_crossed(player)
			player_finished_early = true
			print("  [PLAYER FINISHED FIRST] t=%.2fs -> RaceState=%d (FINISHED)" % [rm.race_time, int(rm.state)])

		var count_fin: int = 0
		for ai in [speedy, turbo, nitro]:
			if rm.get_ai_progress(ai).finished:
				count_fin += 1
		if count_fin == 3:
			all_ai_finished = true
			# Step a few extra frames to confirm finished AI stay stopped
			for _k in 10:
				await physics_frame
			break

	_check(not premature_ai_finish, "No AI prematurely marked finished before Lap 3")
	_check(player_finished_early, "Player finished first scenario triggered")
	_check(all_ai_finished, "All 3 AI continued after Player finished and completed all 3 real laps")

	for ai in [speedy, turbo, nitro]:
		var p = rm.get_ai_progress(ai)
		_check(p.completed_laps == 3 and p.finished, "%s completed 3/3 valid laps" % ai.racer_name)
		_check(p.finish_time > 0.0 and p.finish_time >= rm.race_time, "%s has valid finish time > player time (%.2fs >= %.2fs)" % [ai.racer_name, p.finish_time, rm.race_time])
		_check(not ai.controls_enabled, "%s stopped racing after its valid finish" % ai.racer_name)
		_check(int(_ai_finish_events[ai.racer_name]) == 1, "%s emitted exactly 1 finish event" % ai.racer_name)
		_check((_ai_laps_seen[ai.racer_name] as Array).size() == 2, "%s emitted lap 1 & lap 2 completion events" % ai.racer_name)

	# Verify Final Standings order (Player P1, then AI sorted by ascending finish_time)
	var ranks: Array = rm.get_rankings()
	_check(ranks.size() == 4, "Final standings contain all 4 racers")
	var sorted_ok: bool = true
	for i in range(ranks.size() - 1):
		if float(ranks[i]["finish_time"]) > float(ranks[i + 1]["finish_time"]):
			sorted_ok = false
	_check(sorted_ok, "Final standings ordered by ascending actual finish time")
	print("--- FINAL STANDINGS ---")
	for r in ranks:
		print("  P%d: %-8s (%s) | laps=%d/3 | time=%.3fs" % [
			int(r["position"]), str(r["name"]), str(r["racer_type"]),
			int(r["completed_laps"]), float(r["finish_time"])
		])

	# Verify Restart resets all AI to Lap 1 / CP 0 / unfinished with zero duplicates
	rm.restart_race()
	for _i in 4:
		await physics_frame
	_check(ai_root.get_child_count() == 3, "Restart preserves exactly 3 AI karts (no duplicates)")
	_check(rm.get_all_ai_progress().size() == 3, "Restart preserves exactly 3 AI progress trackers")
	for ai in [speedy, turbo, nitro]:
		var p = rm.get_ai_progress(ai)
		_check(p.current_lap == 1 and p.completed_laps == 0 and p.next_checkpoint_index == 0 and not p.finished and p.finish_time < 0.0, "%s fully reset after restart" % ai.racer_name)

	gd.set_ai_difficulty(orig_diff)
	gd.current_mode = orig_mode
	g.queue_free()
	for _i in 2:
		await physics_frame

	print("=========================================")
	print("STAGE 6.6.2 SUMMARY: %d passed, %d failed" % [_passed, _failed])
	print("=========================================")
	quit(0 if _failed == 0 else 1)
