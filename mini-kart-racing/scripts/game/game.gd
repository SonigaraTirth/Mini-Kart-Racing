extends Node3D
## Coordinates the active track, kart spawn, chase camera, race manager, and HUD.

@onready var _track: BeachParadiseTrack = $BeachParadise
@onready var _kart: KartController = $Kart
@onready var _camera: ChaseCamera = $ChaseCamera
@onready var _race_manager: RaceManager = $RaceManager
@onready var _hud: RaceHUD = $RaceHUD
@onready var _touch_controls: TouchControls = $TouchControls


var _race_counted_completed: bool = false


func _ready() -> void:
	# Apply saved customization, sensitivity, and graphics settings.
	GameData.apply_kart_color(_kart)
	GameData.apply_graphics_to_scene(self)
	_apply_control_sensitivity()

	var mode: GameData.GameMode = GameData.current_mode
	_race_manager.practice_mode = (mode == GameData.GameMode.OFFLINE_PRACTICE)

	# Place the kart cleanly at the track's starting grid marker.
	var spawn_transform: Transform3D = _track.get_spawn_transform()
	_kart.handle_reset_input = false
	_kart.set_spawn_transform(spawn_transform)
	_camera.snap_to_target()

	# Wire UI signals before initializing the race manager so initial emissions show immediately.
	_hud.bind_race_manager(_race_manager)
	if not _hud.restart_requested.is_connected(_restart_race):
		_hud.restart_requested.connect(_restart_race)
	if not _hud.menu_requested.is_connected(_on_menu_requested):
		_hud.menu_requested.connect(_on_menu_requested)
	if not _race_manager.race_finished.is_connected(_on_race_finished):
		_race_manager.race_finished.connect(_on_race_finished)
	if not _race_manager.race_restarted.is_connected(_on_race_restarted):
		_race_manager.race_restarted.connect(_on_race_restarted)
	if not _race_manager.lap_completed.is_connected(_on_lap_completed):
		_race_manager.lap_completed.connect(_on_lap_completed)

	_race_counted_completed = false
	if not _race_manager.practice_mode:
		GameData.record_race_started()
	_race_manager.setup(_kart, _track.checkpoints, _track.finish_line)


func _apply_control_sensitivity() -> void:
	var sens: float = GameData.control_sensitivity
	_kart.max_turn_rate = 2.4 * sens
	_kart.steer_response = 10.0 * sens


func _on_lap_completed(lap_time: float) -> void:
	if not _race_manager.practice_mode:
		GameData.record_lap_time(lap_time)


func _on_race_finished(total_time: float, _completed_laps: int) -> void:
	_touch_controls.set_controls_visible(false)
	if not _race_manager.practice_mode and not _race_counted_completed:
		_race_counted_completed = true
		GameData.record_race_completed(total_time, GameData.current_mode)


func _on_race_restarted() -> void:
	var was_completed: bool = _race_counted_completed
	_race_counted_completed = false
	_touch_controls.set_controls_visible(true)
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


func _restart_race() -> void:
	_race_manager.restart_race()
	_camera.snap_to_target()
