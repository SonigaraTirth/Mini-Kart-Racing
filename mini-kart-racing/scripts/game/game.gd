extends Node3D
## Coordinates the active track, kart spawn, chase camera, race manager, and HUD.

@export var ai_kart_scene: PackedScene
## Optional AI telemetry overlay (disabled by default; toggle with F3 during desktop testing).
@export var debug_ai_overlay: bool = false

@onready var _track: BeachParadiseTrack = $BeachParadise
@onready var _kart: KartController = $Kart
@onready var _ai_root: Node3D = $AIOpponents
@onready var _camera: ChaseCamera = $ChaseCamera
@onready var _race_manager: RaceManager = $RaceManager
@onready var _hud: RaceHUD = $RaceHUD
@onready var _touch_controls: TouchControls = $TouchControls

const AI_FALLBACK_COLORS: Array[String] = [
	"#ff7f11", # Tangerine
	"#f9c80e", # Sunny Yellow
	"#9b59b6", # Berry Purple
]

var _race_counted_completed: bool = false
var _ai_karts: Array[AIKartController] = []
var _ai_color_map: Dictionary = {}
var _ai_debug_layer: CanvasLayer = null
var _ai_debug_label: Label = null
var _ai_debug_refresh_timer: float = 0.0
var _collision_resolver: KartCollisionResolver = null
var _impact_flash: MeshInstance3D = null
var _impact_flash_timer: float = 0.0


func _ready() -> void:
	# Apply saved customization, sensitivity, and graphics settings.
	GameData.apply_kart_color(_kart)
	GameData.apply_graphics_to_scene(self)
	_apply_control_sensitivity()

	var mode: GameData.GameMode = GameData.current_mode
	_race_manager.practice_mode = (mode == GameData.GameMode.OFFLINE_PRACTICE)

	# Place the player kart cleanly at the track's starting grid marker.
	var spawn_transform: Transform3D = _track.get_spawn_transform()
	_kart.handle_reset_input = false
	if mode == GameData.GameMode.QUICK_RACE:
		# Player holds P1 (front-left); 3 AI occupy P2-P4 with safe 4.8m spacing.
		var left_offset: Vector3 = -spawn_transform.basis.x * 2.4
		var fwd_offset: Vector3 = -spawn_transform.basis.z * 3.6
		var player_t := Transform3D(spawn_transform.basis, spawn_transform.origin + left_offset + fwd_offset)
		_kart.set_spawn_transform(player_t)
		_spawn_quick_race_ai(spawn_transform)
	else:
		_kart.set_spawn_transform(spawn_transform)
	_camera.snap_to_target()

	# Wire UI signals before initializing the race manager so initial emissions show immediately.
	_hud.bind_race_manager(_race_manager)
	if not _hud.restart_requested.is_connected(_restart_race):
		_hud.restart_requested.connect(_restart_race)
	if not _hud.menu_requested.is_connected(_on_menu_requested):
		_hud.menu_requested.connect(_on_menu_requested)
	if not _race_manager.race_started.is_connected(_on_race_started):
		_race_manager.race_started.connect(_on_race_started)
	if not _race_manager.race_finished.is_connected(_on_race_finished):
		_race_manager.race_finished.connect(_on_race_finished)
	if not _race_manager.race_restarted.is_connected(_on_race_restarted):
		_race_manager.race_restarted.connect(_on_race_restarted)
	if not _race_manager.lap_completed.is_connected(_on_lap_completed):
		_race_manager.lap_completed.connect(_on_lap_completed)

	_race_counted_completed = false
	if not _race_manager.practice_mode:
		GameData.record_race_started()
	_hud.set_ai_colors(_ai_color_map)
	_race_manager.set_player_display_name(GameData.player_name)
	_race_manager.setup(_kart, _track.checkpoints, _track.finish_line)
	_race_manager.register_ai_karts(_ai_karts)


func _spawn_quick_race_ai(base_spawn: Transform3D) -> void:
	if not ai_kart_scene or not _ai_root:
		return
	var waypoints: Array[Vector3] = _track.get_ai_waypoints(4)
	var player_hex: String = GameData.selected_color_hex.to_lower()
	var used_colors: Array[String] = [player_hex]

	# Apply player-selected AI difficulty from GameData to all three opponents
	var selected_diff: AIKartController.Difficulty = GameData.ai_difficulty as AIKartController.Difficulty

	# Configurable staggered starting grid: P1=Player, P2=Speedy, P3=Turbo, P4=Nitro
	var grid_configs: Array[Dictionary] = [
		{
			"name": "Speedy",
			"difficulty": selected_diff,
			"preferred_color": "#eb2424", # Red (falls back if player chose Red)
			"right": 2.4,
			"forward": 3.6,
			"lane": 2.2,
		},
		{
			"name": "Turbo",
			"difficulty": selected_diff,
			"preferred_color": "#1e90ff", # Blue
			"right": -2.4,
			"forward": -1.2,
			"lane": -1.0,
		},
		{
			"name": "Nitro",
			"difficulty": selected_diff,
			"preferred_color": "#2ecc71", # Green
			"right": 2.4,
			"forward": -1.2,
			"lane": 2.2,
		},
	]

	var right_vec: Vector3 = base_spawn.basis.x
	var forward_vec: Vector3 = -base_spawn.basis.z
	for i in grid_configs.size():
		var cfg: Dictionary = grid_configs[i]
		var ai := ai_kart_scene.instantiate() as AIKartController
		ai.name = "AIKart_%s" % str(cfg["name"])
		ai.racer_name = str(cfg["name"])
		ai.difficulty = cfg["difficulty"] as AIKartController.Difficulty
		ai.set_base_lane_offset(float(cfg["lane"]))
		ai.controls_enabled = false
		_ai_root.add_child(ai)

		var color_hex: String = str(cfg["preferred_color"]).to_lower()
		if used_colors.has(color_hex):
			for fb in AI_FALLBACK_COLORS:
				if not used_colors.has(fb.to_lower()):
					color_hex = fb.to_lower()
					break
		used_colors.append(color_hex)

		var pos: Vector3 = base_spawn.origin + right_vec * float(cfg["right"]) + forward_vec * float(cfg["forward"])
		ai.set_spawn_transform(Transform3D(base_spawn.basis, pos))
		ai.set_waypoints(waypoints, 1)
		var ai_col := Color.from_string(color_hex, Color.CYAN)
		GameData.apply_kart_color(ai, ai_col)
		_ai_color_map[ai.racer_name] = ai_col.lightened(0.28)
		_ai_karts.append(ai)

	# Wire cached racer awareness list (player + sibling AI) on each AI kart.
	var all_racers: Array[Node3D] = [_kart]
	for ai in _ai_karts:
		all_racers.append(ai)
	for ai in _ai_karts:
		ai.set_nearby_racers(all_racers)

	# Create lightweight planar kart-to-kart collision resolver (Player vs AI, AI vs AI, future PvP).
	if not _collision_resolver:
		_collision_resolver = KartCollisionResolver.new()
		_collision_resolver.name = "KartCollisionResolver"
		add_child(_collision_resolver)
		if not _collision_resolver.kart_collided.is_connected(_on_kart_collided):
			_collision_resolver.kart_collided.connect(_on_kart_collided)
	_collision_resolver.set_racers(all_racers)

	if debug_ai_overlay:
		_ensure_ai_debug_overlay()
		_set_ai_debug_overlay_visible(true)


func _on_race_started() -> void:
	for ai in _ai_karts:
		ai.controls_enabled = true


func _apply_control_sensitivity() -> void:
	var sens: float = GameData.control_sensitivity
	_kart.max_turn_rate = 2.4 * sens
	_kart.steer_response = 10.0 * sens


func _on_lap_completed(lap_time: float) -> void:
	if not _race_manager.practice_mode:
		GameData.record_lap_time(lap_time)


func _on_race_finished(total_time: float, _completed_laps: int) -> void:
	_touch_controls.set_controls_visible(false)
	# Only stop AI opponents that have already finished their own 3 laps;
	# unfinished AI continue racing until they cross the finish line validly.
	for ai in _ai_karts:
		var prog := _race_manager.get_ai_progress(ai)
		if prog and prog.finished:
			ai.controls_enabled = false
	if not _race_manager.practice_mode and not _race_counted_completed:
		_race_counted_completed = true
		GameData.record_race_completed(total_time, GameData.current_mode)


func _on_race_restarted() -> void:
	var was_completed: bool = _race_counted_completed
	_race_counted_completed = false
	_touch_controls.set_controls_visible(true)
	# Reset existing AI karts cleanly without spawning duplicates.
	for ai in _ai_karts:
		ai.reset_kart()
		ai.controls_enabled = false
		if ai.waypoints.size() > 1:
			ai.current_waypoint_index = 1
	if _collision_resolver:
		_collision_resolver.reset_state()
	# Only start a new total_races entry when restarting AFTER a completed race.
	# Mid-race restarts keep total_races unchanged so completed_races never exceeds total_races.
	if not _race_manager.practice_mode and was_completed:
		GameData.record_race_started()


func _on_menu_requested() -> void:
	_touch_controls.release_all()
	get_tree().change_scene_to_file(GameData.MAIN_MENU_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_kart"):
		_restart_race()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		set_ai_debug_overlay(not debug_ai_overlay)


func set_ai_debug_overlay(enabled: bool) -> void:
	debug_ai_overlay = enabled
	if enabled and not _ai_karts.is_empty():
		_ensure_ai_debug_overlay()
	_set_ai_debug_overlay_visible(enabled)


func _ensure_ai_debug_overlay() -> void:
	if _ai_debug_layer:
		return
	_ai_debug_layer = CanvasLayer.new()
	_ai_debug_layer.name = "AIDebugOverlay"
	_ai_debug_layer.layer = 15

	var panel := PanelContainer.new()
	panel.position = Vector2(44.0, 308.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.14, 0.78)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	_ai_debug_label = Label.new()
	_ai_debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ai_debug_label.add_theme_font_size_override("font_size", 12)
	_ai_debug_label.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0, 1.0))
	panel.add_child(_ai_debug_label)
	_ai_debug_layer.add_child(panel)
	add_child(_ai_debug_layer)


func _set_ai_debug_overlay_visible(is_vis: bool) -> void:
	if _ai_debug_layer:
		_ai_debug_layer.visible = is_vis


func _on_kart_collided(
	kart_a: Node3D,
	kart_b: Node3D,
	_impact_speed: float,
	severity: String,
	contact_point: Vector3
) -> void:
	var involves_player: bool = (kart_a == _kart or kart_b == _kart)
	if involves_player and _camera:
		_camera.add_shake(0.24 if severity == "HEAVY" else 0.08)
	_show_impact_flash(contact_point, severity)


func _show_impact_flash(pos: Vector3, severity: String) -> void:
	if not _impact_flash:
		_impact_flash = MeshInstance3D.new()
		_impact_flash.name = "ImpactFlash"
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.88, 0.35, 0.85)
		sm.material = mat
		_impact_flash.mesh = sm
		add_child(_impact_flash)
	_impact_flash.global_position = pos
	var s: float = 1.35 if severity == "HEAVY" else 0.85
	_impact_flash.scale = Vector3(s, s, s)
	_impact_flash.visible = true
	_impact_flash_timer = 0.12


func _process(delta: float) -> void:
	if _impact_flash_timer > 0.0:
		_impact_flash_timer -= delta
		if _impact_flash_timer <= 0.0 and _impact_flash:
			_impact_flash.visible = false
	if not debug_ai_overlay or not _ai_debug_label or _ai_karts.is_empty():
		return
	_ai_debug_refresh_timer -= delta
	if _ai_debug_refresh_timer > 0.0:
		return
	_ai_debug_refresh_timer = 0.15
	var lines: PackedStringArray = ["AI DEBUG TELEMETRY (F3)"]
	for ai in _ai_karts:
		var info: Dictionary = ai.get_debug_info()
		lines.append(
			"%s | %s | WP %d/%d | %.1f/%.1f m/s | L %+.2f | N:%d | C:%.2f | REC:%s(%d)"
			% [
				str(info["name"]),
				str(info["state"]),
				int(info["waypoint"]),
				int(info["waypoint_count"]),
				float(info["current_speed"]),
				float(info["target_speed"]),
				float(info["lane_offset"]),
				int(info["nearby_count"]),
				float(info["corner_severity"]),
				("Y" if bool(info["recovering"]) else "N"),
				int(info["recovery_count"]),
			]
		)
	_ai_debug_label.text = "\n".join(lines)


func _restart_race() -> void:
	_race_manager.restart_race()
	_camera.snap_to_target()
