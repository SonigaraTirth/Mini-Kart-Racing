extends Node3D
class_name BeachParadiseTrack
## Procedural closed-circuit Beach Paradise track builder.
## Generates a continuous smooth spline road, exact collision mesh,
## alternating arcade barriers, palm trees/markers, starting grid,
## sequential Area3D checkpoints, finish line gantry, and spawn point.

@export_group("Track Geometry")
@export var road_width: float = 14.0
@export var barrier_offset: float = 9.5
@export var barrier_height: float = 2.0
@export var barrier_thickness: float = 0.8
@export var segments_per_span: int = 14
@export var checkpoint_count: int = 6

@export_group("Reusable Props")
@export var palm_tree_scene: PackedScene

# Organized scene references
@onready var _road_root: Node3D = $Road
@onready var _road_collision_root: StaticBody3D = $RoadCollision
@onready var _barriers_root: Node3D = $Barriers
@onready var _decorations_root: Node3D = $Decorations
@onready var _starting_grid_root: Node3D = $StartingGrid
@onready var _checkpoints_root: Node3D = $Checkpoints
@onready var _finish_line_root: Node3D = $FinishLine
@onready var _spawn_points_root: Node3D = $SpawnPoints

var checkpoints: Array[Checkpoint] = []
var finish_line: FinishLine
var player_spawn: Marker3D

# Closed Catmull-Rom control points forming a colorful coastal circuit
# with a start straight, fast right sweep, left bend, challenging S-curve,
# and south hairpin returning to the start/finish line.
var _control_points: Array[Vector3] = [
	Vector3(0.0, 0.0, 12.0),
	Vector3(0.0, 0.0, -42.0),
	Vector3(24.0, 0.0, -76.0),
	Vector3(70.0, 0.0, -74.0),
	Vector3(96.0, 0.0, -40.0),
	Vector3(74.0, 0.0, -10.0),
	Vector3(98.0, 0.0, 28.0),
	Vector3(76.0, 0.0, 68.0),
	Vector3(26.0, 0.0, 74.0),
	Vector3(2.0, 0.0, 46.0),
]

var _samples: Array[Vector3] = []
var _tangents: Array[Vector3] = []


func _ready() -> void:
	_build_spline_samples()
	_build_road_and_collision()
	_build_barriers()
	_build_finish_line_and_grid()
	_build_checkpoints()
	_build_decorations()


func get_spawn_transform() -> Transform3D:
	if player_spawn:
		return player_spawn.global_transform
	return global_transform


func get_ai_waypoints(stride: int = 4) -> Array[Vector3]:
	## Returns evenly spaced centerline waypoints derived directly from the road spline.
	var result: Array[Vector3] = []
	if _samples.is_empty():
		return result
	var step: int = maxi(1, stride)
	for i in range(0, _samples.size(), step):
		result.append(to_global(_samples[i]))
	return result


func get_ai_waypoint_tangents(stride: int = 4) -> Array[Vector3]:
	## Returns forward unit tangents matching get_ai_waypoints(stride).
	var result: Array[Vector3] = []
	if _tangents.is_empty():
		return result
	var step: int = maxi(1, stride)
	for i in range(0, _tangents.size(), step):
		result.append((global_transform.basis * _tangents[i]).normalized())
	return result


func _build_spline_samples() -> void:
	_samples.clear()
	_tangents.clear()
	var n: int = _control_points.size()
	for i in n:
		var p0: Vector3 = _control_points[(i - 1 + n) % n]
		var p1: Vector3 = _control_points[i]
		var p2: Vector3 = _control_points[(i + 1) % n]
		var p3: Vector3 = _control_points[(i + 2) % n]
		for s in segments_per_span:
			var t: float = float(s) / float(segments_per_span)
			_samples.append(_catmull_rom(p0, p1, p2, p3, t))

	var count: int = _samples.size()
	for i in count:
		var prev_p: Vector3 = _samples[(i - 1 + count) % count]
		var next_p: Vector3 = _samples[(i + 1) % count]
		var dir: Vector3 = next_p - prev_p
		dir.y = 0.0
		_tangents.append(dir.normalized())


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _build_road_and_collision() -> void:
	var half_w: float = road_width * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.22, 0.25, 0.30, 1.0)
	road_mat.roughness = 0.88
	st.set_material(road_mat)

	var curb_st := SurfaceTool.new()
	curb_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_mat := StandardMaterial3D.new()
	curb_mat.vertex_color_use_as_albedo = true
	curb_mat.roughness = 0.65
	curb_st.set_material(curb_mat)

	var dash_st := SurfaceTool.new()
	dash_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.98, 0.86, 0.18, 1.0)
	dash_mat.roughness = 0.7
	dash_st.set_material(dash_mat)

	var count: int = _samples.size()
	for i in count:
		var next_i: int = (i + 1) % count
		var p_a: Vector3 = _samples[i]
		var p_b: Vector3 = _samples[next_i]
		var right_a: Vector3 = _tangents[i].cross(Vector3.UP).normalized()
		var right_b: Vector3 = _tangents[next_i].cross(Vector3.UP).normalized()

		# Main road ribbon (top surface at y = 0.0)
		var l_a := p_a - right_a * half_w
		var r_a := p_a + right_a * half_w
		var l_b := p_b - right_b * half_w
		var r_b := p_b + right_b * half_w
		_add_quad(st, l_a, r_a, r_b, l_b)

		# Alternating red/white rumble curbs on left and right edges
		var curb_w: float = 0.9
		var curb_color := Color(0.92, 0.22, 0.18, 1.0) if (i / 2) % 2 == 0 else Color(0.97, 0.97, 0.97, 1.0)
		var y_curb := Vector3(0.0, 0.02, 0.0)
		_add_colored_quad(curb_st, l_a - right_a * curb_w + y_curb, l_a + y_curb, l_b + y_curb, l_b - right_b * curb_w + y_curb, curb_color)
		_add_colored_quad(curb_st, r_a + y_curb, r_a + right_a * curb_w + y_curb, r_b + right_b * curb_w + y_curb, r_b + y_curb, curb_color)

		# Center dashed racing stripe
		if i % 3 < 2:
			var y_dash := Vector3(0.0, 0.015, 0.0)
			var dw: float = 0.18
			_add_quad(dash_st, p_a - right_a * dw + y_dash, p_a + right_a * dw + y_dash, p_b + right_b * dw + y_dash, p_b - right_b * dw + y_dash)

	st.generate_normals()
	var road_mesh: ArrayMesh = st.commit()
	var road_instance := MeshInstance3D.new()
	road_instance.name = "RoadSurface"
	road_instance.mesh = road_mesh
	_road_root.add_child(road_instance)

	curb_st.generate_normals()
	var curb_instance := MeshInstance3D.new()
	curb_instance.name = "Curbs"
	curb_instance.mesh = curb_st.commit()
	_road_root.add_child(curb_instance)

	dash_st.generate_normals()
	var dash_instance := MeshInstance3D.new()
	dash_instance.name = "CenterDashes"
	dash_instance.mesh = dash_st.commit()
	_road_root.add_child(dash_instance)

	# Exact collision matching the procedural road mesh
	var col_shape := CollisionShape3D.new()
	col_shape.name = "RoadSurfaceCollision"
	var concave := road_mesh.create_trimesh_shape()
	concave.backface_collision = true
	col_shape.shape = concave
	_road_collision_root.add_child(col_shape)


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# Counter-clockwise winding for upward (+Y) normal in Godot
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.add_vertex(d)
	st.add_vertex(c)
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


func _add_colored_quad(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	color: Color
) -> void:
	st.set_color(color)
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.set_color(color)
	st.add_vertex(d)
	st.set_color(color)
	st.add_vertex(c)
	st.set_color(color)
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.set_color(color)
	st.add_vertex(c)
	st.set_color(color)
	st.add_vertex(b)


func _build_barriers() -> void:
	var mat_coral := StandardMaterial3D.new()
	mat_coral.albedo_color = Color(0.96, 0.36, 0.22, 1.0)
	mat_coral.roughness = 0.52

	var mat_white := StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.96, 0.97, 0.99, 1.0)
	mat_white.roughness = 0.52

	var count: int = _samples.size()
	var step: int = 2
	for i in range(0, count, step):
		var next_i: int = (i + step) % count
		var p_a: Vector3 = _samples[i]
		var p_b: Vector3 = _samples[next_i]
		var right_a: Vector3 = _tangents[i].cross(Vector3.UP).normalized()
		var right_b: Vector3 = _tangents[next_i].cross(Vector3.UP).normalized()
		var mat: StandardMaterial3D = mat_coral if (i / step) % 2 == 0 else mat_white

		_spawn_barrier_segment(p_a - right_a * barrier_offset, p_b - right_b * barrier_offset, mat, "LeftBarrier_%d" % i)
		_spawn_barrier_segment(p_a + right_a * barrier_offset, p_b + right_b * barrier_offset, mat, "RightBarrier_%d" % i)


func _spawn_barrier_segment(a: Vector3, b: Vector3, mat: StandardMaterial3D, node_name: String) -> void:
	var delta_v: Vector3 = b - a
	var seg_len: float = delta_v.length() + 0.35
	var center: Vector3 = (a + b) * 0.5 + Vector3(0.0, barrier_height * 0.5, 0.0)
	var forward_dir: Vector3 = delta_v.normalized()

	var body := StaticBody3D.new()
	body.name = node_name
	var basis := Basis.looking_at(forward_dir, Vector3.UP)
	body.transform = Transform3D(basis, center)

	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(barrier_thickness, barrier_height, seg_len)
	shape_node.shape = box
	body.add_child(shape_node)

	var mesh_node := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(barrier_thickness, barrier_height, seg_len)
	box_mesh.material = mat
	mesh_node.mesh = box_mesh
	body.add_child(mesh_node)

	_barriers_root.add_child(body)


func _build_finish_line_and_grid() -> void:
	var finish_idx: int = 0
	var finish_pos: Vector3 = _samples[finish_idx]
	var finish_dir: Vector3 = _tangents[finish_idx]
	var finish_basis := Basis.looking_at(finish_dir, Vector3.UP)

	# FinishLine Area3D trigger
	finish_line = FinishLine.new()
	finish_line.name = "FinishLineTrigger"
	finish_line.transform = Transform3D(finish_basis, finish_pos + Vector3(0.0, 2.0, 0.0))

	var trigger_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(road_width + 3.0, 4.5, 2.2)
	trigger_shape.shape = box
	finish_line.add_child(trigger_shape)
	_finish_line_root.add_child(finish_line)

	# Checkered finish strip on road surface
	var checker_root := Node3D.new()
	checker_root.name = "CheckeredStrip"
	checker_root.transform = Transform3D(finish_basis, finish_pos + Vector3(0.0, 0.025, 0.0))
	var cols: int = 10
	var cell_w: float = road_width / float(cols)
	var mat_black := StandardMaterial3D.new()
	mat_black.albedo_color = Color(0.08, 0.09, 0.11, 1.0)
	var mat_white := StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.98, 0.98, 0.98, 1.0)

	for r in 2:
		for c in cols:
			var tile := MeshInstance3D.new()
			var m := BoxMesh.new()
			m.size = Vector3(cell_w, 0.02, 0.9)
			m.material = mat_black if (r + c) % 2 == 0 else mat_white
			tile.mesh = m
			var x_pos: float = -road_width * 0.5 + (float(c) + 0.5) * cell_w
			var z_pos: float = (float(r) - 0.5) * 0.9
			tile.position = Vector3(x_pos, 0.0, z_pos)
			checker_root.add_child(tile)
	_finish_line_root.add_child(checker_root)

	# Tropical Start/Finish gantry arch
	var arch := Node3D.new()
	arch.name = "StartFinishArch"
	arch.transform = Transform3D(finish_basis, finish_pos)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.98, 0.96, 0.9, 1.0)
	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.08, 0.68, 0.88, 1.0)
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.9, 6.2, 0.9)
		pm.material = post_mat
		post.mesh = pm
		post.position = Vector3(side * (road_width * 0.5 + 1.4), 3.1, 0.0)
		arch.add_child(post)
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(road_width + 4.0, 1.35, 1.1)
	bm.material = banner_mat
	beam.mesh = bm
	beam.position = Vector3(0.0, 6.1, 0.0)
	arch.add_child(beam)
	_finish_line_root.add_child(arch)

	# Starting grid slot & PlayerSpawn marker behind the finish line
	var spawn_idx: int = (_samples.size() - 3) % _samples.size()
	var spawn_pos: Vector3 = _samples[spawn_idx]
	var spawn_dir: Vector3 = _tangents[spawn_idx]
	var spawn_basis := Basis.looking_at(spawn_dir, Vector3.UP)

	var grid_pad := MeshInstance3D.new()
	grid_pad.name = "StartSlot1"
	var gpm := BoxMesh.new()
	gpm.size = Vector3(2.8, 0.02, 3.8)
	var gpm_mat := StandardMaterial3D.new()
	gpm_mat.albedo_color = Color(0.98, 0.82, 0.16, 1.0)
	gpm.material = gpm_mat
	grid_pad.mesh = gpm
	grid_pad.transform = Transform3D(spawn_basis, spawn_pos + Vector3(0.0, 0.02, 0.0))
	_starting_grid_root.add_child(grid_pad)

	player_spawn = Marker3D.new()
	player_spawn.name = "PlayerSpawn"
	player_spawn.transform = Transform3D(spawn_basis, spawn_pos + Vector3(0.0, 0.08, 0.0))
	_spawn_points_root.add_child(player_spawn)


func _build_checkpoints() -> void:
	checkpoints.clear()
	var count: int = _samples.size()
	var gate_mat := StandardMaterial3D.new()
	gate_mat.albedo_color = Color(0.14, 0.86, 0.92, 0.55)
	gate_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gate_mat.roughness = 0.2

	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.98, 0.78, 0.1, 1.0)
	pylon_mat.roughness = 0.4

	for cp_i in checkpoint_count:
		# Evenly distribute checkpoints strictly after index 0 and before wrap
		var frac: float = float(cp_i + 1) / float(checkpoint_count + 1)
		var sample_idx: int = int(round(frac * float(count - 1)))
		sample_idx = clampi(sample_idx, 1, count - 2)
		var pos: Vector3 = _samples[sample_idx]
		var dir: Vector3 = _tangents[sample_idx]
		var basis := Basis.looking_at(dir, Vector3.UP)

		var cp := Checkpoint.new()
		cp.name = "Checkpoint_%02d" % cp_i
		cp.checkpoint_index = cp_i
		cp.transform = Transform3D(basis, pos + Vector3(0.0, 2.0, 0.0))

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(road_width + 4.0, 4.5, 2.6)
		col.shape = box
		cp.add_child(col)

		# Subtle visual beacon pylons on both sides of the gate
		for side in [-1.0, 1.0]:
			var pylon := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.35
			pm.bottom_radius = 0.55
			pm.height = 3.2
			pm.material = pylon_mat
			pylon.mesh = pm
			pylon.position = Vector3(side * (road_width * 0.5 + 1.5), -0.4, 0.0)
			cp.add_child(pylon)

		# Lightweight overhead translucent bar indicating a checkpoint gate
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(road_width + 2.8, 0.35, 0.35)
		bm.material = gate_mat
		bar.mesh = bm
		bar.position = Vector3(0.0, 1.6, 0.0)
		cp.add_child(bar)

		_checkpoints_root.add_child(cp)
		checkpoints.append(cp)


func _build_decorations() -> void:
	if not palm_tree_scene:
		return
	var count: int = _samples.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42026

	for i in range(0, count, 7):
		var pos: Vector3 = _samples[i]
		var right: Vector3 = _tangents[i].cross(Vector3.UP).normalized()
		for side in [-1.0, 1.0]:
			if rng.randf() < 0.38:
				continue
			var dist: float = barrier_offset + rng.randf_range(4.5, 11.0)
			var tree_pos: Vector3 = pos + right * (side * dist)
			if _is_too_close_to_track(tree_pos, barrier_offset + 2.8):
				continue
			var tree := palm_tree_scene.instantiate() as Node3D
			tree.name = "Palm_%d_%s" % [i, "R" if side > 0.0 else "L"]
			tree.position = tree_pos
			tree.rotation.y = rng.randf_range(0.0, TAU)
			var sc: float = rng.randf_range(0.85, 1.25)
			tree.scale = Vector3(sc, sc, sc)
			_decorations_root.add_child(tree)


func _is_too_close_to_track(point: Vector3, min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	for p in _samples:
		if point.distance_squared_to(p) < min_sq:
			return true
	return false
