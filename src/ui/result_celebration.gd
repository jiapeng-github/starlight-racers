class_name ResultCelebration
extends Control
## Decoration only. Placement and vehicle-name text are real labels in RaceResults.
## Keep the upper-left medal area and the bottom 32 px available for those labels.
const BACKDROP := preload("res://assets/ui/results/celebration-stage.svg")
const TROPHY := preload("res://assets/ui/results/trophy.svg")
const STAR := preload("res://assets/ui/garage-redesign/star-orbit.svg")
const COMET := preload("res://assets/garage_v3/car-0.png")
const ROVER := preload("res://assets/garage_v3/car-1.png")

var friendly := true
var place := 1
var vehicle_id := "comet"
var car_image: TextureRect
var emblem: TextureRect

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE

func setup(data: Dictionary) -> void:
	friendly = bool(data.get("friendly", true))
	place = int(data.get("place", 1))
	vehicle_id = str(data.get("vehicle_id", "comet"))
	# Older saved summaries have a localized vehicle name but no stable ID.
	if not data.has("vehicle_id") and str(data.get("vehicle", "")).contains("探险"):
		vehicle_id = "rover"
	_refresh_art()

func set_result(data: Dictionary) -> void:
	setup(data)

func _ready() -> void:
	car_image = _image("VehicleHero")
	emblem = _image("CelebrationEmblem")
	resized.connect(_layout)
	_refresh_art()

func _image(node_name: String) -> TextureRect:
	var image := TextureRect.new()
	image.name = node_name
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(image)
	return image

func _refresh_art() -> void:
	if not car_image:
		return
	car_image.texture = ROVER if vehicle_id == "rover" else COMET
	emblem.texture = TROPHY if friendly and place == 1 else STAR
	_layout()

func _layout() -> void:
	if not car_image or size.x <= 0.0 or size.y <= 0.0:
		return
	var image_ratio := car_image.texture.get_width() / float(car_image.texture.get_height())
	var car_width := minf(size.x * 0.94, maxf(1.0, size.y - 54.0) * image_ratio)
	var car_height := car_width / image_ratio
	car_image.position = Vector2((size.x - car_width) * 0.5, size.y - 42.0 - car_height)
	car_image.size = Vector2(car_width, car_height)
	var emblem_size := clampf(minf(size.x, size.y) * 0.19, 35.0, 82.0)
	var inset := 16.0 if size.x >= 360.0 else 11.0
	emblem.position = Vector2(size.x - emblem_size - inset, inset)
	emblem.size = Vector2(emblem_size, emblem_size)
	queue_redraw()

func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 72:
		var angle := TAU * i / 72.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, color)

func _ellipse_line(center: Vector2, radius: Vector2, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in 73:
		var angle := TAU * i / 72.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_polyline(points, color, width, true)

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	draw_texture_rect(BACKDROP, Rect2(Vector2.ZERO, size), false)
	# The podium follows the actual thumbnail bounds at every aspect ratio.
	var center := Vector2(size.x * 0.5, size.y - 57.0)
	var ring := Vector2(size.x * 0.44, minf(20.0, size.y * 0.067))
	_ellipse(center + Vector2(0, 2), ring + Vector2(3, 0), Color(0.01, 0.06, 0.11, 0.32))
	_ellipse(center, ring, Color("24556a"))
	_ellipse_line(center, ring, Color("d9ba70"), 1.8)
	_ellipse_line(center - Vector2(0, 1), ring - Vector2(6, 3), Color(0.41, 0.91, 0.92, 0.36), 1.0)
	_ellipse(center - Vector2(0, 4), ring * Vector2(0.78, 0.53), Color(0.015, 0.06, 0.09, 0.30))
	# The name area is intentionally quiet; no image-baked words or reward claims.
	draw_line(Vector2(size.x * 0.25, size.y - 30.0), Vector2(size.x * 0.75, size.y - 30.0), Color(0.72, 0.88, 0.88, 0.13), 1.0, true)
