extends SceneTree
## Stage 6.6 Full 3-Lap AI Racing Validation & Performance Benchmark
## Runs REAL Jolt Physics + KartCollisionResolver 3-lap races on Beach Paradise
## across EASY, MEDIUM, and HARD, recording exact finish times, collisions,
## recoveries, overtake attempts, and physics frame timing.

var _passed: int = 0
var _failed: int = 0
var _collision_count: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _on_hit(_a: Node3D, _b: Node3D, _spd: float, _sev: String, _pt: Vector3) -> void:
	_collision_count += 1


func _init() -> void:
	call_deferred("_run_all")


func _run_difficulty_race(diff_level: int, diff_name: String) -> Dictionary:
	var gd := root.get_node("GameData")
	gd.set_ai_difficulty(diff_level)
	gd.current_mode = 0 # QUICK_RACE

	var game: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(game)
	for _i in 6:
		await physics_frame

	var rm := game.get_node("RaceManager")
	var ai_root := game.get_node("AIOpponents")
	var player := game.get_node("Kart")
	var resolver = game.get_node_or_null("KartCollisionResolver")
	var speedy = ai_root.get_node("AIKart_Speedy")
	var turbo = ai_root.get_node("AIKart_Turbo")
	var nitro = ai_root.get_node("AIKart_Nitro")

	_collision_count = 0
	if resolver:
		resolver.kart_collided.connect(_on_hit)

	# Move player out of the way after countdown verification so AI race cleanly unhindered
	player.controls_enabled = false
	player.global_position = Vector3(450.0, 0.2, 450.0)

	rm._begin_race()

	var max_frames: int = 12000 # 200s simulated time safety ceiling
	var avg_step_us: float = 0.0
	var step_samples: int = 0
	var max_y_seen: float = 0.0
	var finished_all: bool = false
	var frames_run: int = 0

	var t_start_us: int = Time.get_ticks_usec()
	for f in max_frames:
		var f0: int = Time.get_ticks_usec()
		await physics_frame
		var f1: int = Time.get_ticks_usec()
		if f >= 10 and f < 610:
			avg_step_us += float(f1 - f0)
			step_samples += 1
		frames_run = f + 1

		var all_fin: bool = true
		for ai in [speedy, turbo, nitro]:
			max_y_seen = maxf(max_y_seen, ai.global_position.y)
			var p = rm.get_ai_progress(ai)
			if not p or not p.finished:
				all_fin = false
		if all_fin:
			finished_all = true
			break
	var total_wall_ms: float = float(Time.get_ticks_usec() - t_start_us) / 1000.0
	if step_samples > 0:
		avg_step_us /= float(step_samples)

	var results := {
		"difficulty": diff_name,
		"all_finished": finished_all,
		"sim_seconds": float(frames_run) / 60.0,
		"wall_ms": total_wall_ms,
		"avg_physics_tick_ms": avg_step_us / 1000.0,
		"collisions": _collision_count,
		"max_y": max_y_seen,
		"ai": {},
	}
	var sum_time: float = 0.0
	var fin_count: int = 0
	for ai in [speedy, turbo, nitro]:
		var p = rm.get_ai_progress(ai)
		results["ai"][ai.racer_name] = {
			"laps": p.completed_laps,
			"finished": p.finished,
			"finish_time": p.finish_time,
			"overtakes": ai.overtake_attempts,
			"recoveries": ai.recovery_count,
		}
		if p.finished and p.finish_time > 0.0:
			sum_time += p.finish_time
			fin_count += 1
	results["avg_finish_time"] = (sum_time / float(fin_count)) if fin_count > 0 else -1.0

	game.queue_free()
	for _i in 3:
		await physics_frame
	return results


func _run_all() -> void:
	var gd := root.get_node("GameData")
	var orig_diff: int = gd.ai_difficulty
	var orig_mode: int = gd.current_mode

	print("=== STAGE 6.6 FULL 3-LAP AI RACE BENCHMARK ===")
	var r_easy: Dictionary = await _run_difficulty_race(0, "EASY")
	var r_med: Dictionary = await _run_difficulty_race(1, "MEDIUM")
	var r_hard: Dictionary = await _run_difficulty_race(2, "HARD")

	for r in [r_easy, r_med, r_hard]:
		print("------------------------------------------------------------")
		print("DIFFICULTY: %s | All Finished: %s | Avg Finish: %.2fs | Collisions: %d | MaxY: %.2f | AvgTick: %.3fms" % [
			r["difficulty"], str(r["all_finished"]), float(r["avg_finish_time"]),
			int(r["collisions"]), float(r["max_y"]), float(r["avg_physics_tick_ms"])
		])
		for k in ["Speedy", "Turbo", "Nitro"]:
			var d: Dictionary = r["ai"][k]
			print("  %-6s -> laps=%d/3 fin=%s time=%.2fs overtakes=%d recoveries=%d" % [
				k, int(d["laps"]), str(d["finished"]), float(d["finish_time"]),
				int(d["overtakes"]), int(d["recoveries"])
			])
		_check(bool(r["all_finished"]), "%s: All 3 AI completed 3 real laps on Beach Paradise" % r["difficulty"])
		_check(float(r["max_y"]) < 1.2, "%s: All AI stayed grounded (max_y=%.2f)" % [r["difficulty"], float(r["max_y"])])

	# Verify meaningful difficulty progression: HARD faster than MEDIUM faster than EASY
	_check(float(r_hard["avg_finish_time"]) < float(r_med["avg_finish_time"]), "HARD avg finish (%.2fs) < MEDIUM avg finish (%.2fs)" % [float(r_hard["avg_finish_time"]), float(r_med["avg_finish_time"])])
	_check(float(r_med["avg_finish_time"]) < float(r_easy["avg_finish_time"]), "MEDIUM avg finish (%.2fs) < EASY avg finish (%.2fs)" % [float(r_med["avg_finish_time"]), float(r_easy["avg_finish_time"])])

	# Restore user save
	gd.set_ai_difficulty(orig_diff)
	gd.current_mode = orig_mode

	print("=========================================")
	print("STAGE 6.6 FULL RACE SUMMARY: %d passed, %d failed" % [_passed, _failed])
	print("=========================================")
	quit(0 if _failed == 0 else 1)
