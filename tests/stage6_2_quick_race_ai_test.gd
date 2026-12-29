extends SceneTree

var passed: int = 0
var failures: Array[String] = []

func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("PASS: ", label, (" (" + detail + ")" if detail != "" else ""))
	else:
		failures.append(label + (" (" + detail + ")" if detail != "" else ""))
		print("FAIL: ", label, (" (" + detail + ")" if detail != "" else ""))

func _step_frames(n: int) -> void:
	for i in n:
		await physics_frame

func _complete_lap(track: BeachParadiseTrack, kart: KartController) -> void:
	for i in track.checkpoints.size():
		track.checkpoints[i].checkpoint_entered.emit(i, kart)
	track.finish_line.finish_line_crossed.emit(kart)

func _complete_ai_lap(track: BeachParadiseTrack, ai: AIKartController) -> void:
	for i in track.checkpoints.size():
		track.checkpoints[i].ai_checkpoint_entered.emit(i, ai)
	track.finish_line.ai_finish_line_crossed.emit(ai)

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var gd := root.get_node("GameData")
	gd.reset_all_data()

	# --- 1. QUICK RACE: 3 AI opponents + 1 Player ---
	gd.current_mode = gd.GameMode.QUICK_RACE
	var game := (load("res://scenes/game/game.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _step_frames(10)

	var ai_root := game.get_node("AIOpponents") as Node3D
	var track := game.get_node("BeachParadise") as BeachParadiseTrack
	var player := game.get_node("Kart") as KartController
	var race := game.get_node("RaceManager") as RaceManager
	var ai_count := ai_root.get_child_count()
	_check("Quick Race spawns exactly 3 AI opponents", ai_count == 3, "count=%d" % ai_count)

	var ais: Array[AIKartController] = []
	for child in ai_root.get_children():
		ais.append(child as AIKartController)

	# Distinct colors (and none equal to player's color)
	var player_color: Color = gd.get_selected_color()
	var seen_colors: Array[Color] = [player_color]
	var colors_distinct := true
	for ai in ais:
		var ch := ai.get_node("Visuals/Body/Chassis") as MeshInstance3D
		var c := (ch.get_surface_override_material(0) as StandardMaterial3D).albedo_color
		for s in seen_colors:
			if c.is_equal_approx(s):
				colors_distinct = false
		seen_colors.append(c)
	_check("All 4 karts have distinct colors", colors_distinct)

	# Stage 6.5.3: All 3 AI opponents inherit the player-selected GameData.ai_difficulty
	var diffs := [ais[0].difficulty, ais[1].difficulty, ais[2].difficulty]
	var expected_d: int = gd.ai_difficulty
	_check("All 3 AI opponents apply selected difficulty", diffs[0] == expected_d and diffs[1] == expected_d and diffs[2] == expected_d, str(diffs))

	# Distinct starting positions (no overlap >= 3.5m apart)
	var all_positions: Array[Vector3] = [player.global_position]
	var start_positions: Array[Vector3] = []
	for ai in ais:
		all_positions.append(ai.global_position)
		start_positions.append(ai.global_position)
	var no_overlap := true
	var min_sep := 999.0
	for i in all_positions.size():
		for j in range(i + 1, all_positions.size()):
			var d := all_positions[i].distance_to(all_positions[j])
			min_sep = minf(min_sep, d)
			if d < 3.5:
				no_overlap = false
	_check("All 4 karts have non-overlapping grid positions", no_overlap, "min_sep=%.2fm" % min_sep)

	# All grounded on road
	var all_grounded := player.is_on_floor()
	for ai in ais:
		if not ai.is_on_floor():
			all_grounded = false
	_check("All 4 karts grounded on road", all_grounded)

	# Locked during countdown
	var locked_ok := true
	await _step_frames(25)
	for i in ais.size():
		if ais[i].controls_enabled or ais[i].global_position.distance_to(start_positions[i]) > 0.05:
			locked_ok = false
	_check("All 3 AI karts stay stationary during countdown", locked_ok)

	# Move together after GO!
	race._begin_race()
	Input.action_press("accelerate")
	await _step_frames(40)
	Input.action_release("accelerate")
	var ai_moved_ok := true
	for i in ais.size():
		if ais[i].global_position.distance_to(start_positions[i]) < 2.0:
			ai_moved_ok = false
	_check("All 3 AI karts drive after GO!", ai_moved_ok)
	_check("Player kart drives after GO!", player.global_position.distance_to(all_positions[0]) > 2.0)

	# Existing checkpoints and finish line work for player only
	for i in 3:
		_complete_lap(track, player)
	await _step_frames(2)
	_check("Player completes 3-lap Quick Race cleanly", race.state == RaceManager.RaceState.FINISHED)
	# Stage 6.6.2 lifecycle: unfinished AI keep racing while player's race_time stays frozen
	var frozen_player_time: float = race.race_time
	var unfinished_keep_driving := true
	for ai in ais:
		var prog: AIRaceProgress = race.get_ai_progress(ai)
		if prog and not prog.finished and not ai.controls_enabled:
			unfinished_keep_driving = false
	_check("Unfinished AI retain controls when player finishes", unfinished_keep_driving)

	# Complete all 3 valid laps for AI[0] while state == FINISHED; verify it stops & player time stays frozen
	var first_ai: AIKartController = ais[0]
	var first_pos_before: Vector3 = ais[1].global_position
	await _step_frames(15)
	_check("Player race_time remains frozen after player finishes", is_equal_approx(race.race_time, frozen_player_time))
	_check("Unfinished AI continues moving after player finishes", ais[1].global_position.distance_to(first_pos_before) > 0.5)
	for _l in 3:
		_complete_ai_lap(track, first_ai)
	await _step_frames(2)
	var first_prog: AIRaceProgress = race.get_ai_progress(first_ai)
	_check("AI completes valid 3 laps while RaceState == FINISHED", first_prog != null and first_prog.finished and first_prog.completed_laps == 3)
	_check("Finished AI locks its own controls after completing 3 laps", not first_ai.controls_enabled)
	_check("Remaining unfinished AI are not prematurely locked", ais[1].controls_enabled and ais[2].controls_enabled)

	# Multiple restarts do NOT duplicate AI karts and reset everything cleanly
	race.restart_race()
	await _step_frames(2)
	race.restart_race()
	await _step_frames(4)
	_check("Multiple restarts do not duplicate AI karts", ai_root.get_child_count() == 3)
	var reset_ok := true
	for i in ais.size():
		var dist := ais[i].global_position.distance_to(start_positions[i])
		if dist > 0.25 or ais[i].current_waypoint_index != 1 or ais[i].completed_waypoints != 0 or absf(ais[i].current_speed) > 0.01 or ais[i].controls_enabled:
			print("  DEBUG AI[%d]: start=%s now=%s dist=%.3f" % [i, start_positions[i], ais[i].global_position, dist])
			reset_ok = false
	_check("Restart resets all 3 AI positions, waypoints, speed, and lock", reset_ok)

	game.queue_free()
	await _step_frames(2)

	# --- 2. TIME TRIAL: 0 AI opponents ---
	gd.current_mode = gd.GameMode.TIME_TRIAL
	var tt_game := (load("res://scenes/game/game.tscn") as PackedScene).instantiate()
	root.add_child(tt_game)
	await _step_frames(3)
	_check("Time Trial spawns 0 AI opponents", tt_game.get_node("AIOpponents").get_child_count() == 0)
	tt_game.queue_free()
	await _step_frames(2)

	# --- 3. OFFLINE PRACTICE: 0 AI opponents ---
	gd.current_mode = gd.GameMode.OFFLINE_PRACTICE
	var pr_game := (load("res://scenes/game/game.tscn") as PackedScene).instantiate()
	root.add_child(pr_game)
	await _step_frames(3)
	_check("Offline Practice spawns 0 AI opponents", pr_game.get_node("AIOpponents").get_child_count() == 0)
	pr_game.queue_free()

	gd.reset_all_data()
	print("--- SUMMARY: %d passed, %d failed ---" % [passed, failures.size()])
	quit(0 if failures.is_empty() else 1)
