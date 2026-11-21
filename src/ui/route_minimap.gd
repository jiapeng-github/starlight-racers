class_name RouteMinimap
extends Control
var session: RaceSession
var minimum := Vector2.ZERO
var span := Vector2.ONE
var route := PackedVector2Array()
var background: RaceHUDSurface

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	background = RaceHUDSurface.new()
	background.skin = "map"
	background.roundness = 24
	add_child(background)
	background.show_behind_parent = true
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_rebuild_route)
	minimum = Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for point in session.track.points:
		var flat := Vector2(point.x, point.z)
		minimum = minimum.min(flat)
		maximum = maximum.max(flat)
	span = maximum - minimum
	_rebuild_route()

func _rebuild_route() -> void:
	route.clear()
	for point in session.track.points:
		route.append(_project(point))
	route.append(route[0])

func _project(point: Vector3) -> Vector2:
	var factor := minf((size.x - 32) / span.x, (size.y - 32) / span.y)
	return (Vector2(point.x, point.z) - minimum - span / 2) * factor + size / 2

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if route.is_empty(): return
	draw_polyline(route, Color("b9e5ec"), 3, true)
	draw_circle(route[0], 4, Color.WHITE)
	for opponent in session.opponents:
		if opponent.finish_time >= 0: continue
		draw_circle(_project(opponent.global_position), 3.5, opponent.racer_color)
	draw_circle(_project(session.car.global_position), 4, Color("54dfff"))
	draw_arc(_project(session.car.global_position), 5, 0, TAU, 20, Color.WHITE, 1.5, true)
