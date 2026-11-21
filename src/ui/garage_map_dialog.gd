class_name GarageMapDialog
extends Control
## Map selection stays in the same visual system as the garage, with real input.
signal map_selected(index: int)
signal closed

var selected_index := 0
var safe_override := Rect2()
var card: Panel
var heading: Label
var subtitle: Label
var close_button: Button
var cards: Array[Button] = []
var previews: Array[TextureRect] = []
var names: Array[Label] = []
var descriptions: Array[Label] = []
var selection_marks: Array[Label] = []
var scroll: ScrollContainer
var content: Control
var _closing := false
var _previous_quit_on_go_back := true
var _owns_back_setting := false

func _ready() -> void:
	# Android's default Back behavior would quit the app before returning to the garage.
	_previous_quit_on_go_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	_owns_back_setting = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = GarageStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(.025,.10,.15,.70)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card)
	GarageStyle.surface(card,"cream")
	heading = UIStyle.label("选择赛道",32)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(heading)
	subtitle = UIStyle.label("轻点卡片，选择下一段冒险",18)
	subtitle.add_theme_color_override("font_color",Color("627c85"))
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(subtitle)
	close_button = Button.new()
	close_button.text = "×"
	close_button.custom_minimum_size = Vector2(44,44)
	close_button.add_theme_font_size_override("font_size",32)
	close_button.pressed.connect(_close)
	card.add_child(close_button)
	GarageStyle.skin_button(close_button,"circle")
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card.add_child(scroll)
	content = Control.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(content)
	for index in Content.maps.size():
		_add_map_card(index)
	resized.connect(relayout)
	relayout()
	# Keyboard focus stays within this modal, including when it is opened by touch.
	if not cards.is_empty():
		cards[clampi(selected_index,0,cards.size()-1)].grab_focus()

func _add_map_card(index: int) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.button_pressed = index == selected_index
	button.custom_minimum_size = Vector2(44,44)
	button.pressed.connect(_select.bind(index))
	content.add_child(button)
	GarageStyle.skin_button(button,"tile","tile_selected")
	cards.append(button)
	var preview := TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := "res://assets/garage_v3/cloud-map-preview.png" if index == 0 else "res://assets/ui/garage/map-%d.png" % index
	if ResourceLoader.exists(path): preview.texture = load(path)
	var rounded := ShaderMaterial.new()
	rounded.shader = load("res://assets/shaders/rounded_preview.gdshader")
	rounded.set_shader_parameter("radius",16.0)
	preview.material = rounded
	preview.resized.connect(func(): rounded.set_shader_parameter("rect_size",preview.size))
	button.add_child(preview)
	previews.append(preview)
	var title := UIStyle.label(Content.maps[index].display_name,24)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(title)
	names.append(title)
	var description := UIStyle.label(_description(index),17)
	description.add_theme_color_override("font_color",Color("4b6978"))
	description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(description)
	descriptions.append(description)
	var mark := UIStyle.label("✓ 已选择",16)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_theme_color_override("font_color",Color.WHITE)
	var badge := GarageStyle.card(Color("098ba7"),Color("d5fbff"),16)
	badge.set_content_margin_all(0)
	badge.shadow_size = 0
	mark.add_theme_stylebox_override("normal",badge)
	mark.visible = index == selected_index
	button.add_child(mark)
	selection_marks.append(mark)

func _description(index: int) -> String:
	match Content.maps[index].id:
		"cloud_carnival": return "云海长桥 · 起伏连弯"
		"aurora_run": return "进阶挑战 · 连续弯与山地起伏"
	return "一起发现新的风景"

func relayout() -> void:
	if not is_instance_valid(card): return
	var safe: Rect2 = safe_override if safe_override.has_area() else DeviceLayout.safe_rect(get_viewport())
	var compact := safe.size.y < 600
	card.size = Vector2(minf(900,safe.size.x-24),minf(540,safe.size.y-24))
	card.position = safe.get_center()-card.size*.5
	var inset: float = 16 if compact else 24
	var header_height: float = 78 if compact else 96
	heading.position = Vector2(inset,12 if compact else 18)
	heading.size = Vector2(card.size.x-inset*2-52,36)
	heading.add_theme_font_size_override("font_size",27 if compact else 32)
	subtitle.position = Vector2(inset,48 if compact else 58)
	subtitle.size = Vector2(card.size.x-inset*2-52,24)
	subtitle.add_theme_font_size_override("font_size",16 if compact else 18)
	close_button.position = Vector2(card.size.x-inset-44,14 if compact else 20)
	close_button.size = Vector2(44,44)
	scroll.position = Vector2(inset-4,header_height)
	scroll.size = Vector2(card.size.x-inset*2+8,card.size.y-header_height-inset+4)
	var gap: float = 16 if compact else 24
	var columns: int = 2 if scroll.size.x >= 480 else 1
	var width: float = (scroll.size.x-8-gap*(columns-1))/columns
	var height: float = maxf(188,minf(374,scroll.size.y-8))
	var rows: int = ceili(float(cards.size())/columns)
	content.custom_minimum_size = Vector2(0,8+rows*height+maxi(0,rows-1)*gap)
	for index in cards.size():
		var button := cards[index]
		button.position = Vector2(4+(index%columns)*(width+gap),4+floori(float(index)/columns)*(height+gap))
		button.size = Vector2(width,height)
		previews[index].position = Vector2(8,8)
		previews[index].size = Vector2(width-16,height-82)
		names[index].position = Vector2(16,height-66)
		names[index].size = Vector2(width-32,30)
		names[index].add_theme_font_size_override("font_size",22 if compact else 26)
		descriptions[index].position = Vector2(16,height-35)
		descriptions[index].size = Vector2(width-32,24)
		descriptions[index].add_theme_font_size_override("font_size",15 if compact else 18)
		selection_marks[index].position = Vector2(width-104,16)
		selection_marks[index].size = Vector2(88,30)
		button.focus_next = button.get_path_to(cards[index+1] if index+1 < cards.size() else close_button)
		button.focus_previous = button.get_path_to(cards[index-1] if index > 0 else close_button)
		var row_start: int = floori(float(index)/columns)*columns
		var row_end: int = mini(row_start+columns-1,cards.size()-1)
		button.focus_neighbor_left = button.get_path_to(cards[index-1] if index > row_start else (cards[row_end] if row_end != index else close_button))
		button.focus_neighbor_right = button.get_path_to(cards[index+1] if index < row_end else (cards[row_start] if row_start != index else close_button))
		button.focus_neighbor_top = button.get_path_to(cards[index-columns] if index >= columns else close_button)
		button.focus_neighbor_bottom = button.get_path_to(cards[index+columns] if index+columns < cards.size() else close_button)
	if not cards.is_empty():
		close_button.focus_next = close_button.get_path_to(cards[0])
		close_button.focus_previous = close_button.get_path_to(cards[-1])
		var selected_card := cards[clampi(selected_index,0,cards.size()-1)]
		close_button.focus_neighbor_left = close_button.get_path_to(cards[0])
		close_button.focus_neighbor_right = close_button.get_path_to(cards[-1])
		close_button.focus_neighbor_top = close_button.get_path_to(selected_card)
		close_button.focus_neighbor_bottom = close_button.get_path_to(selected_card)

func _select(index: int) -> void:
	if _closing: return
	_closing = true
	selected_index = index
	map_selected.emit(index)
	closed.emit()

func _close() -> void:
	if _closing: return
	_closing = true
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (InputMap.has_action("pause_race") and event.is_action_pressed("pause_race")):
		get_viewport().set_input_as_handled()
		_close()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(card):
		_close()

func _exit_tree() -> void:
	if _owns_back_setting:
		get_tree().quit_on_go_back = _previous_quit_on_go_back
		_owns_back_setting = false
