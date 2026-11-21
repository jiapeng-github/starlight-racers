class_name RaceHUDSurface
extends Control

var skin := "cream"
var roundness := 24.0
var held := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://assets/shaders/race_hud_surface.gdshader")
	material = shader_material

func _ready() -> void:
	resized.connect(refresh)
	refresh()

func refresh() -> void:
	var colors: Array = {
		"cream": [Color("fffef6"),Color("fff0d4"),Color("dcb568")],
		"aqua": [Color("42e8eb"),Color("08a8c5"),Color("81fbef")],
		"gold": [Color("ffeb63"),Color("ffc21e"),Color("edb037")],
		"cooldown": [Color("e9e2cd"),Color("c6baa1"),Color("dbc48a")],
		"map": [Color("35576b"),Color("203f55"),Color("e3c47f")]
	}[skin]
	material.set_shader_parameter("panel_size",size)
	material.set_shader_parameter("radius",roundness)
	material.set_shader_parameter("top_color",colors[0])
	material.set_shader_parameter("bottom_color",colors[1])
	material.set_shader_parameter("edge_color",colors[2])
	material.set_shader_parameter("pressed",1.0 if held else 0.0)
	queue_redraw()

func set_state(next_skin: String, down: bool = false) -> void:
	if skin == next_skin and held == down: return
	skin = next_skin
	held = down
	refresh()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color.WHITE)
