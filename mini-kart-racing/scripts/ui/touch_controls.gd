extends CanvasLayer
class_name TouchControls
## Manages all on-screen multitouch racing buttons and forwards transitions
## safely into Godot's Input Map without interfering with keyboard input.

@export_group("Safe Area Margins")
@export var base_margin_left: int = 44
@export var base_margin_top: int = 24
@export var base_margin_right: int = 44
@export var base_margin_bottom: int = 30

@onready var _margin_container: MarginContainer = $MarginContainer

var _buttons: Array[TouchActionButton] = []
var _touch_pressed_actions: Dictionary = {}


func _ready() -> void:
	_collect_buttons(self)
	for btn in _buttons:
		if not btn.action_state_changed.is_connected(_on_button_action_changed):
			btn.action_state_changed.connect(_on_button_action_changed)
	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(apply_safe_area_margins):
		vp.size_changed.connect(apply_safe_area_margins)
	apply_safe_area_margins()


func apply_safe_area_margins() -> void:
	## Keeps left/right touch clusters inside visible screen bounds & Android cutouts.
	if not _margin_container:
		return
	var insets := _get_safe_area_canvas_insets()
	_margin_container.add_theme_constant_override("margin_left", base_margin_left + int(ceil(insets.x)))
	_margin_container.add_theme_constant_override("margin_top", base_margin_top + int(ceil(insets.y)))
	_margin_container.add_theme_constant_override("margin_right", base_margin_right + int(ceil(insets.z)))
	_margin_container.add_theme_constant_override("margin_bottom", base_margin_bottom + int(ceil(insets.w)))


func _get_safe_area_canvas_insets() -> Vector4:
	# Returns Vector4(left, top, right, bottom) in viewport canvas coordinates.
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var win_size := Vector2(DisplayServer.window_get_size())
	if win_size.x <= 1.0 or win_size.y <= 1.0:
		return Vector4.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var win_pos := Vector2(DisplayServer.window_get_position())
	var left_px: float = maxf(0.0, float(safe.position.x) - win_pos.x)
	var top_px: float = maxf(0.0, float(safe.position.y) - win_pos.y)
	var right_px: float = maxf(0.0, (win_pos.x + win_size.x) - float(safe.end.x))
	var bottom_px: float = maxf(0.0, (win_pos.y + win_size.y) - float(safe.end.y))
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var scale_x: float = vp_size.x / win_size.x
	var scale_y: float = vp_size.y / win_size.y
	return Vector4(left_px * scale_x, top_px * scale_y, right_px * scale_x, bottom_px * scale_y)


func _collect_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is TouchActionButton:
			_buttons.append(child as TouchActionButton)
		_collect_buttons(child)


func _on_button_action_changed(action_name: StringName, is_pressed: bool) -> void:
	if action_name.is_empty() or not InputMap.has_action(action_name):
		return
	if is_pressed:
		_touch_pressed_actions[action_name] = true
		Input.action_press(action_name)
	else:
		if _touch_pressed_actions.get(action_name, false):
			_touch_pressed_actions.erase(action_name)
			Input.action_release(action_name)


func set_controls_visible(should_show: bool) -> void:
	visible = should_show
	if not should_show:
		release_all()


func release_all() -> void:
	## Releases every button and action currently pressed via touch.
	for btn in _buttons:
		btn.force_release()
	var keys := _touch_pressed_actions.keys()
	for action_name in keys:
		if InputMap.has_action(action_name):
			Input.action_release(action_name)
	_touch_pressed_actions.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		release_all()
