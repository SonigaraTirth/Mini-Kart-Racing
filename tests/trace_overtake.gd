extends SceneTree
## Temporary Stage 6.5.2.1 Diagnostic Test — Real-Physics AI Overtake Trace
## Scenario: Nitro (Hard AI) starts behind a slower moving Player on Beach Paradise.
## Verifies actual physical overtaking (not just state transitions).
## Does NOT modify production gameplay scripts.

const MAX_SIM_FRAMES: int = 420 # 7.0s @ 60 Hz physics
const LOG_EVERY_FRAMES: int = 15 # 0.25s intervals
const PLAYER_CRUISE_MAX_SPEED: float = 9.0

var _collision_events: Array[String] = []
var _recovery_events: Array[String] = []
var _state_transitions: Array[String] = []
var _elapsed: float = 0.0
var _nitro_ref: Node = null
var _player_ref: Node = null


func _init() -> void:
	call_deferred("_run_trace")


func _on_kart_collided(
	kart_a: Node3D,
	kart_b: Node3D,
	impact_speed: float,
	severity: String,
	_contact_point: Vector3
) -> void:
	var msg := "[COLLISION] t=%.2fs %s <-> %s | impact=%.2f m/s (%s)" % [
		_elapsed, kart_a.name, kart_b.name, impact_speed, severity
	]
	_collision_events.append(msg)
	print(msg)


func _run_trace() -> void:
	var game_data := root.get_node_or_null("GameData")
	if not game_data:
		printerr("FAIL: GameData autoload not found.")
		quit(1)
		return

	game_data.current_mode = 0 # QUICK_RACE
	var game: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(game)
	for _i in 6:
		await physics_frame

	var rm := game.get_node("RaceManager")
	var player := game.get_node("Kart")
	var ai_root := game.get_node("AIOpponents")
	var speedy = ai_root.get_node("AIKart_Speedy")
	var turbo = ai_root.get_node("AIKart_Turbo")
	var nitro = ai_root.get_node("AIKart_Nitro")
	var resolver = game.get_node_or_null("KartCollisionResolver")

	_player_ref = player
	_nitro_ref = nitro

	if resolver:
		resolver.kart_collided.connect(_on_kart_collided)

	# Start race so RaceManager and all physics systems are in real RACING state
	rm._begin_race()
	await physics_frame

	# Park non-target AI far off the test straight to isolate Player vs Nitro
	speedy.controls_enabled = false
	speedy.global_position = Vector3(400.0, 0.2, 400.0)
	turbo.controls_enabled = false
	turbo.global_position = Vector3(-400.0, 0.2, 400.0)

	# Place moving Player ahead and Nitro behind on Beach Paradise straight (wp[1] -> wp[2])
	var wp: Array = nitro.waypoints
	if wp.size() < 3:
		printerr("FAIL: Insufficient Beach Paradise waypoints.")
		game.queue_free()
		quit(1)
		return

	var track_dir: Vector3 = wp[2] - wp[1]
	track_dir.y = 0.0
	track_dir = track_dir.normalized()
	var basis := Basis.looking_at(track_dir, Vector3.UP)

	# Configure Player to cruise steadily forward via real accelerate input
	player.max_forward_speed = PLAYER_CRUISE_MAX_SPEED
	player.global_transform = Transform3D(basis, wp[1] + Vector3(0.0, 0.2, 0.0))
	player.current_speed = 6.0
	player._knockback_velocity = Vector3.ZERO
	player._spin_velocity = 0.0
	player.controls_enabled = true

	# Place Nitro 12m behind Player on the same centerline
	nitro.reset_kart()
	nitro.global_transform = Transform3D(basis, wp[1] - track_dir * 12.0 + Vector3(0.0, 0.2, 0.0))
	nitro.current_waypoint_index = 2
	nitro.set_base_lane_offset(0.0)
	nitro.current_speed = 12.0
	nitro.controls_enabled = true
	nitro._sensor_timer = 0.0
	nitro._lane_cooldown_timer = 0.0

	# Hold accelerate on Player so it actively drives forward along the track
	Input.action_press("accelerate")

	var start_rel: Vector3 = player.global_position - nitro.global_position
	start_rel.y = 0.0
	var initial_ahead_dist: float = start_rel.dot(track_dir)
	var prev_state: String = nitro.get_state_name()
	var prev_recovering: bool = nitro.is_recovering
	var max_lat_offset: float = 0.0
	var min_ahead_dist: float = initial_ahead_dist # negative means Nitro is ahead of Player
	var saw_overtaking: bool = false
	var saw_passing: bool = false
	var saw_returning_to_line: bool = false
	var consecutive_ahead_frames: int = 0
	var max_consecutive_ahead_frames: int = 0
	var stayed_grounded: bool = true
	var prev_nitro_pos: Vector3 = nitro.global_position
	var prev_player_pos: Vector3 = player.global_position
	var max_frame_step_nitro: float = 0.0
	var max_frame_step_player: float = 0.0
	var no_teleport: bool = true
	var state_order_indices: Dictionary = {}
	var step_order_counter: int = 0
	const SUSTAINED_AHEAD_FRAMES: int = 30 # 0.50s @ 60 Hz physics
	const MAX_FRAME_STEP_METERS: float = 1.2 # 72 m/s ceiling catches any teleport instantly

	print("=== STAGE 6.5.2.1 OVERTAKE DIAGNOSTIC TRACE ===")
	print("Start: Nitro %.2fm behind Player | Player cruise cap=%.1f m/s | Nitro difficulty=HARD" % [
		initial_ahead_dist, PLAYER_CRUISE_MAX_SPEED
	])
	print("--------------------------------------------------------------------------------")

	for frame in MAX_SIM_FRAMES:
		await physics_frame
		_elapsed = float(frame + 1) / 60.0

		var st: String = nitro.get_state_name()
		var p_fwd: Vector3 = -player.global_transform.basis.z
		p_fwd.y = 0.0
		if p_fwd.length_squared() > 0.0001:
			p_fwd = p_fwd.normalized()
		else:
			p_fwd = track_dir

		var rel: Vector3 = player.global_position - nitro.global_position
		rel.y = 0.0
		var dist: float = rel.length()
		var ahead_dist: float = rel.dot(p_fwd) # >0 = player ahead, <0 = nitro ahead

		min_ahead_dist = minf(min_ahead_dist, ahead_dist)
		max_lat_offset = maxf(max_lat_offset, absf(nitro.active_lane_offset))
		if nitro.global_position.y <= -2.0 or player.global_position.y <= -2.0:
			stayed_grounded = false

		var n_step: float = nitro.global_position.distance_to(prev_nitro_pos)
		var p_step: float = player.global_position.distance_to(prev_player_pos)
		max_frame_step_nitro = maxf(max_frame_step_nitro, n_step)
		max_frame_step_player = maxf(max_frame_step_player, p_step)
		if n_step > MAX_FRAME_STEP_METERS or p_step > MAX_FRAME_STEP_METERS:
			no_teleport = false
		prev_nitro_pos = nitro.global_position
		prev_player_pos = player.global_position

		if ahead_dist <= -2.5:
			consecutive_ahead_frames += 1
			max_consecutive_ahead_frames = maxi(max_consecutive_ahead_frames, consecutive_ahead_frames)
		else:
			consecutive_ahead_frames = 0

		if st == "OVERTAKING":
			saw_overtaking = true
		elif st == "PASSING":
			saw_passing = true
		elif st == "RETURNING_TO_LINE":
			saw_returning_to_line = true

		# Log every state transition
		if st != prev_state:
			if not state_order_indices.has(st):
				step_order_counter += 1
				state_order_indices[st] = step_order_counter
			var t_msg := "[STATE] t=%.2fs %s -> %s | dist=%.2fm ahead=%.2fm lane=%.2f->%.2f" % [
				_elapsed, prev_state, st, dist, ahead_dist, nitro.active_lane_offset, nitro.target_lane_offset
			]
			_state_transitions.append("%s -> %s" % [prev_state, st])
			print(t_msg)
			prev_state = st

		# Log recovery edge transitions
		if nitro.is_recovering != prev_recovering:
			var r_msg := "[RECOVERY] t=%.2fs recovering=%s (count=%d)" % [
				_elapsed, str(nitro.is_recovering), nitro.recovery_count
			]
			_recovery_events.append(r_msg)
			print(r_msg)
			prev_recovering = nitro.is_recovering

		# Periodic telemetry sample
		if frame % LOG_EVERY_FRAMES == 0:
			var ov_target: String = "none"
			if nitro._overtake_target_node and is_instance_valid(nitro._overtake_target_node):
				ov_target = String(nitro._overtake_target_node.name)
			elif not String(nitro.blocker_name).is_empty():
				ov_target = "blk:" + String(nitro.blocker_name)
			print("t=%.2fs | st=%-17s | ai=%.1f p=%.1f m/s | dist=%.2fm (ahead=%+.2fm) | lane=%+.2f->%+.2f | tgt=%s | rec=%s" % [
				_elapsed, st, nitro.current_speed, player.current_speed, dist, ahead_dist,
				nitro.active_lane_offset, nitro.target_lane_offset, ov_target,
				("Y" if nitro.is_recovering else "N")
			])

	Input.action_release("accelerate")

	# Strict independent assertions (state transitions alone OR physical movement alone do NOT pass!)
	var moved_around: bool = max_lat_offset >= 1.2
	var reached_ahead: bool = min_ahead_dist <= -2.5
	var stayed_ahead_sustained: bool = max_consecutive_ahead_frames >= SUSTAINED_AHEAD_FRAMES
	var final_ahead_dist: float = (player.global_position - nitro.global_position).dot(-player.global_transform.basis.z)

	print("--------------------------------------------------------------------------------")
	print("Transitions: %s" % ", ".join(_state_transitions))
	print("Max lateral offset: %.2fm | Min ahead_dist: %+.2fm (negative = Nitro ahead)" % [max_lat_offset, min_ahead_dist])
	print("Sustained ahead (>=2.5m): %d frames (%.2fs) | Final ahead_dist: %+.2fm" % [
		max_consecutive_ahead_frames, float(max_consecutive_ahead_frames) / 60.0, final_ahead_dist
	])
	print("Collisions: %d | Recoveries: %d" % [_collision_events.size(), _recovery_events.size()])
	var correct_order: bool = (
		state_order_indices.has("OVERTAKING")
		and state_order_indices.has("PASSING")
		and state_order_indices.has("RETURNING_TO_LINE")
		and int(state_order_indices["OVERTAKING"]) < int(state_order_indices["PASSING"])
		and int(state_order_indices["PASSING"]) < int(state_order_indices["RETURNING_TO_LINE"])
	)
	print("--- INDEPENDENT CONDITIONS ---")
	print("[%s] 1. Entered OVERTAKING state" % ("PASS" if saw_overtaking else "FAIL"))
	print("[%s] 2. Entered PASSING state (strict — RETURNING_TO_LINE not accepted as substitute)" % ("PASS" if saw_passing else "FAIL"))
	print("[%s] 3. Entered RETURNING_TO_LINE state (order OVERTAKING->PASSING->RETURNING_TO_LINE: %s)" % [("PASS" if (saw_returning_to_line and correct_order) else "FAIL"), str(correct_order)])
	print("[%s] 4. Physically moved around player (max lateral %.2fm >= 1.20m)" % [("PASS" if moved_around else "FAIL"), max_lat_offset])
	print("[%s] 5. Physically became >=2.5m ahead of player (min ahead_dist %+.2fm)" % [("PASS" if reached_ahead else "FAIL"), min_ahead_dist])
	print("[%s] 6. Remained >=2.5m ahead for >=0.50s (%.2fs / %d consecutive frames)" % [("PASS" if stayed_ahead_sustained else "FAIL"), float(max_consecutive_ahead_frames) / 60.0, max_consecutive_ahead_frames])
	print("[%s] 7. Both karts remained grounded throughout test" % ("PASS" if stayed_grounded else "FAIL"))
	print("[%s] 8. No teleportation / artificial position changes (max step Nitro=%.3fm, Player=%.3fm)" % [("PASS" if no_teleport else "FAIL"), max_frame_step_nitro, max_frame_step_player])

	var passed: bool = (
		saw_overtaking
		and saw_passing
		and saw_returning_to_line
		and correct_order
		and moved_around
		and reached_ahead
		and stayed_ahead_sustained
		and stayed_grounded
		and no_teleport
	)
	if passed:
		print("RESULT: PASS — All 8 independent overtaking conditions satisfied.")
	else:
		var reasons: Array[String] = []
		if not saw_overtaking:
			reasons.append("never entered OVERTAKING state")
		if not saw_passing:
			reasons.append("never entered PASSING state")
		if not saw_returning_to_line or not correct_order:
			reasons.append("missing or out-of-order OVERTAKING->PASSING->RETURNING_TO_LINE")
		if not moved_around:
			reasons.append("did not move laterally around player (max_lat=%.2fm)" % max_lat_offset)
		if not reached_ahead:
			reasons.append("never became >=2.5m ahead of player (min_ahead=%+.2fm)" % min_ahead_dist)
		if not stayed_ahead_sustained:
			reasons.append("did not stay >=2.5m ahead for >=0.50s (max %.2fs)" % (float(max_consecutive_ahead_frames) / 60.0))
		if not stayed_grounded:
			reasons.append("kart fell off track / ungrounded")
		if not no_teleport:
			reasons.append("teleport detected (step > %.2fm)" % MAX_FRAME_STEP_METERS)
		print("RESULT: FAIL — %s" % "; ".join(reasons))

	game.queue_free()
	await physics_frame
	quit(0 if passed else 1)
