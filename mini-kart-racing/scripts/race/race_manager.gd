extends Node
class_name RaceManager
## Manages countdown, sequential checkpoint progression, 3-lap counting,
## race timer, finish state, and full race restarts via signals.

enum RaceState { IDLE, COUNTDOWN, RACING, FINISHED }

signal countdown_changed(display_text: String, is_visible: bool)
signal race_state_changed(state_text: String)
signal lap_changed(current_lap: int, total_laps: int)
signal lap_completed(lap_time: float)
signal checkpoint_changed(passed_count: int, total_count: int)
signal timer_updated(elapsed_seconds: float)
signal race_finished(total_time: float, completed_laps: int)
signal race_restarted()

@export_group("Race Settings")
@export var total_laps: int = 3
@export var countdown_seconds: float = 3.0
@export var go_display_duration: float = 0.85
## When true, enables free driving immediately without countdown or lap finish.
@export var practice_mode: bool = false

var state: RaceState = RaceState.IDLE
var current_lap: int = 1
var next_checkpoint_index: int = 0
var total_checkpoints: int = 0
var race_time: float = 0.0
var current_lap_time: float = 0.0

var _kart: KartController
var _checkpoints: Array[Checkpoint] = []
var _finish_line: FinishLine
var _countdown_timer: float = 0.0
var _go_timer: float = 0.0
var _last_countdown_number: int = -1
var _has_started_countdown: bool = false


func setup(
	kart: KartController,
	checkpoints: Array[Checkpoint],
	finish_line: FinishLine
) -> void:
	## Connects the kart, ordered checkpoints, and finish line to the race manager.
	_kart = kart
	_checkpoints = checkpoints.duplicate()
	_checkpoints.sort_custom(func(a: Checkpoint, b: Checkpoint) -> bool:
		return a.checkpoint_index < b.checkpoint_index
	)
	total_checkpoints = _checkpoints.size()
	_finish_line = finish_line

	for cp in _checkpoints:
		if not cp.checkpoint_entered.is_connected(_on_checkpoint_entered):
			cp.checkpoint_entered.connect(_on_checkpoint_entered)

	if _finish_line and not _finish_line.finish_line_crossed.is_connected(_on_finish_line_crossed):
		_finish_line.finish_line_crossed.connect(_on_finish_line_crossed)

	_reset_state_values()
	if practice_mode:
		_begin_practice()
	else:
		start_countdown()


func _begin_practice() -> void:
	state = RaceState.RACING
	if _kart:
		_kart.controls_enabled = true
	countdown_changed.emit("", false)
	race_state_changed.emit("PRACTICE")


func start_countdown() -> void:
	_countdown_timer = countdown_seconds
	_go_timer = 0.0
	_last_countdown_number = -1
	_has_started_countdown = true
	state = RaceState.COUNTDOWN
	if _kart:
		_kart.controls_enabled = false
	race_state_changed.emit("COUNTDOWN")
	_emit_initial_countdown()


func _emit_initial_countdown() -> void:
	var ceil_num: int = maxi(1, int(ceil(_countdown_timer)))
	_last_countdown_number = ceil_num
	countdown_changed.emit(str(ceil_num), true)


func _process(delta: float) -> void:
	match state:
		RaceState.COUNTDOWN:
			_countdown_timer -= delta
			if _countdown_timer > 0.0:
				var ceil_num: int = int(ceil(_countdown_timer))
				if ceil_num != _last_countdown_number:
					_last_countdown_number = ceil_num
					countdown_changed.emit(str(ceil_num), true)
			else:
				_begin_race()
		RaceState.RACING:
			race_time += delta
			current_lap_time += delta
			timer_updated.emit(race_time)
			if _go_timer > 0.0:
				_go_timer -= delta
				if _go_timer <= 0.0:
					countdown_changed.emit("", false)
		_:
			pass


func _begin_race() -> void:
	state = RaceState.RACING
	_go_timer = go_display_duration
	if _kart:
		_kart.controls_enabled = true
	countdown_changed.emit("GO!", true)
	race_state_changed.emit("RACING")


func restart_race() -> void:
	## Complete race reset: IDLE -> reset kart/HUD/timers/progress -> COUNTDOWN.
	state = RaceState.IDLE
	_has_started_countdown = false
	_countdown_timer = 0.0
	_go_timer = 0.0
	_last_countdown_number = -1
	_reset_state_values()
	if _kart:
		_kart.reset_kart()
		_kart.controls_enabled = false
	race_restarted.emit()
	if practice_mode:
		_begin_practice()
	else:
		start_countdown()


func _reset_state_values() -> void:
	current_lap = 1
	next_checkpoint_index = 0
	race_time = 0.0
	current_lap_time = 0.0
	_countdown_timer = 0.0
	_go_timer = 0.0
	_last_countdown_number = -1
	lap_changed.emit(current_lap, total_laps)
	checkpoint_changed.emit(next_checkpoint_index, total_checkpoints)
	timer_updated.emit(race_time)


func _on_checkpoint_entered(index: int, body: Node3D) -> void:
	if state != RaceState.RACING:
		return
	if _kart and body != _kart:
		return
	# Strictly enforce sequential checkpoint ordering and prevent double-counting.
	if index != next_checkpoint_index:
		return
	next_checkpoint_index += 1
	checkpoint_changed.emit(next_checkpoint_index, total_checkpoints)


func _on_finish_line_crossed(body: Node3D) -> void:
	if state != RaceState.RACING:
		return
	if _kart and body != _kart:
		return
	# Reject finish-line crossing unless every checkpoint has been cleared in order.
	if total_checkpoints <= 0 or next_checkpoint_index < total_checkpoints:
		return

	if practice_mode:
		# Free driving: record lap time if valid and loop endlessly without finishing.
		var practice_lap_time: float = current_lap_time
		current_lap_time = 0.0
		current_lap += 1
		next_checkpoint_index = 0
		lap_completed.emit(practice_lap_time)
		lap_changed.emit(current_lap, total_laps)
		checkpoint_changed.emit(next_checkpoint_index, total_checkpoints)
		return

	var finished_lap_time: float = current_lap_time
	current_lap_time = 0.0
	lap_completed.emit(finished_lap_time)

	if current_lap >= total_laps:
		# Complete the race on the final valid lap crossing.
		state = RaceState.FINISHED
		if _kart:
			_kart.controls_enabled = false
		countdown_changed.emit("", false)
		race_state_changed.emit("FINISHED")
		timer_updated.emit(race_time)
		race_finished.emit(race_time, current_lap)
	else:
		current_lap += 1
		next_checkpoint_index = 0
		lap_changed.emit(current_lap, total_laps)
		checkpoint_changed.emit(next_checkpoint_index, total_checkpoints)
		if current_lap == total_laps:
			race_state_changed.emit("FINAL LAP")
		else:
			race_state_changed.emit("RACING")
