extends Camera3D
class_name ChaseCamera
## Smooth third-person chase camera with ground/obstacle clearance protection.

@export_group("Target")
@export var target_path: NodePath

@export_group("Framing")
@export var follow_distance: float = 6.5
@export var follow_height: float = 2.8
@export var look_at_height: float = 1.0
@export var look_ahead_distance: float = 1.5

@export_group("Smoothing")
@export var position_smoothing: float = 8.0
@export var rotation_smoothing: float = 6.5

@export_group("Collision Safety")
@export var min_ground_clearance: float = 0.9
@export var collision_margin: float = 0.35

var _target: Node3D
var _exclude_rids: Array[RID] = []
var _current_yaw: float = 0.0
var _initialized: bool = false
var _shake_trauma: float = 0.0
var _shake_time: float = 0.0


func add_shake(intensity: float) -> void:
	## Adds a subtle, clamped camera shake for strong kart-to-kart impacts.
	_shake_trauma = clampf(_shake_trauma + intensity, 0.0, 0.45)


func _ready() -> void:
	_resolve_target()
	if _target:
		snap_to_target()


func _resolve_target() -> void:
	_exclude_rids.clear()
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
		if _target is CollisionObject3D:
			_exclude_rids.append((_target as CollisionObject3D).get_rid())


func snap_to_target() -> void:
	if not _target:
		return
	_current_yaw = _get_target_yaw()
	global_position = _compute_desired_position(_current_yaw)
	look_at(_compute_look_target(), Vector3.UP)
	_initialized = true


func _physics_process(delta: float) -> void:
	if not _target:
		_resolve_target()
		if not _target:
			return
	if not _initialized:
		snap_to_target()
		return

	var target_yaw: float = _get_target_yaw()
	var rot_weight: float = 1.0 - exp(-rotation_smoothing * delta)
	_current_yaw = lerp_angle(_current_yaw, target_yaw, rot_weight)

	var desired_pos: Vector3 = _compute_desired_position(_current_yaw)
	desired_pos = _apply_ground_and_wall_safety(desired_pos)

	var pos_weight: float = 1.0 - exp(-position_smoothing * delta)
	global_position = global_position.lerp(desired_pos, pos_weight)

	# Keep minimum clearance even mid-interpolation
	if global_position.y < min_ground_clearance:
		global_position.y = min_ground_clearance

	var look_target: Vector3 = _compute_look_target()
	if _shake_trauma > 0.002:
		_shake_time += delta * 42.0
		var mag: float = _shake_trauma * _shake_trauma * 0.65
		global_position += Vector3(sin(_shake_time * 1.7) * mag, cos(_shake_time * 2.3) * mag * 0.55, 0.0)
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 1.8)
	look_at(look_target, Vector3.UP)


func _get_target_yaw() -> float:
	var forward: Vector3 = -_target.global_transform.basis.z
	return atan2(-forward.x, -forward.z)


func _compute_desired_position(yaw: float) -> Vector3:
	var back_dir := Vector3(sin(yaw), 0.0, cos(yaw))
	return _target.global_position + back_dir * follow_distance + Vector3.UP * follow_height


func _compute_look_target() -> Vector3:
	var forward: Vector3 = -_target.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.0001:
		forward = forward.normalized()
	return _target.global_position + Vector3.UP * look_at_height + forward * look_ahead_distance


func _apply_ground_and_wall_safety(desired_pos: Vector3) -> Vector3:
	var safe_pos: Vector3 = desired_pos
	var space_state := get_world_3d().direct_space_state
	if not space_state:
		safe_pos.y = maxf(safe_pos.y, min_ground_clearance)
		return safe_pos

	# Prevent camera from clipping behind arena walls relative to the kart pivot
	var pivot: Vector3 = _target.global_position + Vector3.UP * look_at_height
	var wall_query := PhysicsRayQueryParameters3D.create(pivot, safe_pos)
	wall_query.exclude = _exclude_rids
	var wall_hit: Dictionary = space_state.intersect_ray(wall_query)
	if not wall_hit.is_empty():
		var hit_pos: Vector3 = wall_hit["position"]
		var hit_normal: Vector3 = wall_hit["normal"]
		safe_pos = hit_pos + hit_normal * collision_margin

	# Prevent camera from going under the floor surface
	var ground_from: Vector3 = safe_pos + Vector3.UP * 2.0
	var ground_to: Vector3 = Vector3(safe_pos.x, safe_pos.y - 3.0, safe_pos.z)
	var ground_query := PhysicsRayQueryParameters3D.create(ground_from, ground_to)
	ground_query.exclude = _exclude_rids
	var ground_hit: Dictionary = space_state.intersect_ray(ground_query)
	if not ground_hit.is_empty():
		var floor_y: float = (ground_hit["position"] as Vector3).y
		safe_pos.y = maxf(safe_pos.y, floor_y + min_ground_clearance)
	else:
		safe_pos.y = maxf(safe_pos.y, min_ground_clearance)

	return safe_pos
