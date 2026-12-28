extends Node3D
class_name MainMenu
## 3D Toy Kart World main menu with live kart showcase and orbiting camera.

@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _kart: Node3D = $Showcase/Kart
@onready var _margin: MarginContainer = $UI/MarginContainer
@onready var _play_btn: Button = $UI/MarginContainer/RootHBox/RightPanel/ButtonStack/PlayButton
@onready var _garage_btn: Button = $UI/MarginContainer/RootHBox/RightPanel/ButtonStack/GarageButton
@onready var _profile_btn: Button = $UI/MarginContainer/RootHBox/RightPanel/ButtonStack/ProfileButton
@onready var _settings_btn: Button = $UI/MarginContainer/RootHBox/RightPanel/ButtonStack/SettingsButton
@onready var _player_badge: Label = $UI/MarginContainer/RootHBox/LeftBrand/BadgeWrap/BadgePanel/PlayerBadge

var _orbit_time: float = 0.0


func _ready() -> void:
	GameData.apply_kart_color(_kart)
	GameData.apply_graphics_to_scene(self)
	_player_badge.text = "Driver: %s" % GameData.player_name

	if not _play_btn.pressed.is_connected(_on_play_pressed):
		_play_btn.pressed.connect(_on_play_pressed)
	if not _garage_btn.pressed.is_connected(_on_garage_pressed):
		_garage_btn.pressed.connect(_on_garage_pressed)
	if not _profile_btn.pressed.is_connected(_on_profile_pressed):
		_profile_btn.pressed.connect(_on_profile_pressed)
	if not _settings_btn.pressed.is_connected(_on_settings_pressed):
		_settings_btn.pressed.connect(_on_settings_pressed)

	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	SafeAreaHelper.apply_margins(_margin, get_viewport(), 48, 28, 48, 28)


func _process(delta: float) -> void:
	_orbit_time += delta
	# Gentle toy-world camera sway around the showcased kart.
	_camera_pivot.rotation.y = deg_to_rad(-28.0) + sin(_orbit_time * 0.42) * deg_to_rad(14.0)


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(GameData.MODE_SELECT_SCENE)


func _on_garage_pressed() -> void:
	get_tree().change_scene_to_file(GameData.GARAGE_SCENE)


func _on_profile_pressed() -> void:
	get_tree().change_scene_to_file(GameData.PROFILE_SCENE)


func _on_settings_pressed() -> void:
	get_tree().change_scene_to_file(GameData.SETTINGS_SCENE)
