extends Control
class_name ModeSelection
## Game mode selection screen launching Beach Paradise in the chosen mode.

@onready var _margin: MarginContainer = $MarginContainer
@onready var _back_btn: Button = $MarginContainer/VBox/Header/BackButton
@onready var _quick_btn: Button = $MarginContainer/VBox/Cards/QuickCard/VBox/QuickRaceButton
@onready var _trial_btn: Button = $MarginContainer/VBox/Cards/TrialCard/VBox/TimeTrialButton
@onready var _practice_btn: Button = $MarginContainer/VBox/Cards/PracticeCard/VBox/PracticeButton
@onready var _best_trial_label: Label = $MarginContainer/VBox/Cards/TrialCard/VBox/BestTrialLabel
@onready var _easy_btn: Button = $MarginContainer/VBox/Cards/QuickCard/VBox/DifficultyRow/EasyButton
@onready var _medium_btn: Button = $MarginContainer/VBox/Cards/QuickCard/VBox/DifficultyRow/MediumButton
@onready var _hard_btn: Button = $MarginContainer/VBox/Cards/QuickCard/VBox/DifficultyRow/HardButton
@onready var _diff_desc_label: Label = $MarginContainer/VBox/Cards/QuickCard/VBox/DifficultyDesc

var _diff_buttons: Array[Button] = []
var _style_unselected: StyleBoxFlat
var _style_selected_easy: StyleBoxFlat
var _style_selected_medium: StyleBoxFlat
var _style_selected_hard: StyleBoxFlat


func _ready() -> void:
	_best_trial_label.text = "Best: %s" % GameData.format_time(GameData.best_time_trial)
	_build_difficulty_styles()
	_diff_buttons = [_easy_btn, _medium_btn, _hard_btn]

	if not _easy_btn.pressed.is_connected(_on_difficulty_selected.bind(GameData.AIDifficulty.EASY)):
		_easy_btn.pressed.connect(_on_difficulty_selected.bind(GameData.AIDifficulty.EASY))
	if not _medium_btn.pressed.is_connected(_on_difficulty_selected.bind(GameData.AIDifficulty.MEDIUM)):
		_medium_btn.pressed.connect(_on_difficulty_selected.bind(GameData.AIDifficulty.MEDIUM))
	if not _hard_btn.pressed.is_connected(_on_difficulty_selected.bind(GameData.AIDifficulty.HARD)):
		_hard_btn.pressed.connect(_on_difficulty_selected.bind(GameData.AIDifficulty.HARD))

	_refresh_difficulty_ui()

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


func _build_difficulty_styles() -> void:
	_style_unselected = StyleBoxFlat.new()
	_style_unselected.bg_color = Color(0.14, 0.22, 0.36, 0.88)
	_style_unselected.border_width_left = 2
	_style_unselected.border_width_top = 2
	_style_unselected.border_width_right = 2
	_style_unselected.border_width_bottom = 3
	_style_unselected.border_color = Color(0.65, 0.78, 0.94, 0.45)
	_style_unselected.corner_radius_top_left = 12
	_style_unselected.corner_radius_top_right = 12
	_style_unselected.corner_radius_bottom_right = 12
	_style_unselected.corner_radius_bottom_left = 12

	_style_selected_easy = _make_selected_style(Color(0.14, 0.66, 0.32, 1.0), Color(0.62, 1.0, 0.72, 1.0))
	_style_selected_medium = _make_selected_style(Color(0.12, 0.52, 0.90, 1.0), Color(0.72, 0.92, 1.0, 1.0))
	_style_selected_hard = _make_selected_style(Color(0.86, 0.24, 0.22, 1.0), Color(1.0, 0.76, 0.66, 1.0))


func _make_selected_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 3
	s.border_width_top = 3
	s.border_width_right = 3
	s.border_width_bottom = 4
	s.border_color = border
	s.corner_radius_top_left = 12
	s.corner_radius_top_right = 12
	s.corner_radius_bottom_right = 12
	s.corner_radius_bottom_left = 12
	return s


func _on_difficulty_selected(level: int) -> void:
	GameData.set_ai_difficulty(level)
	_refresh_difficulty_ui()


func _refresh_difficulty_ui() -> void:
	var selected: int = GameData.ai_difficulty
	var selected_styles: Array[StyleBoxFlat] = [
		_style_selected_easy,
		_style_selected_medium,
		_style_selected_hard,
	]
	for i in _diff_buttons.size():
		var btn: Button = _diff_buttons[i]
		var is_active: bool = (i == selected)
		var active_style: StyleBoxFlat = selected_styles[i] if is_active else _style_unselected
		btn.add_theme_stylebox_override("normal", active_style)
		btn.add_theme_stylebox_override("hover", active_style)
		btn.add_theme_stylebox_override("pressed", active_style)
		btn.add_theme_stylebox_override("focus", active_style)
		btn.add_theme_color_override("font_color", Color.WHITE if is_active else Color(0.82, 0.9, 1.0, 0.9))
	_diff_desc_label.text = "%s — %s" % [
		GameData.get_ai_difficulty_label(selected),
		GameData.get_ai_difficulty_description(selected),
	]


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
