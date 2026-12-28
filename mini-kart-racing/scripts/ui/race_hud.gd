extends CanvasLayer
class_name RaceHUD
## Clean, mobile-friendly arcade racing HUD driven by RaceManager signals.

signal restart_requested()

@onready var _lap_label: Label = $MarginContainer/TopLeft/LapPanel/LapLabel
@onready var _checkpoint_label: Label = $MarginContainer/TopLeft/CheckpointPanel/CheckpointLabel
@onready var _timer_label: Label = $MarginContainer/TopRight/TimerPanel/TimerLabel
@onready var _state_label: Label = $MarginContainer/TopRight/StatePanel/StateLabel
@onready var _countdown_label: Label = $CountdownCenter/CountdownLabel
@onready var _finish_panel: PanelContainer = $FinishCenter/FinishPanel
@onready var _finish_time_label: Label = $FinishCenter/FinishPanel/VBox/TotalTimeLabel
@onready var _finish_laps_label: Label = $FinishCenter/FinishPanel/VBox/CompletedLapsLabel
@onready var _restart_button: Button = $FinishCenter/FinishPanel/VBox/RestartButton


func _ready() -> void:
	_finish_panel.visible = false
	_countdown_label.visible = false
	if not _restart_button.pressed.is_connected(_on_restart_pressed):
		_restart_button.pressed.connect(_on_restart_pressed)


func bind_race_manager(race_manager: RaceManager) -> void:
	if not race_manager.countdown_changed.is_connected(_on_countdown_changed):
		race_manager.countdown_changed.connect(_on_countdown_changed)
	if not race_manager.race_state_changed.is_connected(_on_race_state_changed):
		race_manager.race_state_changed.connect(_on_race_state_changed)
	if not race_manager.lap_changed.is_connected(_on_lap_changed):
		race_manager.lap_changed.connect(_on_lap_changed)
	if not race_manager.checkpoint_changed.is_connected(_on_checkpoint_changed):
		race_manager.checkpoint_changed.connect(_on_checkpoint_changed)
	if not race_manager.timer_updated.is_connected(_on_timer_updated):
		race_manager.timer_updated.connect(_on_timer_updated)
	if not race_manager.race_finished.is_connected(_on_race_finished):
		race_manager.race_finished.connect(_on_race_finished)
	if not race_manager.race_restarted.is_connected(_on_race_restarted):
		race_manager.race_restarted.connect(_on_race_restarted)


func _on_countdown_changed(display_text: String, is_visible_flag: bool) -> void:
	_countdown_label.text = display_text
	_countdown_label.visible = is_visible_flag
	if display_text == "GO!":
		_countdown_label.modulate = Color(0.32, 1.0, 0.42, 1.0)
	else:
		_countdown_label.modulate = Color(1.0, 0.92, 0.25, 1.0)


func _on_race_state_changed(state_text: String) -> void:
	_state_label.text = state_text


func _on_lap_changed(current_lap: int, total_laps: int) -> void:
	_lap_label.text = "LAP %d / %d" % [current_lap, total_laps]


func _on_checkpoint_changed(passed_count: int, total_count: int) -> void:
	_checkpoint_label.text = "CP %d / %d" % [passed_count, total_count]


func _on_timer_updated(elapsed_seconds: float) -> void:
	_timer_label.text = format_time(elapsed_seconds)


func _on_race_finished(total_time: float, completed_laps: int) -> void:
	_finish_time_label.text = "Total Time: %s" % format_time(total_time)
	_finish_laps_label.text = "Completed Laps: %d" % completed_laps
	_finish_panel.visible = true


func _on_race_restarted() -> void:
	_finish_panel.visible = false
	_countdown_label.visible = false
	_timer_label.text = format_time(0.0)


func _on_restart_pressed() -> void:
	restart_requested.emit()


static func format_time(seconds: float) -> String:
	var clamped: float = maxf(seconds, 0.0)
	var mins: int = int(clamped) / 60
	var secs: int = int(clamped) % 60
	var hundredths: int = int(round((clamped - floor(clamped)) * 100.0)) % 100
	return "%02d:%02d.%02d" % [mins, secs, hundredths]
