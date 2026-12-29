extends CharacterBody3D
class_name AIKartController
## Advanced arcade AI kart controller built on CharacterBody3D.
## Does NOT read keyboard or touch input and does NOT interfere with KartController.
## Features:
##   - Look-ahead spline racing line with clamped lateral lane offsets
##   - Upcoming corner curvature detection & smooth anticipatory braking
##   - Lightweight local racer awareness (10 Hz default, zero per-frame raycast spam)
##   - Collision avoidance, safe following distance & overtaking state machine
##   - Anti-oscillation lane cooldowns & side-clearance safety checks
##   - Difficulty personalities (EASY / MEDIUM / HARD) using fair physics limits
##   - Stuck / wrong-way / no-progress recovery with cooldown protection

enum Difficulty { EASY, MEDIUM, HARD }

enum AIState {
	FOLLOWING,
	APPROACHING,
	OVERTAKING,
	PASSING,
	RETURNING_TO_LINE,
	BLOCKED,
	RECOVERING,
}

@export_group("AI Difficulty & Identity")
@export var difficulty: Difficulty = Difficulty.MEDIUM
@export var racer_name: String = "Bot"
## Preferred lateral offset from centerline (meters).
@export var lane_offset: float = 0.0
## Maximum safe lateral offset from centerline (keeps kart well inside barriers).
@export var max_lane_offset: float = 4.8

@export_group("Speed & Acceleration")
@export var base_max_speed: float = 22.0
@export var max_reverse_speed: float = 8.0
@export var acceleration: float = 16.0
@export var deceleration: float = 9.0
@export var brake_deceleration: float = 24.0
## Minimum fraction of max speed kept when negotiating sharp corners.
@export_range(0.35, 1.0, 0.05) var corner_min_speed_factor: float = 0.55

@export_group("Steering & Racing Line")
@export var max_turn_rate: float = 2.7
@export var steer_response: float = 9.5
@export var waypoint_reach_radius: float = 6.5
@export var look_ahead_base_distance: float = 8.5
@export var look_ahead_speed_factor: float = 0.45
@export var look_ahead_max_distance: float = 18.0
@export var curvature_look_ahead_steps: int = 3
@export var lane_change_rate: float = 3.2

@export_group("Awareness & Overtaking")
## Update interval for nearby racer sensing (seconds). 0.10s = 10 Hz for mobile efficiency.
@export var sensor_interval: float = 0.10
@export var detect_range: float = 18.0
@export var rear_detect_range: float = 8.0
@export var block_lateral_width: float = 2.25
@export var side_clearance_width: float = 2.6
@export var side_clearance_length: float = 3.4
@export var overtake_lateral_clearance: float = 3.4
@export var base_follow_distance: float = 7.5
@export var lane_switch_cooldown: float = 1.3
@export var pass_clear_distance: float = 3.8
@export var max_overtake_duration: float = 5.5

@export_group("Physics & Recovery")
@export var gravity: float = 24.0
@export_range(0.0, 1.0, 0.05) var wall_speed_retention: float = 0.8
@export var stuck_speed_threshold: float = 1.2
@export var stuck_timeout: float = 1.4
@export var wrong_way_timeout: float = 0.70
@export var no_progress_timeout: float = 4.5
@export var reverse_recovery_duration: float = 0.95
@export var recovery_cooldown_duration: float = 1.8
@export var kill_plane_y: float = -15.0

@export_group("State & Debug")
## Set false during countdown or after the race finishes.
@export var controls_enabled: bool = false
@export var debug_enabled: bool = false

@export_group("Visual Wheel Feedback")
@export var visual_wheel_steer_angle: float = 0.5
@export var wheel_radius: float = 0.32
@export var front_left_pivot: Node3D
@export var front_right_pivot: Node3D
@export var wheel_meshes: Array[Node3D] = []
@export var steering_wheel_node: Node3D

# Public runtime navigation & intelligence state
var current_speed: float = 0.0
var steer_input_smoothed: float = 0.0
var waypoints: Array[Vector3] = []
var current_waypoint_index: int = 0
var completed_waypoints: int = 0
var is_recovering: bool = false
var ai_state: AIState = AIState.FOLLOWING
var active_lane_offset: float = 0.0
var target_lane_offset: float = 0.0
var current_target_speed: float = 0.0
var current_corner_severity: float = 0.0
var detected_racer_count: int = 0
var blocker_name: String = ""
var blocker_distance: float = 999.0
var approaching_from_behind: bool = false
var overtake_attempts: int = 0
var recovery_count: int = 0

var _base_lane_offset: float = 0.0
var _nearby_racers: Array[Node3D] = []
var _spawn_transform: Transform3D
var _stuck_timer: float = 0.0
var _wrong_way_timer: float = 0.0
var _no_progress_timer: float = 0.0
var _last_progress_wp: int = -1
var _recovery_timer: float = 0.0
var _recovery_cooldown_timer: float = 0.0
var _recovery_steer_dir: float = 1.0
var _sensor_timer: float = 0.0
var _lane_cooldown_timer: float = 0.0
var _overtake_timer: float = 0.0
var _overtake_target_node: Node3D = null
var _overtake_lane: float = 0.0
var _blocker_node: Node3D = null
var _blocker_speed: float = 0.0
var _blocker_lateral: float = 0.0
var _side_left_blocked: bool = false
var _side_right_blocked: bool = false
var _knockback_velocity: Vector3 = Vector3.ZERO
var _spin_velocity: float = 0.0
var _collision_stabilize_timer: float = 0.0
const KNOCKBACK_DECAY: float = 6.5
const SPIN_DECAY: float = 7.5
const MAX_KNOCKBACK_SPEED: float = 14.0
const MAX_SPIN_VELOCITY: float = 2.2


func _ready() -> void:
	_spawn_transform = global_transform
	_base_lane_offset = clampf(lane_offset, -max_lane_offset, max_lane_offset)
	active_lane_offset = _base_lane_offset
	target_lane_offset = _base_lane_offset
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)


func set_spawn_transform(spawn_transform: Transform3D) -> void:
	_spawn_transform = spawn_transform
	global_transform = spawn_transform


func set_base_lane_offset(offset: float) -> void:
	lane_offset = clampf(offset, -max_lane_offset, max_lane_offset)
	_base_lane_offset = lane_offset
	active_lane_offset = lane_offset
	target_lane_offset = lane_offset
	_overtake_lane = lane_offset
	_overtake_target_node = null
	if ai_state == AIState.OVERTAKING or ai_state == AIState.PASSING:
		ai_state = AIState.FOLLOWING


func set_nearby_racers(racers: Array[Node3D]) -> void:
	## Registers other racers (player + sibling AI) for lightweight proximity awareness.
	_nearby_racers.clear()
	for r in racers:
		if r and r != self:
			_nearby_racers.append(r)


func set_waypoints(points: Array[Vector3], start_index: int = 0) -> void:
	## Assigns closed-loop world-space centerline waypoints for AI navigation.
	waypoints = points.duplicate()
	if waypoints.is_empty():
		current_waypoint_index = 0
	else:
		current_waypoint_index = posmod(start_index, waypoints.size())
	completed_waypoints = 0
	_last_progress_wp = current_waypoint_index


func get_difficulty_speed_multiplier() -> float:
	match difficulty:
		Difficulty.EASY:
			return 0.74
		Difficulty.MEDIUM:
			return 0.88
		Difficulty.HARD:
			return 1.08 # 23.76 m/s (fairly close to player's 24.0 m/s)
	return 0.88


func get_difficulty_accel_multiplier() -> float:
	match difficulty:
		Difficulty.EASY:
			return 0.80
		Difficulty.MEDIUM:
			return 0.92
		Difficulty.HARD:
			return 1.09 # 17.44 m/s^2 (fairly close to player's 18.0 m/s^2)
	return 0.92


func get_difficulty_corner_factor() -> float:
	match difficulty:
		Difficulty.EASY:
			return minf(corner_min_speed_factor, 0.48)
		Difficulty.MEDIUM:
			return corner_min_speed_factor
		Difficulty.HARD:
			return maxf(corner_min_speed_factor, 0.72)
	return corner_min_speed_factor


func get_difficulty_follow_distance() -> float:
	match difficulty:
		Difficulty.EASY:
			return base_follow_distance + 2.0
		Difficulty.MEDIUM:
			return base_follow_distance
		Difficulty.HARD:
			return maxf(4.8, base_follow_distance - 1.7)
	return base_follow_distance


func get_difficulty_lane_cooldown() -> float:
	match difficulty:
		Difficulty.EASY:
			return lane_switch_cooldown * 1.55
		Difficulty.MEDIUM:
			return lane_switch_cooldown
		Difficulty.HARD:
			return maxf(0.75, lane_switch_cooldown * 0.72)
	return lane_switch_cooldown


func get_difficulty_lane_change_rate() -> float:
	match difficulty:
		Difficulty.EASY:
			return lane_change_rate * 0.75
		Difficulty.MEDIUM:
			return lane_change_rate
		Difficulty.HARD:
			return lane_change_rate * 1.25
	return lane_change_rate


func get_difficulty_recovery_cooldown() -> float:
	match difficulty:
		Difficulty.EASY:
			return recovery_cooldown_duration * 1.25
		Difficulty.MEDIUM:
			return recovery_cooldown_duration
		Difficulty.HARD:
			return maxf(1.0, recovery_cooldown_duration * 0.78)
	return recovery_cooldown_duration


func get_state_name() -> String:
	match ai_state:
		AIState.FOLLOWING:
			return "FOLLOWING"
		AIState.APPROACHING:
			return "APPROACHING"
		AIState.OVERTAKING:
			return "OVERTAKING"
		AIState.PASSING:
			return "PASSING"
		AIState.RETURNING_TO_LINE:
			return "RETURNING_TO_LINE"
		AIState.BLOCKED:
			return "BLOCKED"
		AIState.RECOVERING:
			return "RECOVERING"
	return "UNKNOWN"


func get_debug_info() -> Dictionary:
	return {
		"name": racer_name,
		"state": get_state_name(),
		"waypoint": current_waypoint_index,
		"waypoint_count": waypoints.size(),
		"target_speed": current_target_speed,
		"current_speed": current_speed,
		"lane_offset": active_lane_offset,
		"base_lane_offset": _base_lane_offset,
		"target_lane_offset": target_lane_offset,
		"corner_severity": current_corner_severity,
		"nearby_count": detected_racer_count,
		"blocker": blocker_name,
		"blocker_distance": blocker_distance,
		"approaching_behind": approaching_from_behind,
		"recovering": is_recovering,
		"recovery_count": recovery_count,
		"overtake_attempts": overtake_attempts,
	}


func reset_kart() -> void:
	global_transform = _spawn_transform
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	current_speed = 0.0
	current_target_speed = 0.0
	current_corner_severity = 0.0
	steer_input_smoothed = 0.0
	current_waypoint_index = 0
	completed_waypoints = 0
	_last_progress_wp = -1
	is_recovering = false
	ai_state = AIState.FOLLOWING
	_base_lane_offset = clampf(lane_offset, -max_lane_offset, max_lane_offset)
	active_lane_offset = _base_lane_offset
	target_lane_offset = _base_lane_offset
	detected_racer_count = 0
	blocker_name = ""
	blocker_distance = 999.0
	approaching_from_behind = false
	_blocker_node = null
	_overtake_target_node = null
	_side_left_blocked = false
	_side_right_blocked = false
	_stuck_timer = 0.0
	_wrong_way_timer = 0.0
	_no_progress_timer = 0.0
	_recovery_timer = 0.0
	_recovery_cooldown_timer = 0.0
	_sensor_timer = 0.0
	_lane_cooldown_timer = 0.0
	_overtake_timer = 0.0
	_knockback_velocity = Vector3.ZERO
	_spin_velocity = 0.0
	_collision_stabilize_timer = 0.0
	_update_visuals(0.0)


func _physics_process(delta: float) -> void:
	if global_position.y < kill_plane_y:
		reset_kart()
		return

	var grounded: bool = is_on_floor()

	if not controls_enabled or waypoints.is_empty():
		current_speed = move_toward(current_speed, 0.0, brake_deceleration * delta)
		current_target_speed = 0.0
		steer_input_smoothed = move_toward(steer_input_smoothed, 0.0, steer_response * delta)
		_apply_motion(grounded, delta)
		return

	# Tick lightweight cooldown timers
	if _recovery_cooldown_timer > 0.0:
		_recovery_cooldown_timer = maxf(0.0, _recovery_cooldown_timer - delta)
	if _lane_cooldown_timer > 0.0:
		_lane_cooldown_timer = maxf(0.0, _lane_cooldown_timer - delta)
	if _collision_stabilize_timer > 0.0:
		_collision_stabilize_timer = maxf(0.0, _collision_stabilize_timer - delta)

	_advance_waypoint_if_reached()

	# Throttled proximity sensing (default 10 Hz for Android efficiency)
	_sensor_timer -= delta
	if _sensor_timer <= 0.0:
		_sensor_timer = maxf(0.04, sensor_interval)
		_update_racer_awareness()
		if not is_recovering:
			_update_behavior_state()

	# Smoothly ease active lateral racing-line offset to prevent sudden swerves
	var eff_lane_rate: float = get_difficulty_lane_change_rate()
	if ai_state == AIState.OVERTAKING and _blocker_node and blocker_distance < 10.0:
		eff_lane_rate *= 1.55
	var safe_target_lane: float = _clamp_lane_for_side_safety(target_lane_offset)
	active_lane_offset = move_toward(active_lane_offset, safe_target_lane, eff_lane_rate * delta)

	# Compute smooth look-ahead target on the closed spline
	var target_pos: Vector3 = _get_look_ahead_world_position(active_lane_offset)
	var to_target: Vector3 = target_pos - global_position
	to_target.y = 0.0

	var forward_dir: Vector3 = _get_flat_forward()
	var desired_dir: Vector3 = to_target.normalized() if to_target.length_squared() > 0.0001 else forward_dir
	# Signed angle around +Y: positive = steer left, negative = steer right
	var angle_error: float = forward_dir.signed_angle_to(desired_dir, Vector3.UP)

	# Upcoming corner curvature across the next segments (anticipatory braking)
	var instant_severity: float = clampf(absf(angle_error) / deg_to_rad(55.0), 0.0, 1.0)
	var ahead_severity: float = _compute_upcoming_corner_severity()
	current_corner_severity = maxf(instant_severity, ahead_severity)

	# Stuck / wrong-way / no-progress recovery with cooldown protection
	_update_stuck_recovery(angle_error, delta)

	var target_steer: float
	var max_speed: float = base_max_speed * get_difficulty_speed_multiplier()

	if is_recovering:
		target_steer = _recovery_steer_dir
		current_target_speed = -max_reverse_speed * 0.72
		current_speed = move_toward(current_speed, current_target_speed, acceleration * delta)
	else:
		if ai_state == AIState.OVERTAKING:
			_overtake_timer += delta
			if _overtake_timer > max_overtake_duration:
				_transition_state(AIState.RETURNING_TO_LINE)
				_overtake_target_node = null
				target_lane_offset = _base_lane_offset
				_lane_cooldown_timer = get_difficulty_lane_cooldown()

		target_steer = clampf(angle_error / 0.62, -1.0, 1.0)

		# Speed control: anticipate corner severity scaled by difficulty
		var corner_factor: float = lerpf(1.0, get_difficulty_corner_factor(), current_corner_severity)
		var desired_speed: float = max_speed * corner_factor

		# Respect safe following distance when behind a blocker or blocked
		var follow_dist: float = get_difficulty_follow_distance()
		if _blocker_node and blocker_distance < detect_range:
			if ai_state == AIState.BLOCKED:
				var gap_ratio: float = clampf((blocker_distance - 3.6) / maxf(follow_dist - 3.6, 1.0), 0.0, 1.0)
				var pace_cap: float = minf(_blocker_speed + 0.4, max_speed * 0.72)
				desired_speed = minf(desired_speed, lerpf(maxf(2.0, _blocker_speed * 0.45), pace_cap, gap_ratio))
			elif ai_state == AIState.APPROACHING:
				var approach_ratio: float = clampf((blocker_distance - follow_dist * 0.65) / maxf(detect_range - follow_dist * 0.65, 1.0), 0.25, 1.0)
				desired_speed = minf(desired_speed, lerpf(maxf(3.0, _blocker_speed * 0.85), max_speed, approach_ratio))
			elif ai_state == AIState.OVERTAKING and blocker_distance < 8.0 and absf(active_lane_offset - _overtake_lane) > 1.1:
				# Ease throttle briefly while pulling laterally out from behind the bumper
				desired_speed = minf(desired_speed, maxf(_blocker_speed + 3.5, max_speed * 0.48))

		current_target_speed = desired_speed
		var eff_accel: float = acceleration * get_difficulty_accel_multiplier()
		var accel_rate: float
		if current_target_speed >= current_speed:
			accel_rate = eff_accel
		else:
			var excess: float = clampf((current_speed - current_target_speed) / 8.0, 0.25, 1.0)
			accel_rate = lerpf(deceleration, brake_deceleration * 0.78, excess)
		var grounded_scale: float = 1.0 if grounded else 0.25
		current_speed = move_toward(current_speed, current_target_speed, accel_rate * grounded_scale * delta)

	steer_input_smoothed = move_toward(steer_input_smoothed, target_steer, steer_response * delta)

	var steer_dir_sign: float = -1.0 if current_speed < -0.2 else 1.0
	if current_speed < 0.0 and ai_state == AIState.OVERTAKING:
		# While recovering speed mid-overtake, always steer nose toward target lane
		steer_dir_sign = 1.0
	var abs_speed: float = absf(current_speed)
	if abs_speed > 0.35:
		rotate_y(steer_input_smoothed * max_turn_rate * steer_dir_sign * delta)

	_apply_motion(grounded, delta)


func _get_flat_forward() -> Vector3:
	var forward_dir: Vector3 = -global_transform.basis.z
	forward_dir.y = 0.0
	if forward_dir.length_squared() < 0.0001:
		return Vector3.FORWARD
	return forward_dir.normalized()


func _get_segment_right(wp_index: int) -> Vector3:
	if waypoints.size() < 2:
		return Vector3.RIGHT
	var wp: Vector3 = waypoints[wp_index]
	var next_wp: Vector3 = waypoints[(wp_index + 1) % waypoints.size()]
	var seg_dir: Vector3 = next_wp - wp
	seg_dir.y = 0.0
	if seg_dir.length_squared() < 0.0001:
		return Vector3.RIGHT
	return seg_dir.normalized().cross(Vector3.UP).normalized()


func _get_look_ahead_world_position(lateral_offset: float) -> Vector3:
	var n: int = waypoints.size()
	if n == 0:
		return global_position
	if n == 1:
		return waypoints[0]

	var desired_look: float = clampf(
		look_ahead_base_distance + absf(current_speed) * look_ahead_speed_factor,
		look_ahead_base_distance,
		look_ahead_max_distance
	)
	# Shorten look-ahead when overtaking close behind a blocker so steering clears the bumper crisply
	if ai_state == AIState.OVERTAKING and _blocker_node and blocker_distance < 12.0:
		var ov_look: float = minf(desired_look, maxf(5.5, look_ahead_base_distance * 0.72))
		var seg_r: Vector3 = _get_segment_right(current_waypoint_index)
		var seg_f: Vector3 = _get_segment_tangent(current_waypoint_index)
		var clamped_lat: float = clampf(lateral_offset, -max_lane_offset, max_lane_offset)
		var base_center: Vector3 = waypoints[current_waypoint_index]
		var along: float = (global_position - base_center).dot(seg_f) + ov_look
		return base_center + seg_f * along + seg_r * clamped_lat
	var accum: float = 0.0
	var idx: int = current_waypoint_index
	var target_pt: Vector3 = waypoints[idx]
	var seg_right: Vector3 = _get_segment_right(idx)

	# Walk forward along closed spline segments until we reach desired look-ahead distance
	for _step in mini(n, 8):
		var next_idx: int = (idx + 1) % n
		var p_a: Vector3 = waypoints[idx]
		var p_b: Vector3 = waypoints[next_idx]
		var seg_vec: Vector3 = p_b - p_a
		seg_vec.y = 0.0
		var seg_len: float = seg_vec.length()
		if accum + seg_len >= desired_look and seg_len > 0.01:
			var t: float = clampf((desired_look - accum) / seg_len, 0.0, 1.0)
			target_pt = p_a.lerp(p_b, t)
			seg_right = seg_vec.normalized().cross(Vector3.UP).normalized()
			break
		accum += seg_len
		idx = next_idx
		target_pt = waypoints[idx]
		seg_right = _get_segment_right(idx)

	var clamped_offset: float = clampf(lateral_offset, -max_lane_offset, max_lane_offset)
	return target_pt + seg_right * clamped_offset


func _compute_upcoming_corner_severity() -> float:
	var n: int = waypoints.size()
	if n < 3:
		return 0.0
	var max_severity: float = 0.0
	var steps: int = maxi(1, curvature_look_ahead_steps)
	for s in steps:
		var i0: int = (current_waypoint_index + s) % n
		var i1: int = (i0 + 1) % n
		var i2: int = (i0 + 2) % n
		var d1: Vector3 = waypoints[i1] - waypoints[i0]
		var d2: Vector3 = waypoints[i2] - waypoints[i1]
		d1.y = 0.0
		d2.y = 0.0
		if d1.length_squared() < 0.001 or d2.length_squared() < 0.001:
			continue
		var bend_angle: float = d1.normalized().angle_to(d2.normalized())
		# Weight nearer bends slightly more strongly
		var weight: float = 1.0 - (float(s) * 0.16)
		var norm_angle: float = clampf((bend_angle / deg_to_rad(42.0)) * weight, 0.0, 1.0)
		if norm_angle > max_severity:
			max_severity = norm_angle
	return max_severity


func _update_racer_awareness() -> void:
	detected_racer_count = 0
	blocker_name = ""
	blocker_distance = 999.0
	approaching_from_behind = false
	_blocker_node = null
	_blocker_speed = 0.0
	_blocker_lateral = 0.0
	_side_left_blocked = false
	_side_right_blocked = false

	if _nearby_racers.is_empty():
		return

	var fwd: Vector3 = _get_flat_forward()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()

	for other in _nearby_racers:
		if not is_instance_valid(other):
			continue
		var rel: Vector3 = other.global_position - global_position
		rel.y = 0.0
		var flat_dist: float = rel.length()
		if flat_dist > detect_range:
			continue

		detected_racer_count += 1
		var ahead_dist: float = rel.dot(fwd)
		var lat_dist: float = rel.dot(right) # + = right of self, - = left of self
		var other_speed: float = _get_racer_speed(other)

		# Side awareness (prevent steering sideways into an adjacent kart)
		if absf(ahead_dist) <= side_clearance_length and absf(lat_dist) <= side_clearance_width:
			if lat_dist < 0.0:
				_side_left_blocked = true
			else:
				_side_right_blocked = true

		# Rear awareness
		if ahead_dist < -1.0 and ahead_dist >= -rear_detect_range and absf(lat_dist) <= block_lateral_width:
			if other_speed > current_speed + 0.5:
				approaching_from_behind = true

		# Forward blocking awareness (closest racer directly ahead in our path)
		if ahead_dist > 0.5 and ahead_dist < blocker_distance and absf(lat_dist) <= block_lateral_width:
			blocker_distance = ahead_dist
			_blocker_node = other
			_blocker_speed = other_speed
			_blocker_lateral = lat_dist
			blocker_name = _get_racer_label(other)


func _update_behavior_state() -> void:
	var follow_dist: float = get_difficulty_follow_distance()
	var max_speed: float = base_max_speed * get_difficulty_speed_multiplier()

	# Check active overtake target status using real world-space forward & lateral separation
	if _overtake_target_node and is_instance_valid(_overtake_target_node):
		var fwd: Vector3 = _get_flat_forward()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var rel: Vector3 = _overtake_target_node.global_position - global_position
		rel.y = 0.0
		var ahead_dist: float = rel.dot(fwd)
		var abs_lat_sep: float = absf(rel.dot(right))
		var side_clear: bool = abs_lat_sep >= 1.75 # > 1.65m kart width

		if ai_state == AIState.OVERTAKING:
			target_lane_offset = _overtake_lane
			if ahead_dist <= 2.2 and ahead_dist > -pass_clear_distance and side_clear:
				# Physically alongside/ahead with real lateral clearance -> PASSING
				_transition_state(AIState.PASSING)
			elif ahead_dist <= -pass_clear_distance:
				# Already fully clear past the target -> return smoothly to base line
				_overtake_target_node = null
				_transition_state(AIState.RETURNING_TO_LINE)
				target_lane_offset = _base_lane_offset
				_lane_cooldown_timer = get_difficulty_lane_cooldown()
			elif _blocker_node and _blocker_node != _overtake_target_node and blocker_distance < follow_dist:
				# A DIFFERENT racer is obstructing our overtaking lane
				_transition_state(AIState.BLOCKED)
			elif _blocker_node == _overtake_target_node and not side_clear and blocker_distance < 4.2 and absf(active_lane_offset - _overtake_lane) < 0.45:
				# Chosen lane is genuinely obstructed straight ahead (no lateral clearance)
				_overtake_target_node = null
				_lane_cooldown_timer = 0.25
				_transition_state(AIState.BLOCKED)
			return

		if ai_state == AIState.PASSING:
			target_lane_offset = _overtake_lane
			if ahead_dist <= -pass_clear_distance:
				# Safely past the target by full clear distance -> return to base racing line
				_overtake_target_node = null
				_transition_state(AIState.RETURNING_TO_LINE)
				target_lane_offset = _base_lane_offset
				_lane_cooldown_timer = get_difficulty_lane_cooldown()
			elif ahead_dist > 3.2 and not side_clear:
				# Hysteresis: target pulled back cleanly ahead with no side overlap
				_transition_state(AIState.APPROACHING)
				_overtake_target_node = null
			return

	# Return smoothly to preferred racing line once clear
	if ai_state == AIState.RETURNING_TO_LINE:
		target_lane_offset = _base_lane_offset
		if _blocker_node and blocker_distance < detect_range * 0.85:
			_transition_state(AIState.APPROACHING)
			return
		if absf(active_lane_offset - _base_lane_offset) < 0.35:
			_transition_state(AIState.FOLLOWING)
		return

	# Clear road ahead -> follow preferred racing line
	if not _blocker_node:
		target_lane_offset = _base_lane_offset
		if absf(active_lane_offset - _base_lane_offset) > 0.5:
			_transition_state(AIState.RETURNING_TO_LINE)
		else:
			_transition_state(AIState.FOLLOWING)
		return

	# Racer detected ahead: evaluate speed advantage and safe lane availability
	var closing: bool = (_blocker_speed < max_speed * 0.96) or (current_speed > _blocker_speed + 0.6)
	var within_overtake_dist: bool = blocker_distance < detect_range * 0.82
	var can_try_overtake: bool = _lane_cooldown_timer <= 0.0 and closing and within_overtake_dist

	if can_try_overtake:
		var chosen_lane: float = _pick_safe_overtake_lane()
		if not is_nan(chosen_lane):
			_overtake_lane = chosen_lane
			_overtake_target_node = _blocker_node
			_overtake_timer = 0.0
			target_lane_offset = chosen_lane
			overtake_attempts += 1
			_lane_cooldown_timer = get_difficulty_lane_cooldown()
			_transition_state(AIState.OVERTAKING)
			return

	# No safe overtake lane yet -> follow safely or hold blocked state
	if blocker_distance <= follow_dist:
		_transition_state(AIState.BLOCKED)
	else:
		_transition_state(AIState.APPROACHING)


func _pick_safe_overtake_lane() -> float:
	# Evaluate left and right alternate lanes inside road bounds [-max_lane_offset, +max_lane_offset].
	# Easy AI only attempts overtakes when there is generous space.
	var margin: float = 0.45 if difficulty == Difficulty.EASY else 0.15
	var usable_max: float = max_lane_offset - margin
	var candidates: Array[float] = []

	# Compute overtake lanes relative to the BLOCKER's road position so we never pick
	# a lane that steers back into the blocker's bumper!
	var blocker_lane: float = active_lane_offset + _blocker_lateral
	var left_candidate: float = blocker_lane - overtake_lateral_clearance
	var right_candidate: float = blocker_lane + overtake_lateral_clearance

	var left_ok: bool = (not _side_left_blocked) and left_candidate >= -usable_max and _is_lane_clear_ahead(left_candidate)
	var right_ok: bool = (not _side_right_blocked) and right_candidate <= usable_max and _is_lane_clear_ahead(right_candidate)

	if not left_ok and not right_ok:
		# Fallback: allow a geometrically valid side-clear lane if the blocker is further away
		left_ok = (not _side_left_blocked) and left_candidate >= -usable_max
		right_ok = (not _side_right_blocked) and right_candidate <= usable_max

	if left_ok:
		candidates.append(left_candidate)
	if right_ok:
		candidates.append(right_candidate)

	if candidates.is_empty():
		return NAN
	if candidates.size() == 1:
		return candidates[0]

	# Prefer the side opposite the blocker's lateral offset (exact sign, no wrong-side deadzone)
	if _blocker_lateral >= 0.0:
		return left_candidate
	return right_candidate


func _is_lane_clear_ahead(candidate_lane: float) -> bool:
	## Checks whether any nearby racer already occupies the target lane ahead of us.
	if _nearby_racers.is_empty():
		return true
	var fwd: Vector3 = _get_flat_forward()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var lane_delta: float = candidate_lane - active_lane_offset
	for other in _nearby_racers:
		if not is_instance_valid(other):
			continue
		var rel: Vector3 = other.global_position - global_position
		rel.y = 0.0
		var ahead_dist: float = rel.dot(fwd)
		if ahead_dist < -1.5 or ahead_dist > detect_range * 0.78:
			continue
		var lat_dist: float = rel.dot(right)
		if absf(lat_dist - lane_delta) < block_lateral_width:
			return false
	return true


func _clamp_lane_for_side_safety(desired_lane: float) -> float:
	var clamped: float = clampf(desired_lane, -max_lane_offset, max_lane_offset)
	if _side_left_blocked and clamped < active_lane_offset:
		return active_lane_offset
	if _side_right_blocked and clamped > active_lane_offset:
		return active_lane_offset
	return clamped


func _transition_state(new_state: AIState) -> void:
	if ai_state != new_state:
		ai_state = new_state


func _get_racer_speed(node: Node3D) -> float:
	if node is AIKartController:
		return (node as AIKartController).current_speed
	if node is KartController:
		return (node as KartController).current_speed
	return 0.0


func _get_racer_label(node: Node3D) -> String:
	if node is AIKartController:
		return (node as AIKartController).racer_name
	if node is KartController:
		return "Player"
	return String(node.name)


func get_planar_total_velocity() -> Vector3:
	var forward_dir: Vector3 = _get_flat_forward()
	var total := forward_dir * current_speed + _knockback_velocity
	total.y = 0.0
	return total


func apply_collision_impulse(
	impulse: Vector3,
	yaw_impulse: float,
	impact_speed: float,
	_other: Node3D = null
) -> void:
	## Applies planar arcade momentum transfer and triggers brief steering stabilization.
	var forward_dir: Vector3 = _get_flat_forward()
	var flat_impulse := Vector3(impulse.x, 0.0, impulse.z)
	var fwd_delta: float = flat_impulse.dot(forward_dir)
	var lateral_impulse: Vector3 = flat_impulse - forward_dir * fwd_delta

	current_speed = clampf(current_speed + fwd_delta * 0.85, -max_reverse_speed, base_max_speed)
	if impact_speed > 2.5 and fwd_delta < 0.0:
		current_speed *= lerpf(1.0, 0.84, clampf((impact_speed - 2.5) / 14.0, 0.0, 1.0))

	_knockback_velocity += lateral_impulse + forward_dir * (fwd_delta * 0.15)
	if _knockback_velocity.length() > MAX_KNOCKBACK_SPEED:
		_knockback_velocity = _knockback_velocity.normalized() * MAX_KNOCKBACK_SPEED

	_spin_velocity = clampf(_spin_velocity + yaw_impulse, -MAX_SPIN_VELOCITY, MAX_SPIN_VELOCITY)
	# Brief pause before another lane shift so AI doesn't repeatedly push into a contacted kart
	if _collision_stabilize_timer <= 0.0:
		_collision_stabilize_timer = 0.45
		if ai_state == AIState.OVERTAKING and fwd_delta < -1.5 and absf(current_speed) < 0.8:
			# Dead-stopped against a blocker while overtaking — yield briefly and re-pick
			_overtake_target_node = null
			_transition_state(AIState.APPROACHING)
			_lane_cooldown_timer = maxf(_lane_cooldown_timer, 0.35)
		else:
			_lane_cooldown_timer = maxf(_lane_cooldown_timer, 0.55)


func _apply_motion(grounded: bool, delta: float) -> void:
	var forward_dir: Vector3 = _get_flat_forward()

	var kb_decay: float = exp(-KNOCKBACK_DECAY * delta)
	_knockback_velocity *= kb_decay
	if _knockback_velocity.length_squared() < 0.0025:
		_knockback_velocity = Vector3.ZERO

	if absf(_spin_velocity) > 0.005:
		rotate_y(_spin_velocity * delta)
		_spin_velocity *= exp(-SPIN_DECAY * delta)
	else:
		_spin_velocity = 0.0

	velocity.x = forward_dir.x * current_speed + _knockback_velocity.x
	velocity.z = forward_dir.z * current_speed + _knockback_velocity.z

	if grounded and velocity.y <= 0.0:
		velocity.y = -0.1
	else:
		velocity.y -= gravity * delta

	var speed_before: float = absf(current_speed)
	move_and_slide()

	if get_slide_collision_count() > 0 and speed_before > 0.1:
		var planar := Vector3(velocity.x, 0.0, velocity.z)
		var projected: float = planar.dot(forward_dir)
		if _hit_wall():
			projected *= wall_speed_retention
		current_speed = clampf(projected, -max_reverse_speed, base_max_speed)

	_update_visuals(delta)


func _hit_wall() -> bool:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col and absf(col.get_normal().y) < 0.5:
			return true
	return false


func _update_stuck_recovery(angle_error: float, delta: float) -> void:
	if is_recovering:
		_recovery_timer -= delta
		if _recovery_timer <= 0.0:
			is_recovering = false
			_stuck_timer = 0.0
			_wrong_way_timer = 0.0
			_no_progress_timer = 0.0
			_recovery_cooldown_timer = get_difficulty_recovery_cooldown()
			_transition_state(AIState.FOLLOWING)
		return

	if _recovery_cooldown_timer > 0.0:
		return

	# Track waypoint progress timer
	if current_waypoint_index != _last_progress_wp:
		_last_progress_wp = current_waypoint_index
		_no_progress_timer = 0.0
	else:
		_no_progress_timer += delta

	# 1. Stuck low speed against barrier
	if absf(current_speed) < stuck_speed_threshold and ai_state != AIState.BLOCKED:
		_stuck_timer += delta
	else:
		_stuck_timer = maxf(0.0, _stuck_timer - delta * 2.0)

	# 2. Facing wrong direction along the track
	var track_dir: Vector3 = _get_segment_tangent(current_waypoint_index)
	var fwd: Vector3 = _get_flat_forward()
	if fwd.dot(track_dir) < -0.25:
		_wrong_way_timer += delta
	else:
		_wrong_way_timer = maxf(0.0, _wrong_way_timer - delta * 2.0)

	# Trigger controlled reverse recovery (never teleports or skips checkpoints)
	var should_recover: bool = (
		_stuck_timer >= stuck_timeout
		or _wrong_way_timer >= wrong_way_timeout
		or _no_progress_timer >= no_progress_timeout
	)
	if should_recover:
		is_recovering = true
		recovery_count += 1
		_recovery_timer = reverse_recovery_duration
		_recovery_steer_dir = -1.0 if angle_error >= 0.0 else 1.0
		_overtake_target_node = null
		_transition_state(AIState.RECOVERING)


func _get_segment_tangent(wp_index: int) -> Vector3:
	if waypoints.size() < 2:
		return Vector3.FORWARD
	var wp: Vector3 = waypoints[wp_index]
	var next_wp: Vector3 = waypoints[(wp_index + 1) % waypoints.size()]
	var seg: Vector3 = next_wp - wp
	seg.y = 0.0
	return seg.normalized() if seg.length_squared() > 0.0001 else Vector3.FORWARD


func _advance_waypoint_if_reached() -> void:
	if waypoints.is_empty():
		return
	var target: Vector3 = waypoints[current_waypoint_index]
	var flat_dist: float = Vector2(global_position.x - target.x, global_position.z - target.z).length()
	if flat_dist <= waypoint_reach_radius:
		current_waypoint_index = (current_waypoint_index + 1) % waypoints.size()
		completed_waypoints += 1
		return
	# Catch up cleanly if wide overtaking bypassed the exact radius of current_waypoint
	var next_idx: int = (current_waypoint_index + 1) % waypoints.size()
	var next_dist: float = Vector2(global_position.x - waypoints[next_idx].x, global_position.z - waypoints[next_idx].z).length()
	if next_dist < flat_dist and next_dist <= waypoint_reach_radius * 1.15:
		current_waypoint_index = next_idx
		completed_waypoints += 1


func _update_visuals(delta: float) -> void:
	var steer_angle: float = steer_input_smoothed * visual_wheel_steer_angle
	if front_left_pivot:
		front_left_pivot.rotation.y = steer_angle
	if front_right_pivot:
		front_right_pivot.rotation.y = steer_angle
	if steering_wheel_node:
		steering_wheel_node.rotation.z = steer_input_smoothed * 0.7

	if wheel_radius > 0.01:
		var angular_step: float = -(current_speed / wheel_radius) * delta
		for wheel in wheel_meshes:
			if wheel:
				wheel.rotate_x(angular_step)
