class_name GarageSurface
extends Control
## A live vector-like skin behind real controls; dimensions stay in logical UI pixels.
const BLEED := 12.0
const SHADER = preload("res://assets/ui/garage-redesign/surface.gdshader")
var skin := "cream"
var shader: ShaderMaterial
var rounded_radius := -1.0
var _bound_button: Button
var _normal_skin := "cream"
var _selected_skin := ""
var _hovered := false
var _pressing := false

static func attach(target: Control, kind: String = "cream") -> GarageSurface:
	var existing := target.get_node_or_null("ConceptSurface") as GarageSurface
	if existing:
		existing.set_skin(kind)
		return existing
	var surface := GarageSurface.new()
	surface.name = "ConceptSurface"
	surface.skin = kind
	target.add_child(surface)
	target.move_child(surface, 0)
	surface.show_behind_parent = true
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.offset_left = -BLEED
	surface.offset_top = -BLEED
	surface.offset_right = BLEED
	surface.offset_bottom = BLEED
	return surface

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	shader = ShaderMaterial.new()
	shader.shader = SHADER
	material = shader
	resized.connect(_update_size)
	set_skin(skin)
	_update_size()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

func _update_size() -> void:
	if shader:
		shader.set_shader_parameter("rect_size", size)
		shader.set_shader_parameter("bleed", BLEED)
	queue_redraw()

func set_skin(kind: String) -> void:
	skin = kind
	if not shader: return
	var top := Color("fffdf6")
	var bottom := Color("fff2da")
	var edge := Color("dfb465")
	var inner := Color("fffef7")
	var glow := Color(1.0, .73, .16, .12)
	var shadow := Color(.25, .18, .09, .15)
	var radius := 30.0
	var direction := Vector2(0,1)
	var decoration := 0
	var edge_width := 1.2
	var inner_width := 1.0
	match kind:
		"cream":
			decoration = 2
			radius = 34
			edge = Color("dba43d")
			edge_width = 2.0
			inner_width = 1.2
			glow = Color(1.0,.73,.16,.16)
		"gold":
			top = Color("ffe14c")
			bottom = Color("ffc31c")
			edge = Color("ffd547")
			inner = Color("fffdeb")
			glow = Color(1.0, .73, .10, .62)
			shadow = Color(.79, .42, .04, .18)
			radius = 100
			decoration = 1
			inner_width = 1.5
		"cyan":
			top = Color("16c9e7")
			bottom = Color("0094c0")
			edge = Color("24ecfb")
			inner = Color("edffff")
			glow = Color(.04, .91, 1.0, .60)
			shadow = Color(.04, .45, .56, .18)
			radius = 100
		"tile":
			top = Color(.75,.79,.81,.90)
			bottom = Color(1.0,.96,.88,.97)
			edge = Color("fffbef")
			inner = Color(.95,.90,.79,.7)
			glow = Color(1.0,.80,.42,.16)
			direction = Vector2(.7,.6)
			radius = 24
			edge_width = 1.7
		"tile_selected":
			top = Color(.15,.40,.55,.94)
			bottom = Color(.93,.98,.99,.97)
			edge = Color("22f4ff")
			inner = Color("eaffff")
			glow = Color(.0,.88,1.0,.72)
			shadow = Color(.02,.47,.60,.18)
			direction = Vector2(.72,.68)
			radius = 24
			edge_width = 1.8
			inner_width = 1.3
		"header":
			top = Color("173c65")
			bottom = Color("00647b")
			edge = Color("f2cc72")
			inner = Color(.46,.80,.82,.40)
			glow = Color(1.0,.73,.16,.08)
			shadow = Color(.03,.14,.20,.24)
			radius = 100
		"circle":
			top = Color("ffffff")
			bottom = Color("fff6e2")
			edge = Color("eee1c7")
			inner = Color("ffffff")
			glow = Color(1.0,.83,.46,.08)
			radius = 100
		"map":
			top = Color("2a7b9f")
			bottom = Color("135978")
			edge = Color("bce7eb")
			inner = Color(.6,.9,1.0,.20)
			glow = Color(0,0,0,0)
			radius = 14
		"quiet":
			top = Color("fffdf6")
			bottom = Color("fff5e5")
			edge = Color("e7d9c3")
			inner = Color(1,1,1,.70)
			glow = Color(0,0,0,0)
			shadow = Color(.3,.2,.1,.06)
			radius = 100
	shader.set_shader_parameter("top_color",top)
	shader.set_shader_parameter("bottom_color",bottom)
	shader.set_shader_parameter("edge_color",edge)
	shader.set_shader_parameter("inner_color",inner)
	shader.set_shader_parameter("glow_color",glow)
	shader.set_shader_parameter("shadow_color",shadow)
	shader.set_shader_parameter("radius",rounded_radius if rounded_radius >= 0 else radius)
	shader.set_shader_parameter("gradient_direction",direction)
	shader.set_shader_parameter("decoration",decoration)
	shader.set_shader_parameter("edge_width",edge_width)
	shader.set_shader_parameter("inner_width",inner_width)

func set_radius(value: float) -> void:
	rounded_radius = value
	if shader: shader.set_shader_parameter("radius",value)

func bind_button(button: Button, normal_skin: String, selected_skin: String = "") -> void:
	_bound_button = button
	_normal_skin = normal_skin
	_selected_skin = selected_skin
	button.mouse_entered.connect(func(): _hovered = true; _update_button())
	button.mouse_exited.connect(func(): _hovered = false; _update_button())
	button.button_down.connect(func(): _pressing = true; _update_button())
	button.button_up.connect(func(): _pressing = false; _update_button())
	button.toggled.connect(func(_selected: bool): _update_button())
	_update_button()

func sync_button() -> void:
	# Call after set_pressed_no_signal(), which intentionally skips Button.toggled.
	_update_button()

func _update_button() -> void:
	if not is_instance_valid(_bound_button): return
	var chosen := _selected_skin if _bound_button.button_pressed and not _selected_skin.is_empty() else _normal_skin
	set_skin(chosen)
	if shader:
		shader.set_shader_parameter("hover_amount",1.0 if _hovered else 0.0)
		shader.set_shader_parameter("pressed_amount",1.0 if _pressing else 0.0)
	var ink := Color("173e58")
	if chosen in ["cyan","header","map"]: ink = Color("fffef4")
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		_bound_button.add_theme_color_override(state,ink)
	for state in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_hover_pressed_color","icon_focus_color"]:
		_bound_button.add_theme_color_override(state,ink)
