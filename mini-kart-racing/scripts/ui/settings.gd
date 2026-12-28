extends Control
class_name SettingsScreen
## Functional settings screen persisting audio, graphics, sensitivity, and data reset.

@onready var _margin: MarginContainer = $MarginContainer
@onready var _back_btn: Button = $MarginContainer/VBox/Header/BackButton
@onready var _music_slider: HSlider = $MarginContainer/VBox/Content/Card/VBox/Grid/MusicSlider
@onready var _music_val: Label = $MarginContainer/VBox/Content/Card/VBox/Grid/MusicVal
@onready var _sfx_slider: HSlider = $MarginContainer/VBox/Content/Card/VBox/Grid/SfxSlider
@onready var _sfx_val: Label = $MarginContainer/VBox/Content/Card/VBox/Grid/SfxVal
@onready var _graphics_option: OptionButton = $MarginContainer/VBox/Content/Card/VBox/Grid/GraphicsOption
@onready var _sens_slider: HSlider = $MarginContainer/VBox/Content/Card/VBox/Grid/SensSlider
@onready var _sens_val: Label = $MarginContainer/VBox/Content/Card/VBox/Grid/SensVal
@onready var _reset_btn: Button = $MarginContainer/VBox/Content/Card/VBox/BottomRow/ResetDataButton
@onready var _status_label: Label = $MarginContainer/VBox/Content/Card/VBox/BottomRow/StatusLabel
@onready var _confirm_dialog: ConfirmationDialog = $ResetConfirmDialog


func _ready() -> void:
	_graphics_option.clear()
	for label in GameData.GRAPHICS_LABELS:
		_graphics_option.add_item(label)

	_sync_from_data()
	_status_label.text = ""

	if not _back_btn.pressed.is_connected(_on_back_pressed):
		_back_btn.pressed.connect(_on_back_pressed)
	if not _music_slider.value_changed.is_connected(_on_audio_changed):
		_music_slider.value_changed.connect(_on_audio_changed)
	if not _sfx_slider.value_changed.is_connected(_on_audio_changed):
		_sfx_slider.value_changed.connect(_on_audio_changed)
	if not _graphics_option.item_selected.is_connected(_on_graphics_selected):
		_graphics_option.item_selected.connect(_on_graphics_selected)
	if not _sens_slider.value_changed.is_connected(_on_sensitivity_changed):
		_sens_slider.value_changed.connect(_on_sensitivity_changed)
	if not _reset_btn.pressed.is_connected(_on_reset_requested):
		_reset_btn.pressed.connect(_on_reset_requested)
	if not _confirm_dialog.confirmed.is_connected(_on_reset_confirmed):
		_confirm_dialog.confirmed.connect(_on_reset_confirmed)

	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	SafeAreaHelper.apply_margins(_margin, get_viewport(), 44, 24, 44, 24)


func _sync_from_data() -> void:
	_music_slider.set_value_no_signal(GameData.music_volume * 100.0)
	_sfx_slider.set_value_no_signal(GameData.sfx_volume * 100.0)
	_graphics_option.select(GameData.graphics_quality)
	_sens_slider.set_value_no_signal(GameData.control_sensitivity)
	_update_value_labels()


func _update_value_labels() -> void:
	_music_val.text = "%d%%" % int(round(_music_slider.value))
	_sfx_val.text = "%d%%" % int(round(_sfx_slider.value))
	_sens_val.text = "%.1fx" % _sens_slider.value


func _on_audio_changed(_v: float) -> void:
	_update_value_labels()
	GameData.set_audio_volumes(_music_slider.value / 100.0, _sfx_slider.value / 100.0)
	_status_label.text = "Audio settings saved."


func _on_graphics_selected(index: int) -> void:
	GameData.set_graphics_quality(index)
	_status_label.text = "Graphics preset saved: %s" % GameData.GRAPHICS_LABELS[index]


func _on_sensitivity_changed(val: float) -> void:
	_update_value_labels()
	GameData.set_control_sensitivity(val)
	_status_label.text = "Sensitivity saved."


func _on_reset_requested() -> void:
	_confirm_dialog.popup_centered()


func _on_reset_confirmed() -> void:
	GameData.reset_all_data()
	_sync_from_data()
	_status_label.text = "Local game data reset."


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(GameData.MAIN_MENU_SCENE)
