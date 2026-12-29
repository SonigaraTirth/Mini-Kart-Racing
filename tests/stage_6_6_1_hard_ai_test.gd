extends SceneTree
## Stage 6.6.1 Real-Physics Hard AI Challenge & Overtaking Verification
## Tests Hard AI against a MOVING human player (real KartController,
## AIKartController, BeachParadise, KartCollisionResolver, RaceManager).

var _passed: int = 0
var _failed: int = 0
var _collisions: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _on_hit(_a: Node3D, _b: Node3D, _spd: float, _sev: String, _pt: Vector3) -> void:
	_collisions += 1


func _init() -> void:
	call_deferred("_run_all")


func _step(n: int) -> void:
	for _i in n:
		await physics_frame


func _setup_pair(g: Node, p_pos: Vector3, n_pos: Vector3, fwd: Vector3, p_spd: float, n_spd: float, wp_idx: int) -> void:
	var p := g.get_node("Kart")
	var ai_root := g.get_node("AIOpponents")
	var s = ai_root.get_node("AIKart_Speedy")
	var t = ai_root.get_node("AIKart_Turbo")
	var n = ai_root.get_node("AIKart_Nitro")
	s.controls_enabled = false
	s.global_position = Vector3(450.0, 0.2, 450.0)
	t.controls_enabled = false
	t.global_position = Vector3(-450.0, 0.2, 450.0)

	var flat_f := Vector3(fwd.x, 0.0, fwd.z).normalized()
	var basis := Basis.looking_at(flat_f, Vector3.UP)

	p.global_transform = Transform3D(basis, p_pos)
	p.velocity = flat_f * p_spd
	p.current_speed = p_spd
	p._knockback_velocity = Vector3.ZERO
	p._spin_velocity = 0.0
	p.controls_enabled = true

	n.reset_kart()
	n.global_transform = Transform3D(basis, n_pos)
	n.current_waypoint_index = wp_idx
	n.set_base_lane_offset(0.0)
	n.current_speed = n_spd
	n._knockback_velocity = Vector3.ZERO
	n._spin_velocity = 0.0
	n._sensor_timer = 0.0
	n._lane_cooldown_timer = 0.0
	n.controls_enabled = true


func _run_all() -> void:
	var gd := root.get_node("GameData")
	var orig_diff: int = gd.ai_difficulty
	var orig_mode: int = gd.current_mode
	gd.set_ai_difficulty(2) # HARD
	gd.current_mode = 0 # QUICK_RACE

	var g: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(g)
	await _step(6)

	var rm := g.get_node("RaceManager")
	var p := g.get_node("Kart")
	var n = g.get_node("AIOpponents/AIKart_Nitro")
	var resolver = g.get_node_or_null("KartCollisionResolver")
	if resolver:
		resolver.kart_collided.connect(_on_hit)

	# Verify HARD applied to all 3 AI
	var all_hard: bool = true
	for rname in ["Speedy", "Turbo", "Nitro"]:
		if g.get_node("AIOpponents/AIKart_%s" % rname).difficulty != 2:
			all_hard = false
	_check(all_hard, "All 3 AI opponents configured to HARD (2)")

	rm._begin_race()
	await _step(2)

	var wp: Array = n.waypoints
	var straight_dir: Vector3 = (wp[2] - wp[1]).normalized()
	var right_dir: Vector3 = straight_dir.cross(Vector3.UP).normalized()

	# --- TEST 1-5: Hard AI starts 10m behind a MOVING player (15 m/s cruise), catches up, overtakes & stays ahead >= 3.0s ---
	print("=== TEST A: Hard AI Catch-Up, Overtake & Hold Lead (Player cruise 15.0 m/s) ===")
	_collisions = 0
	var orig_p_max: float = p.max_forward_speed
	p.max_forward_speed = 15.0
	_setup_pair(g, wp[1] + Vector3(0, 0.2, 0), wp[1] - straight_dir * 10.0 + Vector3(0, 0.2, 0), straight_dir, 14.0, 15.0, 2)
	Input.action_press("accelerate")

	var saw_ov := false
	var saw_pass := false
	var saw_ret := false
	var max_lat := 0.0
	var min_ahead := 999.0
	var consec_ahead := 0
	var max_consec_ahead := 0
	var prev_st: String = n.get_state_name()
	for f in 540: # 9.0s
		await physics_frame
		var st: String = n.get_state_name()
		if st != prev_st:
			print("  [STATE t=%.2fs] %s -> %s (lane=%.2f->%.2f)" % [float(f) / 60.0, prev_st, st, n.active_lane_offset, n.target_lane_offset])
			prev_st = st
		if st == "OVERTAKING": saw_ov = true
		elif st == "PASSING": saw_pass = true
		elif st == "RETURNING_TO_LINE": saw_ret = true
		max_lat = maxf(max_lat, absf(n.active_lane_offset))
		var fwd_p: Vector3 = -p.global_transform.basis.z
		fwd_p.y = 0.0
		var ahead: float = (p.global_position - n.global_position).dot(fwd_p.normalized())
		min_ahead = minf(min_ahead, ahead)
		if ahead <= -1.5:
			consec_ahead += 1
			max_consec_ahead = maxi(max_consec_ahead, consec_ahead)
		else:
			consec_ahead = 0
	Input.action_release("accelerate")
	print("  Measured: max_lat=%.2fm | min_ahead=%+.2fm | sustained_ahead=%.2fs | ai_spd=%.1f | p_spd=%.1f | cols=%d | rec=%d" % [
		max_lat, min_ahead, float(max_consec_ahead) / 60.0, n.current_speed, p.current_speed, _collisions, n.recovery_count
	])
	_check(saw_ov, "T1: Hard AI entered OVERTAKING against moving player (15 m/s)")
	_check(saw_pass, "T2: Hard AI entered PASSING with lateral clearance")
	_check(saw_ret, "T3: Hard AI entered RETURNING_TO_LINE after pass")
	_check(max_lat >= 1.2, "T4: Hard AI physically moved around player (max_lat=%.2fm)" % max_lat)
	_check(max_consec_ahead >= 180, "T5: Hard AI remained ahead for >= 3.0s (%.2fs)" % (float(max_consec_ahead) / 60.0))

	# --- TEST 6: Player blocks LEFT lane; Hard AI chooses OPEN RIGHT lane safely ---
	print("=== TEST B: Player Blocks Left Lane, Hard AI Uses Open Right Lane ===")
	_collisions = 0
	p.max_forward_speed = 11.0
	_setup_pair(g, wp[1] - right_dir * 2.0 + Vector3(0, 0.2, 0), wp[1] - straight_dir * 10.0 - right_dir * 1.5 + Vector3(0, 0.2, 0), straight_dir, 10.0, 14.0, 2)
	n.set_base_lane_offset(-1.5)
	Input.action_press("accelerate")
	var passed_right := false
	for _f in 300:
		await physics_frame
		if n.active_lane_offset > 0.2:
			passed_right = true
	Input.action_release("accelerate")
	print("  Measured: max_right_lane=%.2fm | cols=%d | rec=%d" % [n.active_lane_offset, _collisions, n.recovery_count])
	_check(passed_right, "T6: Hard AI picked open RIGHT lane when player blocked LEFT")

	# --- TEST 7: Side-by-side stability ---
	print("=== TEST C: Side-by-Side Driving Stability ===")
	_collisions = 0
	p.max_forward_speed = 16.0
	_setup_pair(g, wp[1] - right_dir * 1.1 + Vector3(0, 0.2, 0), wp[1] + right_dir * 1.1 + Vector3(0, 0.2, 0), straight_dir, 15.0, 15.0, 2)
	Input.action_press("accelerate")
	var max_y := 0.0
	for _f in 120:
		await physics_frame
		max_y = maxf(max_y, maxf(p.global_position.y, n.global_position.y))
	Input.action_release("accelerate")
	_check(max_y < 0.9, "T7: Side-by-side driving stays grounded (max_y=%.2fm)" % max_y)

	# --- TEST 8: After losing position, Hard AI can challenge & pass again ---
	print("=== TEST D: Re-Challenge After Losing Position ===")
	p.max_forward_speed = 12.0
	_setup_pair(g, wp[1] + Vector3(0, 0.2, 0), wp[1] - straight_dir * 10.0 + Vector3(0, 0.2, 0), straight_dir, 12.0, 13.0, 2)
	var ov_before: int = n.overtake_attempts
	Input.action_press("accelerate")
	var re_passed := false
	for _f in 360:
		await physics_frame
		var fwd_p: Vector3 = -p.global_transform.basis.z
		fwd_p.y = 0.0
		if (p.global_position - n.global_position).dot(fwd_p.normalized()) <= -2.5:
			re_passed = true
			break
	Input.action_release("accelerate")
	_check(re_passed and n.overtake_attempts > ov_before, "T8: Hard AI re-challenges and passes player again (attempts %d -> %d)" % [ov_before, n.overtake_attempts])

	# Restore player max speed & user save
	p.max_forward_speed = orig_p_max
	gd.set_ai_difficulty(orig_diff)
	gd.current_mode = orig_mode

	g.queue_free()
	await _step(2)
	print("=========================================")
	print("STAGE 6.6.1 SUMMARY: %d passed, %d failed" % [_passed, _failed])
	print("=========================================")
	quit(0 if _failed == 0 else 1)
