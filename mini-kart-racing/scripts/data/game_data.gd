extends Node
## Autoload singleton managing local profile, kart customization, settings,
## game mode selection, and safe JSON persistence in user://save_data.json.

signal profile_updated()
signal settings_updated()

enum GameMode { QUICK_RACE, TIME_TRIAL, OFFLINE_PRACTICE }
enum AIDifficulty { EASY, MEDIUM, HARD }

const SAVE_PATH: String = "user://save_data.json"
const SAVE_VERSION: int = 1

const MAIN_MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const MODE_SELECT_SCENE: String = "res://scenes/ui/mode_selection.tscn"
const GARAGE_SCENE: String = "res://scenes/ui/garage.tscn"
const PROFILE_SCENE: String = "res://scenes/ui/profile.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/settings.tscn"
const GAME_SCENE: String = "res://scenes/game/game.tscn"

# Only real playable karts are listed.
const KARTS: Array[Dictionary] = [
	{
		"id": "classic_kart",
		"name": "Classic Toy Kart",
		"description": "Balanced arcade kart tuned for Beach Paradise.",
	}
]

# Colorful Toy Kart World paint palette.
const COLOR_PALETTE: Array[Dictionary] = [
	{"name": "Racing Red", "hex": "#eb2424"},
	{"name": "Sky Blue", "hex": "#1e90ff"},
	{"name": "Sunny Yellow", "hex": "#f9c80e"},
	{"name": "Mint Green", "hex": "#2ecc71"},
	{"name": "Tangerine", "hex": "#ff7f11"},
	{"name": "Berry Purple", "hex": "#9b59b6"},
]

const GRAPHICS_LABELS: Array[String] = ["Low", "Medium", "High"]
const AI_DIFFICULTY_LABELS: Array[String] = ["Easy", "Medium", "Hard"]
const AI_DIFFICULTY_DESCRIPTIONS: Array[String] = [
	"Relaxed opponents",
	"Balanced opponents",
	"Challenging opponents",
]

# Saved fields
var player_name: String = "Racer"
var selected_kart_id: String = "classic_kart"
var selected_color_hex: String = "#eb2424"
var total_races: int = 0
var completed_races: int = 0
var best_lap_time: float = -1.0
var best_time_trial: float = -1.0
var music_volume: float = 0.8
var sfx_volume: float = 0.85
var graphics_quality: int = 1 # 0=Low, 1=Medium, 2=High
var control_sensitivity: float = 1.0 # 0.6 .. 1.5
var ai_difficulty: int = AIDifficulty.MEDIUM # 0=Easy, 1=Medium, 2=Hard

# Runtime session mode
var current_mode: GameMode = GameMode.QUICK_RACE


func _ready() -> void:
	_ensure_audio_buses()
	load_data()
	apply_audio_settings()
	apply_graphics_to_viewport()


func _ensure_audio_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func get_selected_color() -> Color:
	return Color.from_string(selected_color_hex, Color(0.92, 0.14, 0.14, 1.0))


func get_selected_color_name() -> String:
	for entry in COLOR_PALETTE:
		if str(entry["hex"]).to_lower() == selected_color_hex.to_lower():
			return str(entry["name"])
	return "Custom"


func get_selected_kart_name() -> String:
	for entry in KARTS:
		if str(entry["id"]) == selected_kart_id:
			return str(entry["name"])
	return "Classic Toy Kart"


func get_mode_display_name(mode: GameMode = current_mode) -> String:
	match mode:
		GameMode.QUICK_RACE:
			return "Quick Race"
		GameMode.TIME_TRIAL:
			return "Time Trial"
		GameMode.OFFLINE_PRACTICE:
			return "Offline Practice"
	return "Quick Race"


func set_player_name(new_name: String) -> void:
	var cleaned: String = new_name.strip_edges()
	if cleaned.is_empty():
		cleaned = "Racer"
	player_name = cleaned.substr(0, 20)
	save_data()
	profile_updated.emit()


func set_selected_kart(kart_id: String) -> void:
	for entry in KARTS:
		if str(entry["id"]) == kart_id:
			selected_kart_id = kart_id
			save_data()
			profile_updated.emit()
			return


func set_selected_color(hex: String) -> void:
	if not Color.html_is_valid(hex):
		return
	selected_color_hex = hex.to_lower()
	save_data()
	profile_updated.emit()


func set_audio_volumes(music: float, sfx: float) -> void:
	music_volume = clampf(music, 0.0, 1.0)
	sfx_volume = clampf(sfx, 0.0, 1.0)
	apply_audio_settings()
	save_data()
	settings_updated.emit()


func set_graphics_quality(quality_index: int) -> void:
	graphics_quality = clampi(quality_index, 0, 2)
	apply_graphics_to_viewport()
	save_data()
	settings_updated.emit()


func set_control_sensitivity(value: float) -> void:
	control_sensitivity = clampf(value, 0.6, 1.5)
	save_data()
	settings_updated.emit()


func set_ai_difficulty(level: int) -> void:
	ai_difficulty = clampi(level, AIDifficulty.EASY, AIDifficulty.HARD)
	save_data()
	settings_updated.emit()


func get_ai_difficulty_label(level: int = ai_difficulty) -> String:
	return AI_DIFFICULTY_LABELS[clampi(level, 0, AI_DIFFICULTY_LABELS.size() - 1)]


func get_ai_difficulty_description(level: int = ai_difficulty) -> String:
	return AI_DIFFICULTY_DESCRIPTIONS[clampi(level, 0, AI_DIFFICULTY_DESCRIPTIONS.size() - 1)]


func record_race_started() -> void:
	total_races += 1
	save_data()
	profile_updated.emit()


func record_lap_time(lap_seconds: float) -> void:
	if is_nan(lap_seconds) or is_inf(lap_seconds) or lap_seconds <= 0.0:
		return
	if best_lap_time < 0.0 or lap_seconds < best_lap_time:
		best_lap_time = lap_seconds
		save_data()
		profile_updated.emit()


func record_race_completed(total_time: float, mode: GameMode) -> void:
	completed_races += 1
	if (
		mode == GameMode.TIME_TRIAL
		and not is_nan(total_time)
		and not is_inf(total_time)
		and total_time > 0.0
	):
		if best_time_trial < 0.0 or total_time < best_time_trial:
			best_time_trial = total_time
	save_data()
	profile_updated.emit()


static func format_time(seconds: float) -> String:
	## Shared mm:ss.mmm formatter. Returns "--:--.---" for missing/invalid records.
	if is_nan(seconds) or is_inf(seconds) or seconds < 0.0:
		return "--:--.---"
	var total_ms: int = int(round(seconds * 1000.0))
	var mins: int = total_ms / 60000
	var secs: int = (total_ms / 1000) % 60
	var ms: int = total_ms % 1000
	return "%02d:%02d.%03d" % [mins, secs, ms]


func apply_audio_settings() -> void:
	_set_bus_linear("Music", music_volume)
	_set_bus_linear("SFX", sfx_volume)


func _set_bus_linear(bus_name: String, linear_vol: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped: float = clampf(linear_vol, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.001)))


func apply_graphics_to_viewport() -> void:
	var vp := get_viewport()
	if not vp:
		return
	match graphics_quality:
		0: # Low
			vp.scaling_3d_scale = 0.75
		1: # Medium
			vp.scaling_3d_scale = 0.9
		2: # High
			vp.scaling_3d_scale = 1.0


func apply_graphics_to_scene(root_node: Node) -> void:
	## Applies shadow toggles safely to DirectionalLight3D nodes in the active scene.
	var shadows_on: bool = graphics_quality >= 1
	for node in root_node.find_children("*", "DirectionalLight3D", true, false):
		var light := node as DirectionalLight3D
		if light:
			light.shadow_enabled = shadows_on


func apply_kart_color(kart_node: Node3D, color: Color = Color(-1, -1, -1)) -> void:
	## Recolors the toy kart's primary body panels cleanly using duplicated materials.
	if not kart_node:
		return
	var target_color: Color = get_selected_color() if color.r < 0.0 else color
	var visuals_root: Node3D = kart_node.get_node_or_null("Visuals") as Node3D
	if not visuals_root:
		push_warning("GameData.apply_kart_color: Missing 'Visuals' node under '%s'." % kart_node.name)
		return
	var body_node_paths: Array[String] = [
		"Body/Chassis",
		"Body/Nose",
		"Body/LeftSidePod",
		"Body/RightSidePod",
		"Body/Spoiler/Wing",
	]
	for path in body_node_paths:
		var mesh_inst := visuals_root.get_node_or_null(path) as MeshInstance3D
		if not mesh_inst or not mesh_inst.mesh:
			continue
		var mat := mesh_inst.get_surface_override_material(0) as StandardMaterial3D
		if not mat:
			var base_mat := mesh_inst.mesh.surface_get_material(0) as StandardMaterial3D
			if base_mat:
				mat = base_mat.duplicate() as StandardMaterial3D
			else:
				mat = StandardMaterial3D.new()
			mesh_inst.set_surface_override_material(0, mat)
		mat.albedo_color = target_color


func save_data() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"player_name": player_name,
		"selected_kart_id": selected_kart_id,
		"selected_color_hex": selected_color_hex,
		"total_races": total_races,
		"completed_races": completed_races,
		"best_lap_time": best_lap_time,
		"best_time_trial": best_time_trial,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"graphics_quality": graphics_quality,
		"control_sensitivity": control_sensitivity,
		"ai_difficulty": ai_difficulty,
	}
	var json_str: String = JSON.stringify(data, "\t")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not file:
		push_warning("GameData: Could not open save file for writing: %s" % SAVE_PATH)
		return false
	file.store_string(json_str)
	file.close()
	return true


func load_data() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		_apply_defaults()
		save_data()
		return true

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		_apply_defaults()
		return false
	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("GameData: Corrupted save data; resetting to defaults.")
		_apply_defaults()
		save_data()
		return false

	var d: Dictionary = parsed
	player_name = str(d.get("player_name", "Racer")).strip_edges().substr(0, 20)
	if player_name.is_empty():
		player_name = "Racer"

	var loaded_kart := str(d.get("selected_kart_id", "classic_kart"))
	selected_kart_id = "classic_kart"
	for entry in KARTS:
		if str(entry["id"]) == loaded_kart:
			selected_kart_id = loaded_kart
			break

	var loaded_hex := str(d.get("selected_color_hex", "#eb2424"))
	if Color.html_is_valid(loaded_hex):
		selected_color_hex = loaded_hex.to_lower()
	else:
		selected_color_hex = "#eb2424"

	total_races = maxi(0, int(d.get("total_races", 0)))
	completed_races = maxi(0, int(d.get("completed_races", 0)))
	if completed_races > total_races:
		total_races = completed_races

	var raw_best_lap: float = float(d.get("best_lap_time", -1.0))
	best_lap_time = -1.0 if (is_nan(raw_best_lap) or is_inf(raw_best_lap) or raw_best_lap <= 0.0) else raw_best_lap

	var raw_best_trial: float = float(d.get("best_time_trial", -1.0))
	best_time_trial = -1.0 if (is_nan(raw_best_trial) or is_inf(raw_best_trial) or raw_best_trial <= 0.0) else raw_best_trial

	music_volume = clampf(float(d.get("music_volume", 0.8)), 0.0, 1.0)
	sfx_volume = clampf(float(d.get("sfx_volume", 0.85)), 0.0, 1.0)
	graphics_quality = clampi(int(d.get("graphics_quality", 1)), 0, 2)
	control_sensitivity = clampf(float(d.get("control_sensitivity", 1.0)), 0.6, 1.5)
	ai_difficulty = clampi(int(d.get("ai_difficulty", AIDifficulty.MEDIUM)), AIDifficulty.EASY, AIDifficulty.HARD)
	return true


func reset_all_data() -> void:
	_apply_defaults()
	apply_audio_settings()
	apply_graphics_to_viewport()
	save_data()
	profile_updated.emit()
	settings_updated.emit()


func _apply_defaults() -> void:
	player_name = "Racer"
	selected_kart_id = "classic_kart"
	selected_color_hex = "#eb2424"
	total_races = 0
	completed_races = 0
	best_lap_time = -1.0
	best_time_trial = -1.0
	music_volume = 0.8
	sfx_volume = 0.85
	graphics_quality = 1
	control_sensitivity = 1.0
	ai_difficulty = AIDifficulty.MEDIUM
