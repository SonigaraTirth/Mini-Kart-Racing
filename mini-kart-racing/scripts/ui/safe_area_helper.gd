extends RefCounted
class_name SafeAreaHelper
## Shared helper converting Android display cutout safe-area insets
## into viewport canvas coordinates for MarginContainer nodes.


static func apply_margins(
	margin_container: MarginContainer,
	viewport: Viewport,
	base_left: int = 44,
	base_top: int = 24,
	base_right: int = 44,
	base_bottom: int = 24
) -> void:
	if not margin_container or not viewport:
		return
	var insets := Vector4.ZERO
	if OS.has_feature("mobile"):
		var win_size := Vector2(DisplayServer.window_get_size())
		if win_size.x > 1.0 and win_size.y > 1.0:
			var safe: Rect2i = DisplayServer.get_display_safe_area()
			if safe.size.x > 0 and safe.size.y > 0:
				var win_pos := Vector2(DisplayServer.window_get_position())
				var left_px: float = maxf(0.0, float(safe.position.x) - win_pos.x)
				var top_px: float = maxf(0.0, float(safe.position.y) - win_pos.y)
				var right_px: float = maxf(0.0, (win_pos.x + win_size.x) - float(safe.end.x))
				var bottom_px: float = maxf(0.0, (win_pos.y + win_size.y) - float(safe.end.y))
				var vp_size: Vector2 = viewport.get_visible_rect().size
				var sx: float = vp_size.x / win_size.x
				var sy: float = vp_size.y / win_size.y
				insets = Vector4(left_px * sx, top_px * sy, right_px * sx, bottom_px * sy)
	margin_container.add_theme_constant_override("margin_left", base_left + int(ceil(insets.x)))
	margin_container.add_theme_constant_override("margin_top", base_top + int(ceil(insets.y)))
	margin_container.add_theme_constant_override("margin_right", base_right + int(ceil(insets.z)))
	margin_container.add_theme_constant_override("margin_bottom", base_bottom + int(ceil(insets.w)))
