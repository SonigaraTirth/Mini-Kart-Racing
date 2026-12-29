extends RefCounted
class_name AIRaceProgress
## Tracks independent sequential checkpoint, lap, progress percentage,
## and completion state for a single AI opponent kart.

var ai_id: String = ""
var racer_name: String = "Bot"
var ai_kart: AIKartController
var current_lap: int = 1
var total_laps: int = 3
var next_checkpoint_index: int = 0
var total_checkpoints: int = 0
var completed_checkpoints_total: int = 0
var completed_laps: int = 0
var progress_percent: float = 0.0
var finished: bool = false
var finish_time: float = -1.0
var state: String = "COUNTDOWN"


func _init(
	kart: AIKartController,
	p_total_laps: int,
	p_total_checkpoints: int
) -> void:
	ai_kart = kart
	ai_id = String(kart.name) if kart else "ai_unknown"
	racer_name = kart.racer_name if kart else "Bot"
	total_laps = maxi(1, p_total_laps)
	total_checkpoints = maxi(0, p_total_checkpoints)
	reset()


func reset() -> void:
	current_lap = 1
	next_checkpoint_index = 0
	completed_checkpoints_total = 0
	completed_laps = 0
	progress_percent = 0.0
	finished = false
	finish_time = -1.0
	state = "COUNTDOWN"


func on_checkpoint_entered(index: int) -> bool:
	## Accepts only the next sequential checkpoint while racing and unfinished.
	if state != "RACING" or finished:
		return false
	if index != next_checkpoint_index:
		return false
	next_checkpoint_index += 1
	completed_checkpoints_total += 1
	update_progress()
	return true


func on_finish_line_crossed(elapsed_race_time: float) -> bool:
	## Completes a lap only after every required checkpoint has been cleared.
	if state != "RACING" or finished:
		return false
	if total_checkpoints <= 0 or next_checkpoint_index < total_checkpoints:
		return false

	completed_laps += 1
	next_checkpoint_index = 0

	if completed_laps >= total_laps:
		finished = true
		finish_time = elapsed_race_time
		state = "FINISHED"
		current_lap = total_laps
		progress_percent = 100.0
	else:
		current_lap = completed_laps + 1
		update_progress()
	return true


func update_progress() -> void:
	var total_required: int = maxi(1, total_laps * maxi(1, total_checkpoints))
	if finished:
		progress_percent = 100.0
		return
	var fraction: float = float(completed_checkpoints_total) / float(total_required)
	progress_percent = clampf(fraction * 100.0, 0.0, 99.9)


func to_dictionary() -> Dictionary:
	return {
		"ai_id": ai_id,
		"name": racer_name,
		"current_lap": current_lap,
		"total_laps": total_laps,
		"checkpoint_index": next_checkpoint_index,
		"total_checkpoints": total_checkpoints,
		"completed_checkpoints": completed_checkpoints_total,
		"completed_laps": completed_laps,
		"progress_percent": progress_percent,
		"finished": finished,
		"finish_time": finish_time,
		"state": state,
	}
