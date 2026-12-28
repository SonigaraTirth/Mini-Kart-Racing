extends Node3D
## Coordinates the active track, kart spawn, chase camera, race manager, and HUD.

@onready var _track: BeachParadiseTrack = $BeachParadise
@onready var _kart: KartController = $Kart
@onready var _camera: ChaseCamera = $ChaseCamera
@onready var _race_manager: RaceManager = $RaceManager
@onready var _hud: RaceHUD = $RaceHUD
@onready var _touch_controls: TouchControls = $TouchControls


func _ready() -> void:
	# Place the kart cleanly at the track's starting grid marker.
	var spawn_transform: Transform3D = _track.get_spawn_transform()
	_kart.handle_reset_input = false
	_kart.set_spawn_transform(spawn_transform)
	_camera.snap_to_target()

	# Wire UI signals before initializing the race manager so initial emissions show immediately.
	_hud.bind_race_manager(_race_manager)
	if not _hud.restart_requested.is_connected(_restart_race):
		_hud.restart_requested.connect(_restart_race)
	if not _race_manager.race_finished.is_connected(_on_race_finished):
		_race_manager.race_finished.connect(_on_race_finished)
	if not _race_manager.race_restarted.is_connected(_on_race_restarted):
		_race_manager.race_restarted.connect(_on_race_restarted)

	_race_manager.setup(_kart, _track.checkpoints, _track.finish_line)


func _on_race_finished(_total_time: float, _completed_laps: int) -> void:
	_touch_controls.set_controls_visible(false)


func _on_race_restarted() -> void:
	_touch_controls.set_controls_visible(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_kart"):
		_restart_race()


func _restart_race() -> void:
	_race_manager.restart_race()
	_camera.snap_to_target()
