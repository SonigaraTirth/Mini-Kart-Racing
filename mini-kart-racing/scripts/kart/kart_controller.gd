extends CharacterBody3D
class_name KartController
## Arcade-style 3D kart controller built on CharacterBody3D.
## Reads controls strictly from Godot Input Map actions:
##   accelerate, reverse, steer_left, steer_right, brake, reset_kart.

@export_group("Speed & Acceleration")
@export var max_forward_speed: float = 24.0
@export var max_reverse_speed: float = 9.0
@export var acceleration: float = 18.0
@export var reverse_acceleration: float = 12.0
@export var deceleration: float = 10.0
@export var brake_deceleration: float = 28.0

@export_group("Steering")
## Base turn rate in radians per second when steering at optimal speed.
@export var max_turn_rate: float = 2.4
## Speed below which steering response ramps up smoothly from zero.
@export var min_steer_speed: float = 0.6
## Speed at which steering reaches full responsiveness.
@export var full_steer_speed: float = 7.0
## Multiplier applied to turn rate at max forward speed (prevents twitchiness).
@export var high_speed_steer_factor: float = 0.65
## How quickly steering input eases toward the target value.
@export var steer_response: float = 10.0

@export_group("Physics & Collision")
@export var gravity: float = 24.0
## Fraction of forward speed kept when glancing along a wall.
@export_range(0.0, 1.0, 0.05) var wall_speed_retention: float = 0.85

@export_group("Recovery")
## Tilt angle (degrees) considered overturned.
@export var flip_angle_degrees: float = 65.0
## Seconds the kart must remain overturned before auto-recovering.
@export var recovery_delay: float = 1.2
## Height offset added above current position when uprighting.
@export var recovery_lift: float = 0.6
## Fallback reset if the kart falls below this world Y coordinate.
@export var kill_plane_y: float = -15.0

@export_group("Visual Wheel Feedback")
@export var visual_wheel_steer_angle: float = 0.5
@export var wheel_radius: float = 0.32
@export var front_left_pivot: Node3D
@export var front_right_pivot: Node3D
@export var wheel_meshes: Array[Node3D] = []
@export var steering_wheel_node: Node3D

@export_group("State")
## When false, driving inputs and manual reset are disabled (used during countdown/finish).
@export var controls_enabled: bool = true
## Set false when a higher-level Game/RaceManager handles reset_kart (R) restarts.
@export var handle_reset_input: bool = true

# Runtime state
var current_speed: float = 0.0
var steer_input_smoothed: float = 0.0
var _spawn_transform: Transform3D
var _overturned_timer: float = 0.0
var _knockback_velocity: Vector3 = Vector3.ZERO
var _spin_velocity: float = 0.0
const KNOCKBACK_DECAY: float = 6.5
const SPIN_DECAY: float = 7.5
const MAX_KNOCKBACK_SPEED: float = 14.0
const MAX_SPIN_VELOCITY: float = 2.2


func _ready() -> void:
	_spawn_transform = global_transform
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)


func set_spawn_transform(spawn_transform: Transform3D) -> void:
	## Updates the respawn transform used by reset_kart().
	_spawn_transform = spawn_transform
	global_transform = spawn_transform


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		current_speed = 0.0
		steer_input_smoothed = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor() and velocity.y <= 0.0:
			velocity.y = -0.1
		else:
			velocity.y -= gravity * delta
		move_and_slide()
		return

	# Manual reset action (R) — only when kart owns reset input (e.g., standalone test arena)
	if handle_reset_input and Input.is_action_just_pressed("reset_kart"):
		reset_kart()
		return

	# Check for out-of-bounds fall or overturned recovery
	if global_position.y < kill_plane_y:
		reset_kart()
		return
	_update_overturned_recovery(delta)

	# Gather Input Map values
	var throttle_input: float = Input.get_action_strength("accelerate")
	var reverse_input: float = Input.get_action_strength("reverse")
	var brake_input: float = Input.get_action_strength("brake")
	var raw_steer: float = Input.get_axis("steer_right", "steer_left")

	# Smooth steering input for responsive yet stable arcade feel
	steer_input_smoothed = move_toward(steer_input_smoothed, raw_steer, steer_response * delta)

	var grounded: bool = is_on_floor()

	# Update forward/reverse speed along the kart's local facing axis (-Z)
	_update_speed(throttle_input, reverse_input, brake_input, grounded, delta)

	# Apply speed-dependent yaw steering
	_apply_steering(delta)

	# Compute planar velocity along local forward (-Z) plus decaying collision knockback
	var forward_dir: Vector3 = -global_transform.basis.z
	forward_dir.y = 0.0
	if forward_dir.length_squared() > 0.0001:
		forward_dir = forward_dir.normalized()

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

	# Vertical gravity and floor grounding
	if grounded and velocity.y <= 0.0:
		velocity.y = -0.1
	else:
		velocity.y -= gravity * delta

	var speed_before_move: float = absf(current_speed)
	move_and_slide()

	# Sync logical speed with actual collision outcome so wall impacts slow cleanly
	if get_slide_collision_count() > 0 and speed_before_move > 0.1:
		var actual_planar := Vector3(velocity.x, 0.0, velocity.z)
		var projected: float = actual_planar.dot(forward_dir)
		if _hit_wall():
			projected *= wall_speed_retention
		current_speed = clampf(projected, -max_reverse_speed, max_forward_speed)

	# Update wheel steering pivots and rolling spin visuals
	_update_visuals(delta)


func _update_speed(
	throttle: float,
	reverse: float,
	brake: float,
	grounded: bool,
	delta: float
) -> void:
	var accel_scale: float = 1.0 if grounded else 0.25

	if brake > 0.1:
		current_speed = move_toward(current_speed, 0.0, brake_deceleration * delta)
		return

	if throttle > 0.01 and reverse <= 0.01:
		if current_speed < 0.0:
			# Braking out of reverse before accelerating forward
			current_speed = move_toward(current_speed, 0.0, brake_deceleration * accel_scale * delta)
		else:
			current_speed = move_toward(
				current_speed,
				max_forward_speed * throttle,
				acceleration * accel_scale * delta
			)
	elif reverse > 0.01 and throttle <= 0.01:
		if current_speed > 0.0:
			# Braking out of forward motion before reversing
			current_speed = move_toward(current_speed, 0.0, brake_deceleration * accel_scale * delta)
		else:
			current_speed = move_toward(
				current_speed,
				-max_reverse_speed * reverse,
				reverse_acceleration * accel_scale * delta
			)
	else:
		# Natural coast deceleration
		var coast_rate: float = deceleration if grounded else deceleration * 0.2
		current_speed = move_toward(current_speed, 0.0, coast_rate * delta)


func _apply_steering(delta: float) -> void:
	var abs_speed: float = absf(current_speed)
	if abs_speed < min_steer_speed or absf(steer_input_smoothed) < 0.001:
		return

	# Ramp up smoothly from low speed, then soften slightly at high speed
	var low_factor: float = clampf(
		(abs_speed - min_steer_speed) / maxf(full_steer_speed - min_steer_speed, 0.1),
		0.0,
		1.0
	)
	var speed_ratio: float = clampf(abs_speed / maxf(max_forward_speed, 0.1), 0.0, 1.0)
	var high_factor: float = lerpf(1.0, high_speed_steer_factor, speed_ratio)

	# Reverse steering direction naturally when backing up
	var direction_sign: float = 1.0 if current_speed >= 0.0 else -1.0
	var yaw_delta: float = steer_input_smoothed * max_turn_rate * low_factor * high_factor * direction_sign * delta
	rotate_y(yaw_delta)


func _hit_wall() -> bool:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col and absf(col.get_normal().y) < 0.5:
			return true
	return false


func _update_overturned_recovery(delta: float) -> void:
	var up_dot: float = clampf(global_transform.basis.y.dot(Vector3.UP), -1.0, 1.0)
	var tilt_deg: float = rad_to_deg(acos(up_dot))
	if tilt_deg > flip_angle_degrees:
		_overturned_timer += delta
		if _overturned_timer >= recovery_delay:
			_recover_upright()
	else:
		_overturned_timer = 0.0


func _recover_upright() -> void:
	_overturned_timer = 0.0
	var forward_flat: Vector3 = -global_transform.basis.z
	forward_flat.y = 0.0
	if forward_flat.length_squared() < 0.001:
		forward_flat = Vector3.FORWARD
	forward_flat = forward_flat.normalized()

	var pos: Vector3 = global_position + Vector3(0.0, recovery_lift, 0.0)
	var target_basis := Basis.looking_at(forward_flat, Vector3.UP)
	global_transform = Transform3D(target_basis, pos)
	velocity = Vector3.ZERO
	current_speed = 0.0
	steer_input_smoothed = 0.0


func get_planar_total_velocity() -> Vector3:
	var forward_dir: Vector3 = -global_transform.basis.z
	forward_dir.y = 0.0
	if forward_dir.length_squared() > 0.0001:
		forward_dir = forward_dir.normalized()
	var total := forward_dir * current_speed + _knockback_velocity
	total.y = 0.0
	return total


func apply_collision_impulse(
	impulse: Vector3,
	yaw_impulse: float,
	impact_speed: float,
	_other: Node3D = null
) -> void:
	## Applies planar arcade momentum transfer and clamped yaw deflection on kart impact.
	var forward_dir: Vector3 = -global_transform.basis.z
	forward_dir.y = 0.0
	if forward_dir.length_squared() < 0.0001:
		forward_dir = Vector3.FORWARD
	else:
		forward_dir = forward_dir.normalized()

	var flat_impulse := Vector3(impulse.x, 0.0, impulse.z)
	var fwd_delta: float = flat_impulse.dot(forward_dir)
	var lateral_impulse: Vector3 = flat_impulse - forward_dir * fwd_delta

	current_speed = clampf(current_speed + fwd_delta * 0.85, -max_reverse_speed, max_forward_speed)
	if impact_speed > 2.5 and fwd_delta < 0.0:
		# Extra mild speed bleed on solid rear/front hits so crashes feel weighty
		current_speed *= lerpf(1.0, 0.84, clampf((impact_speed - 2.5) / 14.0, 0.0, 1.0))

	_knockback_velocity += lateral_impulse + forward_dir * (fwd_delta * 0.15)
	if _knockback_velocity.length() > MAX_KNOCKBACK_SPEED:
		_knockback_velocity = _knockback_velocity.normalized() * MAX_KNOCKBACK_SPEED

	_spin_velocity = clampf(_spin_velocity + yaw_impulse, -MAX_SPIN_VELOCITY, MAX_SPIN_VELOCITY)


func reset_kart() -> void:
	## Smoothly restores the kart to its initial spawn transform and clears motion.
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	current_speed = 0.0
	steer_input_smoothed = 0.0
	_knockback_velocity = Vector3.ZERO
	_spin_velocity = 0.0
	_overturned_timer = 0.0
	_update_visuals(0.0)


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
