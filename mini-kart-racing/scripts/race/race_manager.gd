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
signal race_started()
signal race_finished(total_time: float, completed_laps: int)
signal race_restarted()
signal ai_lap_completed(ai_name: String, lap_number: int, total_laps: int)
signal ai_race_finished(ai_name: String, finish_time: float)
signal ai_progress_updated(snapshot: Array[Dictionary])
signal rankings_updated(rankings: Array[Dictionary], player_position: int, total_racers: int)

@export_group("Race Settings")
@export var total_laps: int = 3
@export var countdown_seconds: float = 3.0
@export var go_display_duration: float = 0.85
## When true, enables free driving immediately without countdown or lap finish.
@export var practice_mode: bool = false
## Optional debug logging for AI checkpoint, lap, and finish events (off in production).
@export var debug_ai_logs: bool = false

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
var _ai_progress_map: Dictionary = {} # instance_id (int) -> AIRaceProgress
var _player_display_name: String = "YOU"
var _player_completed_laps: int = 0
var _player_finished: bool = false
var _player_finish_time: float = -1.0
var _last_player_position: int = 1
var _last_rankings: Array[Dictionary] = []
var _rank_update_timer: float = 0.0
var _rank_update_interval: float = 0.15
var _ai_race_elapsed_time: float = 0.0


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
		if not cp.ai_checkpoint_entered.is_connected(_on_ai_checkpoint_entered):
			cp.ai_checkpoint_entered.connect(_on_ai_checkpoint_entered)

	if _finish_line:
		if not _finish_line.finish_line_crossed.is_connected(_on_finish_line_crossed):
			_finish_line.finish_line_crossed.connect(_on_finish_line_crossed)
		if not _finish_line.ai_finish_line_crossed.is_connected(_on_ai_finish_line_crossed):
			_finish_line.ai_finish_line_crossed.connect(_on_ai_finish_line_crossed)

	_reset_state_values()
	if practice_mode:
		_begin_practice()
	else:
		start_countdown()


func set_player_display_name(display_name: String) -> void:
	var cleaned: String = display_name.strip_edges()
	_player_display_name = cleaned if not cleaned.is_empty() else "YOU"


func register_ai_karts(ai_karts: Array[AIKartController]) -> void:
	## Registers independent checkpoint/lap progress trackers for AI opponents.
	_ai_progress_map.clear()
	for ai in ai_karts:
		if not ai:
			continue
		var prog := AIRaceProgress.new(ai, total_laps, total_checkpoints)
		prog.state = "RACING" if state == RaceState.RACING else ("FINISHED" if state == RaceState.FINISHED else "COUNTDOWN")
		_ai_progress_map[ai.get_instance_id()] = prog
	ai_progress_updated.emit(get_ai_progress_snapshot())
	_recompute_and_emit_rankings(true)


func get_ai_progress(ai_kart: AIKartController) -> AIRaceProgress:
	if not ai_kart:
		return null
	return _ai_progress_map.get(ai_kart.get_instance_id(), null) as AIRaceProgress


func get_all_ai_progress() -> Array[AIRaceProgress]:
	var result: Array[AIRaceProgress] = []
	for key in _ai_progress_map:
		var prog := _ai_progress_map[key] as AIRaceProgress
		if prog:
			result.append(prog)
	return result


func get_ai_progress_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for prog in get_all_ai_progress():
		result.append(prog.to_dictionary())
	return result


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
			_ai_race_elapsed_time = race_time
			timer_updated.emit(race_time)
			_rank_update_timer += delta
			if _rank_update_timer >= _rank_update_interval:
				_rank_update_timer = 0.0
				_recompute_and_emit_rankings(false)
			if _go_timer > 0.0:
				_go_timer -= delta
				if _go_timer <= 0.0:
					countdown_changed.emit("", false)
		RaceState.FINISHED:
			# Keep race clock ticking for unfinished AI opponents without altering player's final race_time
			if _has_unfinished_ai():
				_ai_race_elapsed_time += delta
				_rank_update_timer += delta
				if _rank_update_timer >= _rank_update_interval:
					_rank_update_timer = 0.0
					_recompute_and_emit_rankings(false)
		_:
			pass


func _begin_race() -> void:
	state = RaceState.RACING
	_go_timer = go_display_duration
	if _kart:
		_kart.controls_enabled = true
	for prog in get_all_ai_progress():
		prog.state = "RACING"
	ai_progress_updated.emit(get_ai_progress_snapshot())
	_recompute_and_emit_rankings(true)
	countdown_changed.emit("GO!", true)
	race_state_changed.emit("RACING")
	race_started.emit()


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
	_ai_race_elapsed_time = 0.0
	_player_completed_laps = 0
	_player_finished = false
	_player_finish_time = -1.0
	_last_player_position = 1
	_rank_update_timer = 0.0
	_countdown_timer = 0.0
	_go_timer = 0.0
	_last_countdown_number = -1
	for prog in get_all_ai_progress():
		prog.reset()
	ai_progress_updated.emit(get_ai_progress_snapshot())
	_recompute_and_emit_rankings(true)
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
	_recompute_and_emit_rankings(true)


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
		_player_completed_laps = total_laps
		_player_finished = true
		_player_finish_time = race_time
		if _kart:
			_kart.controls_enabled = false
		_recompute_and_emit_rankings(true)
		countdown_changed.emit("", false)
		race_state_changed.emit("FINISHED")
		timer_updated.emit(race_time)
		race_finished.emit(race_time, current_lap)
	else:
		_player_completed_laps = current_lap
		current_lap += 1
		next_checkpoint_index = 0
		_recompute_and_emit_rankings(true)
		lap_changed.emit(current_lap, total_laps)
		checkpoint_changed.emit(next_checkpoint_index, total_checkpoints)
		if current_lap == total_laps:
			race_state_changed.emit("FINAL LAP")
		else:
			race_state_changed.emit("RACING")


func _has_unfinished_ai() -> bool:
	for prog in get_all_ai_progress():
		if not prog.finished:
			return true
	return false


func _on_ai_checkpoint_entered(index: int, ai_body: Node3D) -> void:
	# Allow unfinished AI opponents to complete their race even after the player finishes
	if state != RaceState.RACING and state != RaceState.FINISHED:
		return
	var prog := _ai_progress_map.get(ai_body.get_instance_id(), null) as AIRaceProgress
	if not prog:
		return
	if prog.on_checkpoint_entered(index):
		if debug_ai_logs:
			print("[AI CP PASS] %s -> CP %d/%d (L%d/%d, %.1f%%)" % [
				prog.racer_name, prog.next_checkpoint_index, prog.total_checkpoints,
				prog.current_lap, prog.total_laps, prog.progress_percent
			])
		ai_progress_updated.emit(get_ai_progress_snapshot())
		_recompute_and_emit_rankings(true)
	elif debug_ai_logs:
		print("[AI CP REJECT] %s hit CP %d (expected %d, state=%s)" % [
			prog.racer_name, index, prog.next_checkpoint_index, prog.state
		])


func _on_ai_finish_line_crossed(ai_body: Node3D) -> void:
	# Allow unfinished AI opponents to cross the finish line even after the player finishes
	if state != RaceState.RACING and state != RaceState.FINISHED:
		return
	var prog := _ai_progress_map.get(ai_body.get_instance_id(), null) as AIRaceProgress
	if not prog:
		return
	var elapsed_for_ai: float = _ai_race_elapsed_time if state == RaceState.FINISHED else race_time
	if not prog.on_finish_line_crossed(elapsed_for_ai):
		if debug_ai_logs:
			print("[AI FINISH REJECT] %s crossed finish early (CP %d/%d)" % [
				prog.racer_name, prog.next_checkpoint_index, prog.total_checkpoints
			])
		return
	ai_progress_updated.emit(get_ai_progress_snapshot())
	_recompute_and_emit_rankings(true)
	if prog.finished:
		if prog.ai_kart:
			prog.ai_kart.controls_enabled = false
			prog.ai_kart.current_speed = 0.0
		if debug_ai_logs:
			print("[AI FINISHED] %s completed all %d laps in %.3fs" % [
				prog.racer_name, prog.total_laps, prog.finish_time
			])
		ai_race_finished.emit(prog.racer_name, prog.finish_time)
	else:
		if debug_ai_logs:
			print("[AI LAP] %s completed lap %d/%d" % [
				prog.racer_name, prog.completed_laps, prog.total_laps
			])
		ai_lap_completed.emit(prog.racer_name, prog.completed_laps, prog.total_laps)


func get_rankings() -> Array[Dictionary]:
	## Returns deterministic sorted race standings (position 1..N).
	return _compute_rankings()


func get_player_position() -> int:
	return _last_player_position


func get_total_racers() -> int:
	return 1 + _ai_progress_map.size()


func _dist_to_next_target(racer_node: Node3D, cp_index: int) -> float:
	if not racer_node:
		return 99999.0
	if cp_index < _checkpoints.size() and _checkpoints[cp_index]:
		return racer_node.global_position.distance_to(_checkpoints[cp_index].global_position)
	if _finish_line:
		return racer_node.global_position.distance_to(_finish_line.global_position)
	return 99999.0


func _compute_rankings() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var total_req: int = maxi(1, total_laps * maxi(1, total_checkpoints))

	# Player entry
	var p_total_cp: int = _player_completed_laps * total_checkpoints + next_checkpoint_index
	var p_pct: float = 100.0 if _player_finished else clampf((float(p_total_cp) / float(total_req)) * 100.0, 0.0, 99.9)
	var p_state: String = "FINISHED" if _player_finished else ("RACING" if state == RaceState.RACING else "COUNTDOWN")
	entries.append({
		"racer_id": "player",
		"name": _player_display_name,
		"racer_type": "PLAYER",
		"current_lap": current_lap,
		"total_laps": total_laps,
		"completed_laps": _player_completed_laps,
		"checkpoint_index": next_checkpoint_index,
		"total_checkpoints": total_checkpoints,
		"progress_percent": p_pct,
		"state": p_state,
		"finished": _player_finished,
		"finish_time": _player_finish_time,
		"dist_to_next": _dist_to_next_target(_kart, next_checkpoint_index),
		"sort_order": 0,
	})

	# AI opponent entries
	var order_idx: int = 1
	for prog in get_all_ai_progress():
		entries.append({
			"racer_id": prog.ai_id,
			"name": prog.racer_name,
			"racer_type": "AI",
			"current_lap": prog.current_lap,
			"total_laps": prog.total_laps,
			"completed_laps": prog.completed_laps,
			"checkpoint_index": prog.next_checkpoint_index,
			"total_checkpoints": prog.total_checkpoints,
			"progress_percent": 100.0 if prog.finished else prog.progress_percent,
			"state": prog.state,
			"finished": prog.finished,
			"finish_time": prog.finish_time,
			"dist_to_next": _dist_to_next_target(prog.ai_kart, prog.next_checkpoint_index),
			"sort_order": order_idx,
		})
		order_idx += 1

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_fin: bool = bool(a["finished"])
		var b_fin: bool = bool(b["finished"])
		if a_fin != b_fin:
			return a_fin
		if a_fin and b_fin:
			var ft_a: float = float(a["finish_time"])
			var ft_b: float = float(b["finish_time"])
			if not is_equal_approx(ft_a, ft_b):
				return ft_a < ft_b
			return int(a["sort_order"]) < int(b["sort_order"])
		var laps_a: int = int(a["completed_laps"])
		var laps_b: int = int(b["completed_laps"])
		if laps_a != laps_b:
			return laps_a > laps_b
		var cp_a: int = int(a["checkpoint_index"])
		var cp_b: int = int(b["checkpoint_index"])
		if cp_a != cp_b:
			return cp_a > cp_b
		# Before GO (IDLE/COUNTDOWN), preserve exact starting grid order (P1..P4).
		if state == RaceState.COUNTDOWN or state == RaceState.IDLE:
			return int(a["sort_order"]) < int(b["sort_order"])
		var dist_a: float = float(a["dist_to_next"])
		var dist_b: float = float(b["dist_to_next"])
		# Tiny hysteresis (0.25m) prevents flicker on side-by-side dead heats
		if absf(dist_a - dist_b) > 0.25:
			return dist_a < dist_b
		return int(a["sort_order"]) < int(b["sort_order"])
	)

	for i in entries.size():
		entries[i]["position"] = i + 1
	return entries


func _recompute_and_emit_rankings(force: bool) -> void:
	var ranked: Array[Dictionary] = _compute_rankings()
	var new_pos: int = 1
	for r in ranked:
		if str(r["racer_type"]) == "PLAYER":
			new_pos = int(r["position"])
			break

	var changed: bool = force or (new_pos != _last_player_position) or (ranked.size() != _last_rankings.size())
	if not changed:
		for i in ranked.size():
			if str(ranked[i]["racer_id"]) != str(_last_rankings[i]["racer_id"]):
				changed = true
				break
			if int(ranked[i]["checkpoint_index"]) != int(_last_rankings[i]["checkpoint_index"]):
				changed = true
				break
			if bool(ranked[i]["finished"]) != bool(_last_rankings[i]["finished"]):
				changed = true
				break

	_last_player_position = new_pos
	_last_rankings = ranked
	if changed:
		rankings_updated.emit(ranked, new_pos, ranked.size())
