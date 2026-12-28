extends Control
class_name ProfileScreen
## Local player profile screen displaying editable name and race statistics.

@onready var _margin: MarginContainer = $MarginContainer
@onready var _back_btn: Button = $MarginContainer/VBox/Header/BackButton
@onready var _name_input: LineEdit = $MarginContainer/VBox/Content/Card/VBox/NameRow/NameInput
@onready var _save_name_btn: Button = $MarginContainer/VBox/Content/Card/VBox/NameRow/SaveNameButton
@onready var _saved_feedback: Label = $MarginContainer/VBox/Content/Card/VBox/SavedFeedback
@onready var _total_races_val: Label = $MarginContainer/VBox/Content/Card/VBox/StatsGrid/TotalRacesVal
@onready var _completed_val: Label = $MarginContainer/VBox/Content/Card/VBox/StatsGrid/CompletedVal
@onready var _best_lap_val: Label = $MarginContainer/VBox/Content/Card/VBox/StatsGrid/BestLapVal
@onready var _best_trial_val: Label = $MarginContainer/VBox/Content/Card/VBox/StatsGrid/BestTrialVal
@onready var _kart_val: Label = $MarginContainer/VBox/Content/Card/VBox/StatsGrid/KartVal
@onready var _color_val: Label = $MarginContainer/VBox/Content/Card/VBox/StatsGrid/ColorWrap/ColorVal
@onready var _color_swatch: ColorRect = $MarginContainer/VBox/Content/Card/VBox/StatsGrid/ColorWrap/ColorSwatch


func _ready() -> void:
	_saved_feedback.visible = false
	_refresh()

	if not _back_btn.pressed.is_connected(_on_back_pressed):
		_back_btn.pressed.connect(_on_back_pressed)
	if not _save_name_btn.pressed.is_connected(_on_save_name):
		_save_name_btn.pressed.connect(_on_save_name)
	if not _name_input.text_submitted.is_connected(_on_name_submitted):
		_name_input.text_submitted.connect(_on_name_submitted)
	if not GameData.profile_updated.is_connected(_refresh):
		GameData.profile_updated.connect(_refresh)

	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	SafeAreaHelper.apply_margins(_margin, get_viewport(), 44, 24, 44, 24)


func _refresh() -> void:
	_name_input.text = GameData.player_name
	_total_races_val.text = str(GameData.total_races)
	_completed_val.text = str(GameData.completed_races)
	_best_lap_val.text = GameData.format_time(GameData.best_lap_time)
	_best_trial_val.text = GameData.format_time(GameData.best_time_trial)
	_kart_val.text = GameData.get_selected_kart_name()
	_color_val.text = GameData.get_selected_color_name()
	_color_swatch.color = GameData.get_selected_color()


func _on_save_name() -> void:
	GameData.set_player_name(_name_input.text)
	_refresh()
	_saved_feedback.visible = true


func _on_name_submitted(_new_text: String) -> void:
	_on_save_name()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(GameData.MAIN_MENU_SCENE)
