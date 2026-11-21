class_name DeviceLayout
extends RefCounted

## All returned rectangles are in logical viewport coordinates, not device pixels.
static func compute(view_size: Vector2, safe: Rect2, control_scale: float = 1.0) -> Dictionary:
	var bounds := Rect2(Vector2.ZERO, view_size)
	var usable := safe.intersection(bounds)
	if not usable.has_area():
		usable = bounds
	var unit := clampf(minf(usable.size.x / 1280.0, usable.size.y / 720.0), 0.5, 1.25)
	var margin := 24.0 * unit
	var touch_size := clampf(126.0 * unit * control_scale, 64.0, 164.0)
	var gap := 16.0 * unit
	var bottom := usable.end.y - margin
	var boost_size := touch_size * 1.10
	var secondary := maxf(60.0, 68.0 * unit)
	var pause_size := maxf(60.0, 68.0 * unit)
	var map_size := 142.0 * unit
	var boost := Rect2(Vector2(usable.end.x-margin-boost_size,bottom-boost_size),Vector2.ONE*boost_size)
	var speed_height := maxf(48,64*unit)
	return {
		"safe": usable, "unit": unit,
		"left": Rect2(Vector2(usable.position.x+margin,bottom-touch_size),Vector2.ONE*touch_size),
		"right": Rect2(Vector2(usable.position.x+margin+touch_size+gap,bottom-touch_size),Vector2.ONE*touch_size),
		"boost": boost,
		"pause": Rect2(Vector2(usable.end.x-margin-pause_size,usable.position.y+margin+12*unit),Vector2.ONE*pause_size),
		"rescue": Rect2(Vector2(boost.position.x-gap-secondary,bottom-secondary-8*unit),Vector2.ONE*secondary),
		"info": Rect2(usable.position+Vector2.ONE*margin,Vector2(440*unit,maxf(60,96*unit))),
		"minimap": Rect2(Vector2(usable.end.x-margin-pause_size-gap-map_size,usable.position.y+margin),Vector2.ONE*map_size),
		"sector": Rect2(Vector2(usable.get_center().x-maxf(192*unit,128)*.5,usable.position.y+margin),Vector2(maxf(192*unit,128),maxf(40,52*unit))),
		"speed": Rect2(Vector2(boost.end.x-maxf(164*unit,126),boost.position.y-speed_height-12*unit),Vector2(maxf(164*unit,126),speed_height)),
	}

static func safe_rect(viewport: Viewport) -> Rect2:
	var logical := viewport.get_visible_rect()
	if not OS.has_feature("mobile"):
		return logical
	var physical := Rect2(DisplayServer.get_display_safe_area())
	if not physical.has_area():
		return logical
	# Safe area uses screen pixels. get_screen_transform includes window/content scaling.
	return viewport.get_screen_transform().affine_inverse() * physical

