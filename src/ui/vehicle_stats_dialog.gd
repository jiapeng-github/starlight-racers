class_name VehicleStatsDialog
extends Control
signal closed
var definition: VehicleDefinition
var initial_stat := "speed"
var safe_override := Rect2()
var card: Panel
var heading: Label
var description: Label
var stats: VehicleStats
var detail: Label
var done: Button
var active_stat := "speed"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = GarageStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(.04,.12,.16,.70)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = Panel.new()
	card.add_theme_stylebox_override("panel",GarageStyle.card(Color("fff8e9"),Color("e3ba66"),24))
	add_child(card)
	heading = UIStyle.label(definition.display_name+" · 赛车属性",26)
	card.add_child(heading)
	description = UIStyle.label(definition.driving_description,16)
	description.add_theme_color_override("font_color",Color("5a7880"))
	card.add_child(description)
	stats = VehicleStats.new()
	stats.definition = definition
	stats.stat_pressed.connect(select_stat)
	card.add_child(stats)
	detail = UIStyle.label("",18)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(detail)
	done = UIStyle.button("知道了",func(): closed.emit())
	done.custom_minimum_size = Vector2(0,44)
	for state in ["normal","hover","pressed"]:
		var style := GarageStyle.card(Color("d9f4f1") if state == "pressed" else Color("fffdf5"),Color("c5dfd7"),12)
		style.set_content_margin_all(6)
		done.add_theme_stylebox_override(state,style)
	card.add_child(done)
	resized.connect(relayout)
	select_stat(initial_stat)
	relayout()

func select_stat(key: String) -> void:
	active_stat = key
	stats.selected = key
	stats.refresh()
	detail.text = definition.stat_detail(key)
	relayout()

func relayout() -> void:
	if not card: return
	var safe := safe_override if safe_override.has_area() else DeviceLayout.safe_rect(get_viewport())
	var compact := safe.size.y < 600 or safe.size.x < 440
	card.size = Vector2(minf(580,safe.size.x-24),minf(500,safe.size.y-24))
	card.position = safe.get_center()-card.size*.5
	var w := card.size.x
	var h := card.size.y
	heading.position = Vector2(20,12)
	heading.size = Vector2(w-40,34)
	heading.add_theme_font_size_override("font_size",22 if compact else 26)
	description.position = Vector2(20,46)
	description.size = Vector2(w-40,24)
	description.add_theme_font_size_override("font_size",14 if compact else 16)
	stats.mode = "grid" if compact else "list"
	var detail_height := 64.0 if compact else 80.0
	stats.position = Vector2(20,80)
	stats.size = Vector2(w-40,h-80-detail_height-62)
	stats.relayout()
	detail.add_theme_font_size_override("font_size",14 if compact else 18)
	detail.position = Vector2(20,h-58-detail_height)
	detail.size = Vector2(w-40,detail_height)
	done.position = Vector2(w-148,h-52)
	done.size = Vector2(128,44)
	done.add_theme_font_size_override("font_size",18)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_race"):
		get_viewport().set_input_as_handled()
		closed.emit()
