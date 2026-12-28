extends Node3D
class_name GarageScene
## 3D toy workshop kart showroom with turntable rotation and live paint preview.

@onready var _turntable: Node3D = $Showroom/Turntable
@onready var _kart: Node3D = $Showroom/Turntable/Kart
@onready var _margin: MarginContainer = $UI/MarginContainer
@onready var _back_btn: Button = $UI/MarginContainer/VBox/Header/BackButton
@onready var _rot_left_btn: Button = $UI/MarginContainer/VBox/Body/LeftArea/RotateBar/RotateLeftButton
@onready var _rot_right_btn: Button = $UI/MarginContainer/VBox/Body/LeftArea/RotateBar/RotateRightButton
@onready var _auto_spin_check: CheckButton = $UI/MarginContainer/VBox/Body/LeftArea/RotateBar/AutoSpinCheck
@onready var _kart_name_label: Label = $UI/MarginContainer/VBox/Body/SidePanel/VBox/KartNameLabel
@onready var _kart_desc_label: Label = $UI/MarginContainer/VBox/Body/SidePanel/VBox/KartDescLabel
@onready var _color_name_label: Label = $UI/MarginContainer/VBox/Body/SidePanel/VBox/ColorNameLabel
@onready var _swatch_grid: GridContainer = $UI/MarginContainer/VBox/Body/SidePanel/VBox/ColorGrid

var _dragging: bool = false
var _drag_touch_index: int = -1
var _last_drag_x: float = 0.0
var _auto_spin: bool = true
var _swatch_buttons: Array[Button] = []


func _ready() -> void:
	GameData.apply_graphics_to_scene(self)
	_setup_kart_info()
	_build_color_swatches()
	_refresh_preview()

	if not _back_btn.pressed.is_connected(_on_back_pressed):
		_back_btn.pressed.connect(_on_back_pressed)
	if not _rot_left_btn.pressed.is_connected(_on_rotate_left):
		_rot_left_btn.pressed.connect(_on_rotate_left)
	if not _rot_right_btn.pressed.is_connected(_on_rotate_right):
		_rot_right_btn.pressed.connect(_on_rotate_right)
	_auto_spin_check.button_pressed = _auto_spin
	if not _auto_spin_check.toggled.is_connected(_on_auto_spin_toggled):
		_auto_spin_check.toggled.connect(_on_auto_spin_toggled)

	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	SafeAreaHelper.apply_margins(_margin, get_viewport(), 44, 24, 44, 24)


func _setup_kart_info() -> void:
	var kart_entry: Dictionary = GameData.KARTS[0]
	_kart_name_label.text = str(kart_entry["name"])
	_kart_desc_label.text = str(kart_entry["description"])


func _build_color_swatches() -> void:
	for child in _swatch_grid.get_children():
		child.queue_free()
	_swatch_buttons.clear()

	for entry in GameData.COLOR_PALETTE:
		var hex: String = str(entry["hex"])
		var color_name: String = str(entry["name"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(104, 52)
		btn.tooltip_text = color_name
		btn.text = color_name.split(" ")[1] if color_name.contains(" ") else color_name
		btn.set_meta("color_hex", hex)

		var style := StyleBoxFlat.new()
		style.bg_color = Color.from_string(hex, Color.RED)
		style.corner_radius_top_left = 12
		style.corner_radius_top_right = 12
		style.corner_radius_bottom_right = 12
		style.corner_radius_bottom_left = 12
		style.border_width_left = 3
		style.border_width_top = 3
		style.border_width_right = 3
		style.border_width_bottom = 3
		style.border_color = Color(1, 1, 1, 0.7)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		btn.add_theme_stylebox_override("pressed", style)
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		btn.add_theme_constant_override("outline_size", 4)
		btn.add_theme_font_size_override("font_size", 16)

		btn.pressed.connect(func() -> void: select_color(hex))
		_swatch_grid.add_child(btn)
		_swatch_buttons.append(btn)


func select_color(hex: String) -> void:
	GameData.set_selected_color(hex)
	_refresh_preview()


func _refresh_preview() -> void:
	GameData.apply_kart_color(_kart)
	_color_name_label.text = "Paint: %s" % GameData.get_selected_color_name()
	for btn in _swatch_buttons:
		var style := btn.get_theme_stylebox("normal") as StyleBoxFlat
		if not style:
			continue
		var is_sel: bool = str(btn.get_meta("color_hex", "")).to_lower() == GameData.selected_color_hex.to_lower()
		style.border_color = Color(1, 0.96, 0.25, 1) if is_sel else Color(1, 1, 1, 0.55)
		style.border_width_left = 5 if is_sel else 2
		style.border_width_top = 5 if is_sel else 2
		style.border_width_right = 5 if is_sel else 2
		style.border_width_bottom = 5 if is_sel else 2


func _process(delta: float) -> void:
	if _auto_spin and not _dragging:
		_turntable.rotation.y += delta * 0.45


func _unhandled_input(event: InputEvent) -> void:
	# Track single touch finger on mobile; ignore emulated mouse events to avoid double-rotation.
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _drag_touch_index == -1:
			_drag_touch_index = t.index
			_dragging = true
			_last_drag_x = t.position.x
		elif not t.pressed and t.index == _drag_touch_index:
			_drag_touch_index = -1
			_dragging = false
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _dragging and d.index == _drag_touch_index:
			_turntable.rotation.y += d.relative.x * 0.01
	elif event is InputEventMouseButton:
		if _drag_touch_index != -1 or OS.has_feature("mobile"):
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_x = mb.position.x
	elif event is InputEventMouseMotion and _dragging:
		if _drag_touch_index != -1 or OS.has_feature("mobile"):
			return
		var mm := event as InputEventMouseMotion
		_turntable.rotation.y += (mm.position.x - _last_drag_x) * 0.01
		_last_drag_x = mm.position.x


func _on_rotate_left() -> void:
	_turntable.rotation.y -= deg_to_rad(30.0)


func _on_rotate_right() -> void:
	_turntable.rotation.y += deg_to_rad(30.0)


func _on_auto_spin_toggled(enabled: bool) -> void:
	_auto_spin = enabled


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(GameData.MAIN_MENU_SCENE)
