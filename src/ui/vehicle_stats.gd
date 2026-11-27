class_name VehicleStats
extends Control
signal stat_pressed(key: String)
var definition: VehicleDefinition
var mode := "strip"
var selected := ""
var buttons: Array[Button] = []
var captions: Array[Label] = []
var icons: Array[TextureRect] = []
var meters: Array[StatMeter] = []
var ratings: Array[Label] = []

func _draw() -> void:
	if mode != "panel": return
	var frame := GarageStyle.card(Color(1,.99,.96,.58),Color("e9dfcf"),16)
	frame.shadow_size = 0
	frame.set_border_width_all(1)
	draw_style_box(frame,Rect2(Vector2.ZERO,size))
	for i in range(1,5):
		draw_line(Vector2(14,size.y*i/5),Vector2(size.x-14,size.y*i/5),Color(.77,.73,.63,.25),1)

class StatMeter extends Control:
	var level := 1
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var gap := 4.0
		var width := (size.x-gap*4)/5
		for i in 5:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("08b1ca") if i < level else Color("d3e0e4")
			style.set_corner_radius_all(4)
			draw_style_box(style,Rect2(Vector2(i*(width+gap),0),Vector2(width,size.y)))

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 5:
		var key: String = VehicleDefinition.STAT_KEYS[i]
		var button := Button.new()
		button.accessibility_name = VehicleDefinition.STAT_NAMES[i]
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(func(): stat_pressed.emit(key))
		add_child(button)
		buttons.append(button)
		var picture := TextureRect.new()
		picture.texture = load("res://assets/ui/stats/%s.svg"%key)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(picture)
		icons.append(picture)
		var label := UIStyle.label(VehicleDefinition.STAT_NAMES[i],15)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(label)
		captions.append(label)
		var meter := StatMeter.new()
		button.add_child(meter)
		meters.append(meter)
		var rating := UIStyle.label("",18)
		rating.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rating.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.add_child(rating)
		ratings.append(rating)
	resized.connect(relayout)
	refresh()

func set_vehicle(config: VehicleDefinition) -> void:
	definition = config
	refresh()

func refresh() -> void:
	for i in buttons.size():
		meters[i].level = definition.stat_level(VehicleDefinition.STAT_KEYS[i]) if definition else 1
		meters[i].queue_redraw()
		ratings[i].text = "%d/5" % meters[i].level
		buttons[i].accessibility_description = "%d 分，满分 5 分" % meters[i].level
		for state in ["normal","hover","pressed","focus"]:
			var active: bool = selected == VehicleDefinition.STAT_KEYS[i] or state in ["hover","pressed","focus"]
			var style := GarageStyle.card(Color("e3f6f3") if active else Color("fffdf5"),Color("32b2bd") if active else Color("dfebe5"),12)
			style.set_content_margin_all(0)
			style.shadow_size = 0
			if mode == "panel":
				style.bg_color = Color(.1,.8,.85,.12) if active else Color.TRANSPARENT
				style.border_color = Color.TRANSPARENT
			buttons[i].add_theme_stylebox_override(state,style)
	queue_redraw()
	relayout()

func relayout() -> void:
	if buttons.is_empty(): return
	for i in 5:
		var cell: Rect2
		if mode == "panel": cell = Rect2(0,i*(size.y/5),size.x,size.y/5)
		elif mode == "list": cell = Rect2(0,i*(size.y/5),size.x,size.y/5-6)
		elif mode == "grid": cell = Rect2((i%2)*(size.x+8)/2,(i/2)*(size.y/3), (size.x-8)/2,size.y/3-4)
		else: cell = Rect2(i*(size.x+6)/5,0,(size.x-24)/5,size.y)
		buttons[i].position = cell.position
		buttons[i].size = cell.size
		var w := cell.size.x
		var h := cell.size.y
		ratings[i].visible = mode == "panel"
		if mode == "panel":
			var factor := clampf(size.x/398.0,.85,1.4)
			icons[i].position = Vector2(12*factor,(h-26*factor)*.5)
			icons[i].size = Vector2.ONE*26*factor
			captions[i].position = Vector2(47*factor,(h-30*factor)*.5)
			captions[i].size = Vector2(100*factor,30*factor)
			captions[i].add_theme_font_size_override("font_size",roundi(19*factor))
			meters[i].position = Vector2(w*.365,(h-16*factor)*.5)
			meters[i].size = Vector2(w*.495,16*factor)
			ratings[i].position = Vector2(w*.875,(h-30*factor)*.5)
			ratings[i].size = Vector2(w*.095,30*factor)
			ratings[i].add_theme_font_size_override("font_size",roundi(18*factor))
		elif mode == "list":
			icons[i].position = Vector2(12,(h-22)*.5)
			icons[i].size = Vector2.ONE*22
			captions[i].position = Vector2(44,(h-26)*.5)
			captions[i].size = Vector2(100,26)
			captions[i].add_theme_font_size_override("font_size",18)
			meters[i].position = Vector2(w*.52,(h-12)*.5)
			meters[i].size = Vector2(w*.48-14,12)
		else:
			icons[i].position = Vector2(8,7)
			icons[i].size = Vector2.ONE*18
			captions[i].position = Vector2(30,4)
			captions[i].size = Vector2(w-34,24)
			captions[i].add_theme_font_size_override("font_size",14 if mode == "strip" else 16)
			meters[i].position = Vector2(10,h-16)
			meters[i].size = Vector2(w-20,8)
	queue_redraw()
