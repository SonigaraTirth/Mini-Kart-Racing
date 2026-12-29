extends Node3D
class_name AIKartPreview
## Standalone temporary preview scene to visually verify one AI kart
## navigating Beach Paradise without modifying Quick Race or player systems.

@export var countdown_seconds: float = 2.0
@export var preview_color: Color = Color(0.12, 0.58, 1.0, 1.0) # Sky Blue
@export var waypoint_stride: int = 4

@onready var _track: BeachParadiseTrack = $BeachParadise
@onready var _ai_kart: AIKartController = $AIKart
@onready var _camera: ChaseCamera = $ChaseCamera
@onready var _info_label: Label = $DebugHUD/MarginContainer/TopLeft/InfoPanel/InfoLabel
@onready var _menu_btn: Button = $DebugHUD/MarginContainer/TopRight/MenuButton
@onready var _margin: MarginContainer = $DebugHUD/MarginContainer

var _countdown_timer: float = 0.0
var _started: bool = false
var _waypoints: Array[Vector3] = []


func _ready() -> void:
	_waypoints = _track.get_ai_waypoints(waypoint_stride)

	# Position AI kart cleanly on the starting grid facing forward (-Z along spline).
	_ai_kart.set_spawn_transform(_track.get_spawn_transform())
	_ai_kart.set_waypoints(_waypoints, 1)
	_ai_kart.controls_enabled = false
	_ai_kart.difficulty = AIKartController.Difficulty.MEDIUM
	GameData.apply_kart_color(_ai_kart, preview_color)
	_camera.snap_to_target()

	_countdown_timer = countdown_seconds
	_started = false

	if not _menu_btn.pressed.is_connected(_on_menu_pressed):
		_menu_btn.pressed.connect(_on_menu_pressed)

	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	_update_debug_label()


func _apply_safe_area() -> void:
	SafeAreaHelper.apply_margins(_margin, get_viewport(), 44, 24, 44, 24)


func _process(delta: float) -> void:
	if not _started:
		_countdown_timer -= delta
		if _countdown_timer <= 0.0:
			_started = true
			_ai_kart.controls_enabled = true
	_update_debug_label()


func _update_debug_label() -> void:
	var status: String = (
		"Starting in %.1fs" % maxf(_countdown_timer, 0.0)
		if not _started
		else ("RECOVERING" if _ai_kart.is_recovering else "DRIVING")
	)
	_info_label.text = (
		"AI Kart Preview\nWaypoint: %d / %d (total: %d)\nSpeed: %.1f m/s\nStatus: %s"
		% [
			_ai_kart.current_waypoint_index,
			_waypoints.size(),
			_ai_kart.completed_waypoints,
			_ai_kart.current_speed,
			status,
		]
	)


func _on_menu_pressed() -> void:
	get_tree().change_scene_to_file(GameData.MAIN_MENU_SCENE)
