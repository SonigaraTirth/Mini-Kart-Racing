extends Control
class_name ModeSelection
## Game mode selection screen launching Beach Paradise in the chosen mode.

@onready var _margin: MarginContainer = $MarginContainer
@onready var _back_btn: Button = $MarginContainer/VBox/Header/BackButton
@onready var _quick_btn: Button = $MarginContainer/VBox/Cards/QuickCard/VBox/QuickRaceButton
@onready var _trial_btn: Button = $MarginContainer/VBox/Cards/TrialCard/VBox/TimeTrialButton
@onready var _practice_btn: Button = $MarginContainer/VBox/Cards/PracticeCard/VBox/PracticeButton
@onready var _best_trial_label: Label = $MarginContainer/VBox/Cards/TrialCard/VBox/BestTrialLabel


func _ready() -> void:
	_best_trial_label.text = "Best: %s" % GameData.format_time(GameData.best_time_trial)

	if not _back_btn.pressed.is_connected(_on_back_pressed):
		_back_btn.pressed.connect(_on_back_pressed)
	if not _quick_btn.pressed.is_connected(_on_quick_pressed):
		_quick_btn.pressed.connect(_on_quick_pressed)
	if not _trial_btn.pressed.is_connected(_on_trial_pressed):
		_trial_btn.pressed.connect(_on_trial_pressed)
	if not _practice_btn.pressed.is_connected(_on_practice_pressed):
		_practice_btn.pressed.connect(_on_practice_pressed)

	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	SafeAreaHelper.apply_margins(_margin, get_viewport(), 44, 24, 44, 24)


func _launch_mode(mode: GameData.GameMode) -> void:
	GameData.current_mode = mode
	get_tree().change_scene_to_file(GameData.GAME_SCENE)


func _on_quick_pressed() -> void:
	_launch_mode(GameData.GameMode.QUICK_RACE)


func _on_trial_pressed() -> void:
	_launch_mode(GameData.GameMode.TIME_TRIAL)


func _on_practice_pressed() -> void:
	_launch_mode(GameData.GameMode.OFFLINE_PRACTICE)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(GameData.MAIN_MENU_SCENE)
