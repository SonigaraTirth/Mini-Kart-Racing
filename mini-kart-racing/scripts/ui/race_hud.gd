extends CanvasLayer
class_name RaceHUD
## Clean, mobile-friendly arcade racing HUD driven by RaceManager signals.

signal restart_requested()
signal menu_requested()

@export_group("Safe Area Margins")
@export var base_margin_left: int = 44
@export var base_margin_top: int = 24
@export var base_margin_right: int = 44
@export var base_margin_bottom: int = 24

@onready var _margin_container: MarginContainer = $MarginContainer
@onready var _lap_label: Label = $MarginContainer/TopLeft/LapPanel/LapLabel
@onready var _checkpoint_label: Label = $MarginContainer/TopLeft/CheckpointPanel/CheckpointLabel
@onready var _timer_label: Label = $MarginContainer/TopRight/TimerPanel/TimerLabel
@onready var _state_label: Label = $MarginContainer/TopRight/StatePanel/StateLabel
@onready var _countdown_label: Label = $CountdownCenter/CountdownLabel
@onready var _finish_panel: PanelContainer = $FinishCenter/FinishPanel
@onready var _finish_time_label: Label = $FinishCenter/FinishPanel/VBox/TotalTimeLabel
@onready var _finish_laps_label: Label = $FinishCenter/FinishPanel/VBox/CompletedLapsLabel
@onready var _restart_button: Button = $FinishCenter/FinishPanel/VBox/ButtonRow/RestartButton
@onready var _finish_menu_button: Button = $FinishCenter/FinishPanel/VBox/ButtonRow/MenuButton
@onready var _top_menu_button: Button = $MarginContainer/TopCenter/MenuButton
@onready var _ai_panel: PanelContainer = $MarginContainer/TopLeft/AIProgressPanel
@onready var _ai_rows_container: VBoxContainer = $MarginContainer/TopLeft/AIProgressPanel/VBox/Rows
@onready var _position_panel: PanelContainer = $MarginContainer/TopRight/PositionPanel
@onready var _position_label: Label = $MarginContainer/TopRight/PositionPanel/PositionLabel
@onready var _ranking_panel: PanelContainer = $MarginContainer/TopRight/RankingPanel
@onready var _ranking_rows: VBoxContainer = $MarginContainer/TopRight/RankingPanel/VBox/Rows
@onready var _final_pos_label: Label = $FinishCenter/FinishPanel/VBox/FinalPositionLabel
@onready var _final_standings: VBoxContainer = $FinishCenter/FinishPanel/VBox/FinalStandings

var _ai_row_labels: Dictionary = {}
var _ai_colors: Dictionary = {}
var _ranking_labels: Array[Label] = []
var _last_displayed_pos: int = -1
var _latest_rankings: Array[Dictionary] = []
var _latest_player_pos: int = 1
var _latest_total_racers: int = 1


func _ready() -> void:
	_finish_panel.visible = false
	_countdown_label.visible = false
	_ai_panel.visible = false
	_position_panel.visible = false
	_ranking_panel.visible = false
	if not _restart_button.pressed.is_connected(_on_restart_pressed):
		_restart_button.pressed.connect(_on_restart_pressed)
	if not _finish_menu_button.pressed.is_connected(_on_menu_pressed):
		_finish_menu_button.pressed.connect(_on_menu_pressed)
	if not _top_menu_button.pressed.is_connected(_on_menu_pressed):
		_top_menu_button.pressed.connect(_on_menu_pressed)
	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(apply_safe_area_margins):
		vp.size_changed.connect(apply_safe_area_margins)
	apply_safe_area_margins()


var _practice_mode: bool = false


func apply_safe_area_margins() -> void:
	## Keeps HUD panels inside visible screen bounds and Android display cutouts.
	SafeAreaHelper.apply_margins(
		_margin_container,
		get_viewport(),
		base_margin_left,
		base_margin_top,
		base_margin_right,
		base_margin_bottom
	)


func bind_race_manager(race_manager: RaceManager) -> void:
	_practice_mode = race_manager.practice_mode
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
	if not race_manager.ai_progress_updated.is_connected(_on_ai_progress_updated):
		race_manager.ai_progress_updated.connect(_on_ai_progress_updated)
	if not race_manager.rankings_updated.is_connected(_on_rankings_updated):
		race_manager.rankings_updated.connect(_on_rankings_updated)


func set_ai_colors(color_map: Dictionary) -> void:
	## Maps AI racer name -> Color for color-coded HUD rows.
	_ai_colors = color_map.duplicate()


func _on_ai_progress_updated(snapshot: Array[Dictionary]) -> void:
	if snapshot.is_empty():
		_ai_panel.visible = false
		return
	_ai_panel.visible = true
	for entry in snapshot:
		var rname: String = str(entry.get("name", "Bot"))
		var ai_key: String = str(entry.get("ai_id", rname))
		var row_data: Dictionary = _ai_row_labels.get(ai_key, {})
		var lbl: Label
		var bar: ProgressBar
		if row_data.is_empty():
			var row_box := VBoxContainer.new()
			row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_box.add_theme_constant_override("separation", 2)

			lbl = Label.new()
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbl.add_theme_font_size_override("font_size", 13)
			row_box.add_child(lbl)

			bar = ProgressBar.new()
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.min_value = 0.0
			bar.max_value = 100.0
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(236, 7)

			var bg_style := StyleBoxFlat.new()
			bg_style.bg_color = Color(0.14, 0.2, 0.3, 0.85)
			bg_style.corner_radius_top_left = 4
			bg_style.corner_radius_top_right = 4
			bg_style.corner_radius_bottom_right = 4
			bg_style.corner_radius_bottom_left = 4
			bar.add_theme_stylebox_override("background", bg_style)

			var fill_style := StyleBoxFlat.new()
			fill_style.bg_color = _ai_colors.get(rname, Color(0.32, 0.82, 1.0, 1.0))
			fill_style.corner_radius_top_left = 4
			fill_style.corner_radius_top_right = 4
			fill_style.corner_radius_bottom_right = 4
			fill_style.corner_radius_bottom_left = 4
			bar.add_theme_stylebox_override("fill", fill_style)

			row_box.add_child(bar)
			_ai_rows_container.add_child(row_box)
			row_data = {"label": lbl, "bar": bar, "fill": fill_style}
			_ai_row_labels[ai_key] = row_data
		else:
			lbl = row_data["label"] as Label
			bar = row_data["bar"] as ProgressBar

		var lap: int = int(entry.get("current_lap", 1))
		var total_l: int = int(entry.get("total_laps", 3))
		var cp: int = int(entry.get("checkpoint_index", 0))
		var total_cp: int = int(entry.get("total_checkpoints", 6))
		var is_fin: bool = bool(entry.get("finished", false))
		var raw_pct: float = 100.0 if is_fin else float(entry.get("progress_percent", 0.0))
		var pct: int = 100 if is_fin else int(floor(raw_pct))
		var raw_state: String = str(entry.get("state", "COUNTDOWN"))
		var st: String = "FINISHED" if is_fin else raw_state
		lbl.text = "%s • L%d/%d • CP%d/%d • %d%% • %s" % [rname, lap, total_l, cp, total_cp, pct, st]
		bar.value = raw_pct

		var tint: Color = Color(1.0, 0.9, 0.25, 1.0) if is_fin else _ai_colors.get(rname, Color(0.92, 0.96, 1.0, 1.0))
		lbl.add_theme_color_override("font_color", tint)
		var fs := row_data["fill"] as StyleBoxFlat
		if fs:
			fs.bg_color = tint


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
	if _practice_mode:
		_lap_label.text = "FREE LAP %d" % current_lap
	else:
		_lap_label.text = "LAP %d / %d" % [current_lap, total_laps]


func _on_checkpoint_changed(passed_count: int, total_count: int) -> void:
	_checkpoint_label.text = "CP %d / %d" % [passed_count, total_count]


func _on_timer_updated(elapsed_seconds: float) -> void:
	_timer_label.text = format_time(elapsed_seconds)


func _on_rankings_updated(rankings: Array[Dictionary], player_pos: int, total_racers: int) -> void:
	_latest_rankings = rankings
	_latest_player_pos = player_pos
	_latest_total_racers = total_racers

	# Hide live ranking panel in solo modes (Time Trial / Offline Practice).
	var show_ranking: bool = total_racers > 1
	_position_panel.visible = show_ranking
	_ranking_panel.visible = show_ranking
	if not show_ranking:
		return

	_position_label.text = "POSITION: %d / %d" % [player_pos, total_racers]
	if _last_displayed_pos != -1 and _last_displayed_pos != player_pos:
		# Subtle pop animation on overtake/position change
		_position_panel.pivot_offset = _position_panel.size * 0.5
		var tw := create_tween()
		tw.tween_property(_position_panel, "scale", Vector2(1.12, 1.12), 0.1)
		tw.tween_property(_position_panel, "scale", Vector2.ONE, 0.14)
	_last_displayed_pos = player_pos

	while _ranking_labels.size() < rankings.size():
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 14)
		_ranking_rows.add_child(lbl)
		_ranking_labels.append(lbl)

	for i in _ranking_labels.size():
		var lbl: Label = _ranking_labels[i]
		if i >= rankings.size():
			lbl.visible = false
			continue
		lbl.visible = true
		var entry: Dictionary = rankings[i]
		var is_player: bool = str(entry.get("racer_type", "")) == "PLAYER"
		var rname: String = str(entry.get("name", "Bot"))
		var tag: String = "YOU" if is_player else "AI"
		var is_fin: bool = bool(entry.get("finished", false))
		var lap_str: String = "FIN" if is_fin else ("L%d/%d" % [int(entry.get("current_lap", 1)), int(entry.get("total_laps", 3))])
		lbl.text = "%d. %s (%s) • %s" % [int(entry.get("position", i + 1)), rname, tag, lap_str]
		if is_player:
			lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.28, 1.0))
		else:
			lbl.add_theme_color_override("font_color", _ai_colors.get(rname, Color(0.9, 0.96, 1.0, 1.0)))

	# Keep FinalStandings live if player finished before trailing AI opponents
	if _finish_panel.visible:
		_populate_final_standings()


func _on_race_finished(total_time: float, completed_laps: int) -> void:
	_finish_time_label.text = "Total Time: %s" % format_time(total_time)
	_finish_laps_label.text = "Completed Laps: %d" % completed_laps
	_populate_final_standings()
	_finish_panel.visible = true


func _populate_final_standings() -> void:
	for child in _final_standings.get_children():
		child.queue_free()
	var show_standings: bool = _latest_total_racers > 1 and not _latest_rankings.is_empty()
	_final_pos_label.visible = show_standings
	_final_standings.visible = show_standings
	if not show_standings:
		return
	_final_pos_label.text = "Final Position: %d / %d" % [_latest_player_pos, _latest_total_racers]
	for entry in _latest_rankings:
		var lbl := Label.new()
		var pos: int = int(entry.get("position", 0))
		var rname: String = str(entry.get("name", "Bot"))
		var is_player: bool = str(entry.get("racer_type", "")) == "PLAYER"
		var is_fin: bool = bool(entry.get("finished", false))
		var laps: int = int(entry.get("completed_laps", 0))
		var total_l: int = int(entry.get("total_laps", 3))
		var time_str: String = format_time(float(entry.get("finish_time", -1.0))) if is_fin else "RACING"
		lbl.text = "%d. %s%s  |  %d/%d Laps  |  %s" % [pos, rname, (" (YOU)" if is_player else ""), laps, total_l, time_str]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 17)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.28, 1.0) if is_player else _ai_colors.get(rname, Color(0.92, 0.96, 1.0, 1.0)))
		_final_standings.add_child(lbl)


func _on_race_restarted() -> void:
	_finish_panel.visible = false
	_final_pos_label.visible = false
	_final_standings.visible = false
	_countdown_label.visible = false
	_last_displayed_pos = -1
	_timer_label.text = format_time(0.0)


func _on_restart_pressed() -> void:
	restart_requested.emit()


func _on_menu_pressed() -> void:
	menu_requested.emit()


static func format_time(seconds: float) -> String:
	return GameData.format_time(seconds)
