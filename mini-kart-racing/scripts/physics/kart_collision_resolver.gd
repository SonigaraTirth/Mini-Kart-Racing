extends Node
class_name KartCollisionResolver
## Lightweight planar arcade kart-to-kart collision resolver for 4-8+ racers.
## Works identically for Player vs AI, AI vs AI, and future Player vs Player.
## Zero per-frame physics raycasts/queries: uses exact 2-sphere planar footprints
## matching the 1.65m x 2.5m kart BoxShape3D for O(N^2) mobile performance.

signal kart_collided(
	kart_a: Node3D,
	kart_b: Node3D,
	impact_speed: float,
	severity: String,
	contact_point: Vector3
)

@export_group("Footprint")
## Radius of front and rear planar collision spheres (just outside 1.65m kart width).
@export var sphere_radius: float = 0.88
## Distance from kart center to front/rear sphere centers (just outside 2.5m kart length).
@export var sphere_axial_offset: float = 0.58

@export_group("Impulse Tuning")
## Arcade restitution: low enough to prevent unrealistic bouncing/launching.
@export_range(0.0, 0.7, 0.02) var restitution: float = 0.28
## Minimum extra side separation nudge speed on lateral rubbing (m/s).
@export var min_side_push_speed: float = 1.6
## Maximum single-tick positional separation per kart (prevents barrier tunneling).
@export var max_separation_per_tick: float = 0.30
## Yaw deflection scaling from off-center contact lever arm.
@export var yaw_impulse_scale: float = 0.085
## Minimum impact speed (m/s) that triggers feedback signals.
@export var feedback_min_speed: float = 1.2
## Impact speed (m/s) threshold separating LIGHT and HEAVY feedback.
@export var heavy_impact_threshold: float = 6.0
## Minimum seconds between duplicate feedback signals for the same kart pair.
@export var feedback_cooldown: float = 0.14
## When false, collision resolution pauses (e.g., during countdown/reset).
@export var enabled: bool = true

var _racers: Array[Node3D] = []
var _pair_cooldowns: Dictionary = {} # String key -> remaining seconds
var _total_collisions: int = 0


func _ready() -> void:
	# Run just before CharacterBody3D.move_and_slide() so we measure true pre-impact velocity
	# and transfer arcade momentum before Jolt's box stop zeroes closing speed.
	process_physics_priority = -10


func set_racers(racers: Array[Node3D]) -> void:
	_racers.clear()
	_pair_cooldowns.clear()
	for r in racers:
		if r and not _racers.has(r):
			_racers.append(r)


func reset_state() -> void:
	_pair_cooldowns.clear()
	_total_collisions = 0


func get_total_collisions() -> int:
	return _total_collisions


func _physics_process(delta: float) -> void:
	if not enabled or _racers.size() < 2:
		return

	# Tick feedback cooldowns
	if not _pair_cooldowns.is_empty():
		var expired: Array[String] = []
		for k in _pair_cooldowns:
			var t: float = float(_pair_cooldowns[k]) - delta
			if t <= 0.0:
				expired.append(k)
			else:
				_pair_cooldowns[k] = t
		for k in expired:
			_pair_cooldowns.erase(k)

	var count: int = _racers.size()
	for i in count:
		var a: Node3D = _racers[i]
		if not is_instance_valid(a):
			continue
		for j in range(i + 1, count):
			var b: Node3D = _racers[j]
			if not is_instance_valid(b):
				continue
			_resolve_pair(a, b)


func _resolve_pair(a: Node3D, b: Node3D) -> void:
	# Quick broadphase reject on center distance (max reach = 2*(offset + radius) + margin)
	var max_reach: float = 2.0 * (sphere_axial_offset + sphere_radius) + 0.15
	var center_dx: float = b.global_position.x - a.global_position.x
	var center_dz: float = b.global_position.z - a.global_position.z
	if (center_dx * center_dx + center_dz * center_dz) > (max_reach * max_reach):
		return

	# Ignore pairs separated vertically (e.g. kill-plane reset)
	if absf(b.global_position.y - a.global_position.y) > 1.4:
		return

	var fwd_a: Vector3 = _get_flat_forward(a)
	var fwd_b: Vector3 = _get_flat_forward(b)
	var min_dist: float = sphere_radius * 2.0
	var min_dist_sq: float = min_dist * min_dist

	var deepest_pen: float = 0.0
	var best_normal := Vector3.RIGHT
	var best_contact := (a.global_position + b.global_position) * 0.5

	# Check 2x2 planar bumper spheres (front/rear of A vs front/rear of B)
	for sa in [-1.0, 1.0]:
		var pa: Vector3 = a.global_position + fwd_a * (sa * sphere_axial_offset)
		pa.y = 0.0
		for sb in [-1.0, 1.0]:
			var pb: Vector3 = b.global_position + fwd_b * (sb * sphere_axial_offset)
			pb.y = 0.0
			var diff: Vector3 = pb - pa
			var d_sq: float = diff.length_squared()
			if d_sq < min_dist_sq:
				var d: float = sqrt(d_sq)
				var pen: float = min_dist - d
				if pen > deepest_pen:
					deepest_pen = pen
					if d > 0.0001:
						best_normal = diff / d
					else:
						var cd := Vector3(center_dx, 0.0, center_dz)
						best_normal = cd.normalized() if cd.length_squared() > 0.0001 else Vector3.RIGHT
					best_contact = (pa + pb) * 0.5

	if deepest_pen <= 0.0:
		return

	# 1. Symmetric planar separation (prevents overlap without vertical launch or teleport)
	var sep_each: float = minf(deepest_pen * 0.52, max_separation_per_tick)
	a.global_position.x -= best_normal.x * sep_each
	a.global_position.z -= best_normal.z * sep_each
	b.global_position.x += best_normal.x * sep_each
	b.global_position.z += best_normal.z * sep_each

	# 2. Compute planar relative velocity along contact normal (pointing A -> B)
	var vel_a: Vector3 = _get_planar_velocity(a)
	var vel_b: Vector3 = _get_planar_velocity(b)
	var rel_vel: Vector3 = vel_b - vel_a
	var vel_along_normal: float = rel_vel.dot(best_normal)

	var impact_speed: float = 0.0
	var impulse_vec := Vector3.ZERO

	if vel_along_normal < 0.0:
		impact_speed = -vel_along_normal
		# Equal-mass arcade elastic-inelastic impulse
		var j: float = -(1.0 + restitution) * vel_along_normal * 0.5
		# Ensure side-to-side rubbing gently pushes both karts apart
		var side_align: float = 1.0 - maxf(absf(best_normal.dot(fwd_a)), absf(best_normal.dot(fwd_b)))
		if side_align > 0.45 and j < min_side_push_speed * 0.5:
			j = maxf(j, min_side_push_speed * 0.5)
		impulse_vec = best_normal * j
	elif deepest_pen > 0.04:
		# Soft separation impulse if overlapping even while moving slightly apart
		impulse_vec = best_normal * min_side_push_speed * 0.45
		impact_speed = min_side_push_speed * 0.5
	else:
		return

	# 3. Compute rotational yaw deflection from contact lever arm (clamped, no spinning out)
	var arm_a: Vector3 = best_contact - Vector3(a.global_position.x, 0.0, a.global_position.z)
	var arm_b: Vector3 = best_contact - Vector3(b.global_position.x, 0.0, b.global_position.z)
	# Impulse on A is -impulse_vec; impulse on B is +impulse_vec
	var torque_a: float = arm_a.cross(-impulse_vec).y * yaw_impulse_scale
	var torque_b: float = arm_b.cross(impulse_vec).y * yaw_impulse_scale

	_apply_impulse_to_kart(a, -impulse_vec, torque_a, impact_speed, b)
	_apply_impulse_to_kart(b, impulse_vec, torque_b, impact_speed, a)

	# 4. Throttled collision feedback signal (for camera shake, audio, VFX hooks)
	if impact_speed >= feedback_min_speed:
		var id_a: int = a.get_instance_id()
		var id_b: int = b.get_instance_id()
		var pair_key: String = "%d_%d" % [mini(id_a, id_b), maxi(id_a, id_b)]
		if not _pair_cooldowns.has(pair_key):
			_pair_cooldowns[pair_key] = feedback_cooldown
			_total_collisions += 1
			var severity: String = "HEAVY" if impact_speed >= heavy_impact_threshold else "LIGHT"
			kart_collided.emit(a, b, impact_speed, severity, Vector3(best_contact.x, a.global_position.y + 0.55, best_contact.z))


func _get_flat_forward(kart: Node3D) -> Vector3:
	var fwd: Vector3 = -kart.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		return Vector3.FORWARD
	return fwd.normalized()


func _get_planar_velocity(kart: Node3D) -> Vector3:
	if kart.has_method("get_planar_total_velocity"):
		return kart.get_planar_total_velocity() as Vector3
	var v := Vector3.ZERO
	if kart is CharacterBody3D:
		v = (kart as CharacterBody3D).velocity
	v.y = 0.0
	return v


func _apply_impulse_to_kart(
	kart: Node3D,
	impulse: Vector3,
	yaw_impulse: float,
	impact_speed: float,
	other: Node3D
) -> void:
	if kart.has_method("apply_collision_impulse"):
		kart.apply_collision_impulse(impulse, yaw_impulse, impact_speed, other)
