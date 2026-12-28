extends PanelContainer
class_name TouchActionButton
## Responsive multi-touch button that tracks individual touch pointer indices
## (and left mouse button for desktop testing) to prevent stuck or stolen inputs.

signal action_state_changed(action_name: StringName, is_pressed: bool)

@export var action_name: StringName = &""
@export var normal_color: Color = Color(0.08, 0.14, 0.24, 0.68)
@export var pressed_color: Color = Color(0.22, 0.62, 0.96, 0.88)
@export var border_color: Color = Color(0.92, 0.96, 1.0, 0.72)
## Extra pixel margin around the button rect before a dragged finger releases it.
@export var drag_margin: float = 18.0

var is_held: bool = false
var _active_touches: Array[int] = []
var _mouse_held: bool = false
var _stylebox: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_stylebox = StyleBoxFlat.new()
	_stylebox.bg_color = normal_color
	_stylebox.border_color = border_color
	_stylebox.border_width_left = 3
	_stylebox.border_width_top = 3
	_stylebox.border_width_right = 3
	_stylebox.border_width_bottom = 3
	_stylebox.corner_radius_top_left = 18
	_stylebox.corner_radius_top_right = 18
	_stylebox.corner_radius_bottom_right = 18
	_stylebox.corner_radius_bottom_left = 18
	add_theme_stylebox_override("panel", _stylebox)
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	pivot_offset = size * 0.5


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _point_in_bounds(touch.position, 0.0):
				if not _active_touches.has(touch.index):
					_active_touches.append(touch.index)
					_sync_pressed_state()
		else:
			if _active_touches.has(touch.index):
				_active_touches.erase(touch.index)
				_sync_pressed_state()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		var inside := _point_in_bounds(drag.position, drag_margin)
		if inside and not _active_touches.has(drag.index):
			return # Do not hijack touches started outside this button.
		if not inside and _active_touches.has(drag.index):
			_active_touches.erase(drag.index)
			_sync_pressed_state()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if _point_in_bounds(mb.position, 0.0):
				_mouse_held = true
				_sync_pressed_state()
		elif _mouse_held:
			_mouse_held = false
			_sync_pressed_state()


func force_release() -> void:
	## Immediately clears all active pointers and emits released if held.
	_active_touches.clear()
	_mouse_held = false
	_sync_pressed_state()


func _point_in_bounds(pos: Vector2, margin: float) -> bool:
	var rect := get_global_rect().grow(margin)
	return rect.has_point(pos)


func _sync_pressed_state() -> void:
	var now_held: bool = (not _active_touches.is_empty()) or _mouse_held
	if now_held == is_held:
		return
	is_held = now_held
	if _stylebox:
		_stylebox.bg_color = pressed_color if is_held else normal_color
	scale = Vector2(0.95, 0.95) if is_held else Vector2.ONE
	pivot_offset = size * 0.5
	if not action_name.is_empty():
		action_state_changed.emit(action_name, is_held)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		force_release()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		force_release()
