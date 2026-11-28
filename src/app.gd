extends Node

signal title_requested
signal transition_finished
signal transition_frame
var shutting_down := false
var is_loading := false
var loading_cancelled := false
var loading_backgrounded := false
var loading_layer: CanvasLayer
var loading_screen: LoadingScreen
var last_loading_report: Dictionary = {}
var active_warmup: ResourceWarmup

var layer: CanvasLayer
var ui: Control
var menu: Control
var garage_footer: Panel
var garage_stats: VehicleStats
var attribute_dialog: VehicleStatsDialog
var map_dialog: GarageMapDialog
var departure_heading: Label
var layout_safe_override := Rect2()
var garage_preview: GaragePreview
var garage_header: Label
var garage_emblem: TextureRect
var garage_name: Label
var garage_controls: Control
var garage_attributes_button: Button
var garage_picker: HBoxContainer
var departure_panel: Panel
var settings_overlay: ColorRect
var settings_panel: PanelContainer
var settings_button: Button
var sound_button: Button
var map_thumbnail: TextureRect
var map_card: Control
var map_button: Button
var map_caption: Label
var map_chevron: TextureRect
var mode_heading: Label
var mode_buttons: HBoxContainer
var mode_caption: Label
var overlay: Control
var session: RaceSession
var hud: RaceHUD
var map_choice: OptionButton
var vehicle_choice: OptionButton
var control_slider: HSlider
var sound_slider: HSlider
var music_slider: HSlider
var launch_button: Button
var mode_choice: OptionButton
var friendly := true
var selected_map := 0
var selected_vehicle := 0
var quality_id := "high"
var assist := false
var control_scale := 1.0
var resume_wait := 0.0
var resume_audio_tick := 0
var orientation_notice: Label
var teach_next := false
var profiling := false
var profile_choice: CheckButton
var frame_report: FrameReport
var report_path := ""
var warmup_us := 0
var profile_last_us := 0
var profile_previous_racing := false
var memory_last_us := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	assist = false
	profiling = OS.is_debug_build() and "--profile" in OS.get_cmdline_user_args()
	quality_id = SaveStore.data.settings.quality
	control_scale = SaveStore.data.settings.control_scale
	var garage: Dictionary = SaveStore.data.garage
	for i in Content.maps.size():
		if Content.maps[i].id == garage.map_id:
			selected_map = i
			break
	for i in Content.vehicles.size():
		if Content.vehicles[i].id == garage.vehicle_id:
			selected_vehicle = i
			break
	friendly = garage.mode == "friendly"
	layer = CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = UIStyle.theme()
	get_viewport().size_changed.connect(_relayout)
	get_window().go_back_requested.connect(_go_back)
	show_menu()

func _clear_ui() -> void:
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	menu = null
	garage_preview = null
	overlay = null
	hud = null
	attribute_dialog = null
	map_dialog = null
	garage_stats = null
	orientation_notice = null

func show_menu() -> void:
	if is_loading:
		loading_cancelled = true
		if active_warmup: active_warmup.cancel()
		loading_screen.title.text = "回到车库"
		loading_screen.back.disabled = true
		return
	if not is_instance_valid(session):
		_build_menu()
		return
	_begin_transition("回到车库", "星途车库", false)
	await _present_transition()
	if shutting_down: return
	_release_session()
	_clear_ui()
	await transition_frame
	if shutting_down: return
	_build_menu()
	await _present_transition()
	if shutting_down: return
	_end_transition()

func _build_menu() -> void:
	GameAudio.stop_events()
	GameAudio.play_music("garage")
	Engine.max_fps = 60
	_finish_report("return_to_menu")
	get_tree().paused = false
	resume_wait = 0
	DriveInput.enabled = false
	DriveInput.clear()
	if is_instance_valid(session):
		remove_child(session)
		session.queue_free()
	session = null
	_clear_ui()
	menu = Control.new()
	menu.theme = GarageStyle.theme()
	ui.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_garage()
	departure_panel = Panel.new()
	menu.add_child(departure_panel)
	menu.move_child(departure_panel,2)
	GarageStyle.surface(departure_panel,"cream")
	departure_heading = UIStyle.label("准备出发", 32)
	departure_heading.add_theme_font_override("font",GarageStyle.headline_font())
	menu.add_child(departure_heading)
	map_card = Control.new()
	menu.add_child(map_card)
	map_thumbnail = TextureRect.new()
	map_thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map_thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_card.add_child(map_thumbnail)
	map_thumbnail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rounded := ShaderMaterial.new()
	rounded.shader = load("res://assets/shaders/rounded_preview.gdshader")
	map_thumbnail.material = rounded
	map_thumbnail.resized.connect(func(): rounded.set_shader_parameter("rect_size",map_thumbnail.size))
	map_choice = OptionButton.new()
	for map in Content.maps: map_choice.add_item(map.display_name)
	map_choice.select(selected_map)
	map_choice.item_selected.connect(_update_map_thumbnail)
	menu.add_child(map_choice)
	map_choice.hide()
	# The whole illustrated card opens the touch-friendly selector; the hidden
	# OptionButton only retains the existing race-selection data interface.
	map_caption = UIStyle.label("",22)
	map_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	map_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_card.add_child(map_caption)
	map_chevron = TextureRect.new()
	map_chevron.texture = GarageStyle.icon("chevron")
	map_chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_card.add_child(map_chevron)
	map_button = Button.new()
	map_button.accessibility_name = "选择赛道"
	map_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		map_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var map_focus := GarageStyle.card(Color.TRANSPARENT,Color("39d9eb"),16)
	map_focus.set_content_margin_all(0)
	map_focus.shadow_size = 0
	map_focus.set_border_width_all(3)
	map_button.add_theme_stylebox_override("focus",map_focus)
	# Keep the picker out of the current input batch. An overlapping card can
	# otherwise receive repeated pointer events before the picker first draws.
	map_button.pressed.connect(_show_map_picker, CONNECT_DEFERRED)
	map_card.add_child(map_button)
	map_card.resized.connect(_layout_map_card)
	_update_map_thumbnail(selected_map)
	mode_choice = OptionButton.new()
	mode_choice.add_item("友谊赛")
	mode_choice.add_item("自由试驾")
	mode_choice.select(0 if friendly else 1)
	menu.add_child(mode_choice)
	mode_choice.hide()
	mode_buttons = HBoxContainer.new()
	mode_buttons.add_theme_constant_override("separation", 10)
	mode_heading = UIStyle.label("比赛方式",16)
	mode_heading.add_theme_color_override("font_color",Color("6c817f"))
	menu.add_child(mode_heading)
	mode_heading.hide()
	menu.add_child(mode_buttons)
	for i in 2:
		var button := UIStyle.button("友谊赛" if i == 0 else "自由试驾", _select_mode.bind(i))
		button.custom_minimum_size = Vector2(0, 52)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 20)
		mode_buttons.add_child(button)
		button.icon = GarageStyle.icon("friendly" if i == 0 else "free")
		button.expand_icon = true
		GarageStyle.skin_button(button,"quiet","cyan")
	mode_caption = UIStyle.label("", 16)
	mode_caption.add_theme_color_override("font_color",Color("6c817f"))
	mode_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(mode_caption)
	mode_caption.hide()
	_select_mode(0 if friendly else 1)
	vehicle_choice = OptionButton.new()
	for config in Content.vehicles: vehicle_choice.add_item(config.display_name)
	menu.add_child(vehicle_choice)
	vehicle_choice.hide()
	vehicle_choice.item_selected.connect(_select_garage_vehicle)
	_select_garage_vehicle(selected_vehicle)
	launch_button = UIStyle.button("出发！", start_race)
	launch_button.add_theme_font_size_override("font_size", 36)
	launch_button.add_theme_font_override("font",GarageStyle.headline_font())
	launch_button.icon = GarageStyle.icon("launch-arrow")
	launch_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	launch_button.expand_icon = true
	menu.add_child(launch_button)
	GarageStyle.skin_button(launch_button,"gold")
	settings_button = UIStyle.button("", func():
		garage_preview.cancel_drag()
		garage_preview.set_process(false)
		settings_overlay.show())
	settings_button.accessibility_name = "驾驶设置"
	settings_button.icon = load("res://assets/ui/icons/settings.svg")
	sound_button = UIStyle.button("", _toggle_garage_sound)
	sound_button.icon = load("res://assets/ui/icons/sound.svg")
	for button in [settings_button, sound_button]:
		button.custom_minimum_size = Vector2(64, 56)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 30)
		menu.add_child(button)
		GarageStyle.skin_button(button,"circle")
	_build_garage_settings()
	_update_sound_button()
	orientation_notice = UIStyle.label("请横置设备后开始试驾", 22)
	orientation_notice.add_theme_stylebox_override("normal", GarageStyle.card(Color("fff5e5")))
	menu.add_child(orientation_notice)
	_relayout()

func _build_garage_settings() -> void:
	settings_overlay = ColorRect.new()
	settings_overlay.color = Color(0.05, 0.13, 0.2, 0.55)
	menu.add_child(settings_overlay)
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_panel = PanelContainer.new()
	settings_panel.add_theme_stylebox_override("panel", GarageStyle.card(Color("fff4e3")))
	settings_overlay.add_child(settings_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	scroll.add_child(column)
	column.add_child(UIStyle.label("驾驶设置", 30))
	var quality_note := UIStyle.label("固定高画质，最高每秒 60 帧", 17)
	quality_note.add_theme_color_override("font_color", Color("4b6978"))
	quality_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(quality_note)
	garage_preview.set_quality("high")
	column.add_child(UIStyle.label("触控按钮大小", 20))
	control_slider = HSlider.new()
	control_slider.accessibility_name = "触控按钮大小"
	control_slider.min_value = 0.85
	control_slider.max_value = 1.3
	control_slider.step = 0.05
	control_slider.value = control_scale
	control_slider.custom_minimum_size.y = 42
	column.add_child(control_slider)
	column.add_child(UIStyle.label("音效音量", 20))
	sound_slider = HSlider.new()
	sound_slider.accessibility_name = "音效音量"
	sound_slider.min_value = 0
	sound_slider.max_value = 1
	sound_slider.step = 0.05
	sound_slider.value = SaveStore.data.settings.sfx_volume
	sound_slider.custom_minimum_size.y = 42
	sound_slider.value_changed.connect(func(value: float):
		SaveStore.data.settings.sfx_volume = value
		GameAudio.apply_settings())
	column.add_child(sound_slider)
	column.add_child(UIStyle.label("音乐音量", 20))
	music_slider = HSlider.new()
	music_slider.accessibility_name = "音乐音量"
	music_slider.min_value = 0
	music_slider.max_value = 1
	music_slider.step = 0.05
	music_slider.value = SaveStore.data.settings.music_volume
	music_slider.custom_minimum_size.y = 42
	music_slider.value_changed.connect(func(value: float):
		SaveStore.data.settings.music_volume = value
		GameAudio.apply_settings())
	column.add_child(music_slider)
	column.add_child(UIStyle.button("重新学习操作", func():
		teach_next = true
		start_race()))
	profile_choice = null
	if OS.is_debug_build():
		profile_choice = CheckButton.new()
		profile_choice.text = "记录本地性能报告"
		profile_choice.button_pressed = profiling
		column.add_child(profile_choice)
	if not Content.errors.is_empty(): column.add_child(UIStyle.label("；".join(Content.errors), 18))
	column.add_child(UIStyle.button("完成", _close_settings))
	settings_overlay.hide()

func _close_settings() -> void:
	SaveStore.data.settings.sfx_volume = sound_slider.value
	control_scale = control_slider.value
	SaveStore.data.settings.control_scale = control_scale
	SaveStore.flush()
	settings_overlay.hide()
	garage_preview.set_process(true)

func _toggle_garage_sound() -> void:
	GameAudio.set_muted(not bool(SaveStore.data.settings.audio_muted))
	SaveStore.flush()
	_update_sound_button()

func _update_sound_button() -> void:
	if is_instance_valid(sound_button):
		sound_button.accessibility_name = "开启声音" if SaveStore.data.settings.audio_muted else "静音"
		sound_button.text = ""
		sound_button.icon = load("res://assets/ui/icons/sound-off.svg" if SaveStore.data.settings.audio_muted else "res://assets/ui/icons/sound.svg")

func _select_mode(index: int) -> void:
	if friendly != (index == 0):
		friendly = index == 0
		SaveStore.data.garage.mode = "friendly" if friendly else "practice"
		SaveStore.flush()
	mode_choice.select(index)
	for i in 2:
		mode_buttons.get_child(i).set_pressed_no_signal(i == index)
		GarageStyle.sync_button(mode_buttons.get_child(i))
	mode_caption.text = "和五位伙伴一起竞速" if index == 0 else "按自己的节奏练习"

func _update_map_thumbnail(index: int) -> void:
	if selected_map != index:
		selected_map = index
		SaveStore.data.garage.map_id = Content.maps[index].id
		SaveStore.flush()
	var path := "res://assets/ui/garage/map-%d.png" % index
	if index == 0: path = "res://assets/garage_v3/cloud-map-preview.png"
	if ResourceLoader.exists(path): map_thumbnail.texture = load(path)
	var map_name: String = Content.maps[index].display_name
	if is_instance_valid(map_caption):
		map_caption.text = map_name
	if is_instance_valid(map_button):
		map_button.accessibility_description = "当前赛道是%s" % map_name

func _layout_map_card() -> void:
	if not is_instance_valid(map_button): return
	var height := minf(44,map_card.size.y*.42)
	map_caption.position = Vector2(0,map_card.size.y-height)
	map_caption.size = Vector2(map_card.size.x,height)
	map_chevron.position = Vector2(map_card.size.x-34,map_card.size.y-height*.5-12)
	map_chevron.size = Vector2(24,24)
	map_button.position = Vector2.ZERO
	map_button.size = map_card.size

func _show_map_picker() -> void:
	if is_queued_for_deletion() or is_loading or not is_instance_valid(menu) or is_instance_valid(map_dialog):
		return
	garage_preview.cancel_drag()
	garage_preview.set_process(false)
	map_dialog = GarageMapDialog.new()
	map_dialog.selected_index = map_choice.selected
	map_dialog.safe_override = layout_safe_override
	map_dialog.map_selected.connect(func(index: int):
		map_choice.select(index)
		_update_map_thumbnail(index))
	map_dialog.closed.connect(func():
		ui.remove_child(map_dialog)
		map_dialog.queue_free()
		map_dialog = null
		if is_instance_valid(garage_preview): garage_preview.set_process(true)
		if is_instance_valid(map_button): map_button.grab_focus())
	ui.add_child(map_dialog)

func _build_garage() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("e5dbc9")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(backdrop)
	var workshop := WorkshopPreview.new()
	# The menu selects its restored vehicle after creating the controls.
	workshop.populate_default_vehicle = false
	garage_preview = workshop
	menu.add_child(garage_preview)
	garage_preview.automatic = false
	garage_footer = Panel.new()
	garage_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(garage_footer)
	GarageStyle.surface(garage_footer,"quiet")
	garage_stats = VehicleStats.new()
	garage_stats.mode = "panel"
	garage_stats.stat_pressed.connect(_show_vehicle_attributes)
	menu.add_child(garage_stats)
	garage_header = UIStyle.label("星途车库", 28)
	garage_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	garage_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	garage_header.add_theme_font_override("font",GarageStyle.headline_font())
	garage_header.add_theme_color_override("font_color", Color("ffffff"))
	garage_header.add_theme_constant_override("outline_size",2)
	garage_header.add_theme_color_override("font_outline_color",Color("19476a"))
	menu.add_child(garage_header)
	GarageStyle.surface(garage_header,"header")
	garage_emblem = TextureRect.new()
	garage_emblem.texture = GarageStyle.icon("star-orbit")
	garage_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	garage_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	garage_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(garage_emblem)
	garage_name = UIStyle.label("", 36)
	garage_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	garage_name.add_theme_font_override("font",GarageStyle.headline_font())
	garage_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(garage_name)
	garage_picker = HBoxContainer.new()
	garage_picker.add_theme_constant_override("separation", 12)
	menu.add_child(garage_picker)
	for i in Content.vehicles.size():
		var button := UIStyle.button(Content.vehicles[i].display_name, _select_garage_vehicle.bind(i))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(0, 94)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 21)
		button.text = ""
		button.accessibility_name = Content.vehicles[i].display_name
		var picture := TextureRect.new()
		picture.name = "Thumbnail"
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var path := "res://assets/ui/garage/car-v2-%d.png" % i
		if ResourceLoader.exists("res://assets/garage_v3/car-%d.png"%i): path = "res://assets/garage_v3/car-%d.png"%i
		if ResourceLoader.exists(path): picture.texture = load(path)
		button.add_child(picture)
		var label := UIStyle.label(Content.vehicles[i].display_name, 21)
		label.name = "Caption"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		button.add_child(label)
		var mark := TextureRect.new()
		mark.name = "Selected"
		mark.texture = GarageStyle.icon("selected")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(mark)
		button.resized.connect(_layout_vehicle_card.bind(button))
		garage_picker.add_child(button)
		GarageStyle.skin_button(button,"tile","tile_selected")
	garage_controls = Control.new()
	garage_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(garage_controls)
	for item in [["左转", func(): garage_preview.rotate_by(-PI / 4)], ["右转", func(): garage_preview.rotate_by(PI / 4)], ["复位", func(): garage_preview.reset_view()]]:
		var button := UIStyle.button(item[0], item[1])
		button.accessibility_name = item[0]
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 18)
		garage_controls.add_child(button)
		GarageStyle.skin_button(button,"circle")
	var spin := Button.new()
	spin.accessibility_name = "自动展示"
	spin.icon = GarageStyle.icon("auto")
	spin.toggled.connect(func(playing: bool):
		garage_preview.automatic = playing
		spin.icon = preload("res://assets/ui/icons/pause.svg") if playing else GarageStyle.icon("auto"))
	spin.toggle_mode = true
	spin.button_pressed = false
	spin.custom_minimum_size = Vector2(0, 48)
	spin.add_theme_font_size_override("font_size", 18)
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_controls.add_child(spin)
	GarageStyle.skin_button(spin,"circle","cyan")
	var attributes := UIStyle.button("属性",_show_vehicle_attributes.bind("speed"))
	attributes.custom_minimum_size = Vector2(44,44)
	attributes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_controls.add_child(attributes)
	garage_attributes_button = attributes
	GarageStyle.skin_button(attributes,"quiet")

func _show_vehicle_attributes(key: String = "speed") -> void:
	if is_instance_valid(attribute_dialog): return
	garage_preview.cancel_drag()
	garage_preview.set_process(false)
	attribute_dialog = VehicleStatsDialog.new()
	attribute_dialog.definition = Content.vehicles[selected_vehicle]
	attribute_dialog.initial_stat = key
	attribute_dialog.safe_override = layout_safe_override
	attribute_dialog.closed.connect(func():
		ui.remove_child(attribute_dialog)
		attribute_dialog.queue_free()
		attribute_dialog = null
		if is_instance_valid(garage_preview): garage_preview.set_process(true))
	ui.add_child(attribute_dialog)

func _layout_vehicle_card(button: Button) -> void:
	var picture := button.get_node("Thumbnail") as TextureRect
	picture.position = Vector2(4, 2)
	picture.size = Vector2(button.size.x * 0.56, button.size.y - 4)
	var caption := button.get_node("Caption") as Label
	caption.position = Vector2(button.size.x * 0.56, 0)
	var caption_width := maxf(1,button.size.x * 0.44 - 12)
	var caption_font := caption.get_theme_font("font")
	var font_size := 15 if button.size.y < 100 else clampi(roundi(button.size.y*.17),20,28)
	while font_size > 12 and caption_font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > caption_width:
		font_size -= 1
	caption.add_theme_font_size_override("font_size",font_size)
	caption.size = Vector2(caption_width,button.size.y)
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var mark := button.get_node("Selected") as TextureRect
	var mark_size := clampf(button.size.y*.25,20,38)
	mark.position = Vector2(button.size.x-mark_size-12,button.size.y-mark_size-8)
	mark.size = Vector2.ONE*mark_size

func _select_garage_vehicle(index: int) -> void:
	if index < 0 or index >= Content.vehicles.size(): return
	if selected_vehicle != index:
		selected_vehicle = index
		SaveStore.data.garage.vehicle_id = Content.vehicles[index].id
		SaveStore.flush()
	vehicle_choice.select(index)
	var config: VehicleDefinition = Content.vehicles[index]
	garage_preview.select_vehicle(config)
	garage_name.text = config.display_name
	garage_stats.set_vehicle(config)
	for i in garage_picker.get_child_count():
		garage_picker.get_child(i).set_pressed_no_signal(i == index)
		GarageStyle.sync_button(garage_picker.get_child(i))
		garage_picker.get_child(i).get_node("Selected").visible = i == index

func start_race() -> void:
	if is_loading: return
	if not Content.errors.is_empty() or get_viewport().get_visible_rect().size.x < get_viewport().get_visible_rect().size.y:
		return
	friendly = mode_choice.selected == 0
	selected_map = map_choice.selected
	selected_vehicle = vehicle_choice.selected
	quality_id = "high"
	assist = false
	control_scale = control_slider.value
	SaveStore.data.settings.assist = assist
	if profile_choice:
		profiling = profile_choice.button_pressed
	SaveStore.data.settings.quality = quality_id
	SaveStore.data.settings.control_scale = control_scale
	SaveStore.data.settings.sfx_volume = sound_slider.value
	SaveStore.flush()
	GameAudio.apply_settings()
	await _launch_selected_race()

func retry_race() -> void:
	await _launch_selected_race()

func _begin_transition(heading: String, destination: String, can_return: bool = true) -> void:
	is_loading = true
	loading_cancelled = false
	loading_backgrounded = false
	resume_wait = 0
	DriveInput.enabled = false
	DriveInput.clear()
	GameAudio.stop_events()
	if is_instance_valid(session):
		session.process_mode = Node.PROCESS_MODE_DISABLED
		session.hide()
	if is_instance_valid(menu): menu.hide()
	get_tree().paused = false
	loading_layer = CanvasLayer.new()
	loading_layer.layer = 100
	add_child(loading_layer)
	loading_screen = LoadingScreen.new()
	loading_layer.add_child(loading_screen)
	loading_screen.title.text = heading
	loading_screen.destination.text = destination
	loading_screen.back.visible = can_return
	loading_screen.return_requested.connect(show_menu)

func _present_transition() -> void:
	# Leave a render opportunity for the overlay before destructive work.
	await transition_frame
	if shutting_down: return
	await transition_frame

func _release_session() -> void:
	if is_instance_valid(session):
		remove_child(session)
		session.queue_free()
	session = null

func _end_transition() -> void:
	if is_instance_valid(loading_layer):
		remove_child(loading_layer)
		loading_layer.queue_free()
	loading_layer = null
	loading_screen = null
	is_loading = false
	transition_finished.emit()

func _abort_departure(error: Error) -> void:
	_release_session()
	await transition_frame
	if shutting_down: return
	_build_menu()
	await _present_transition()
	if shutting_down: return
	_end_transition()
	if error != OK:
		var column := _show_overlay("暂时无法出发", "赛道没有准备好，可以返回车库后再试一次。")
		column.add_child(UIStyle.button("回到车库", show_menu))

func _launch_selected_race() -> void:
	if is_loading: return
	_finish_report("retry")
	var load_started := Time.get_ticks_usec()
	var map: MapDefinition = Content.maps[selected_map]
	var vehicle: VehicleDefinition = Content.vehicles[selected_vehicle]
	_begin_transition("准备出发", map.display_name + " · " + vehicle.display_name)
	await _present_transition()
	if shutting_down: return
	_release_session()
	_clear_ui()
	# Retire the previous world's rendering and audio before allocating the next.
	await transition_frame
	if shutting_down: return
	var resources := ResourceWarmup.new()
	active_warmup = resources
	if loading_cancelled: resources.cancel()
	resources.begin(ResourceWarmup.race_paths(map, vehicle, friendly))
	while not resources.finished():
		resources.poll()
		loading_screen.update_stage(20.0 * resources.fraction(), "正在准备赛车与风景")
		await transition_frame
		if shutting_down: return
	active_warmup = null
	if resources.error != OK or loading_cancelled:
		resources.retained.clear()
		await _abort_departure(resources.error)
		return
	session = RaceSession.new()
	add_child(session)
	var quality := QualityProfile.apply(get_viewport(), quality_id)
	var error := session.prepare_setup(map, vehicle, assist, teach_next or SaveStore.data.settings.tutorial_status == "new", friendly)
	session.process_mode = Node.PROCESS_MODE_DISABLED
	if error != OK:
		resources.retained.clear()
		await _abort_departure(error)
		return
	var queue := session.build_queue(quality)
	while not queue.finished() and not loading_cancelled:
		var frame_started := Time.get_ticks_usec()
		while not queue.finished() and Time.get_ticks_usec() - frame_started < 4000:
			queue.step()
		var label: String = queue.timings[-1].stage if not queue.timings.is_empty() else "准备出发"
		loading_screen.update_stage(20.0 + 72.0 * queue.cursor / maxi(1, queue.tasks.size()), label)
		await transition_frame
		if shutting_down: return
	resources.retained.clear()
	if queue.error != OK or loading_cancelled:
		queue.tasks.clear()
		await _abort_departure(queue.error)
		return
	teach_next = false
	session.tutorial_finished.connect(func(status: String):
		SaveStore.data.settings.tutorial_status = status
		SaveStore.flush())
	session.completed.connect(_on_completed)
	hud = RaceHUD.new()
	hud.session = session
	hud.control_scale = control_scale
	ui.add_child(hud)
	hud.pause_requested.connect(pause_race)
	hud.rescue_requested.connect(_manual_rescue)
	loading_screen.update_stage(96, "赛车已就位")
	await _present_transition()
	if shutting_down: return
	if loading_cancelled:
		await _abort_departure(OK)
		return
	last_loading_report = {"map":map.id,"vehicle":vehicle.id,"wall_ms":(Time.get_ticks_usec()-load_started)/1000.0,"resources":resources.paths.size(),"tasks":queue.timings.duplicate(true)}
	GameAudio.play_music(map.id)
	DriveInput.clear()
	DriveInput.enabled = true
	session.process_mode = Node.PROCESS_MODE_PAUSABLE
	_begin_report(load_started)
	var should_pause := loading_backgrounded or get_viewport().get_visible_rect().size.x < get_viewport().get_visible_rect().size.y
	_end_transition()
	if should_pause: pause_race()

func pause_race() -> void:
	if is_loading: return
	if not is_instance_valid(session) or session.phase == RaceSession.Phase.FINISHED or get_tree().paused:
		return
	get_tree().paused = true
	GameAudio.stop_events()
	DriveInput.clear()
	var column := _show_overlay("已暂停", "准备好后再继续，计时已停止。")
	column.add_child(UIStyle.button("继续驾驶", _begin_resume))
	var mute := CheckButton.new()
	mute.custom_minimum_size.y = 64
	mute.flat = false
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		mute.add_theme_stylebox_override(state, UIStyle.panel(Color("147f9d") if active else Color("223f58")))
	mute.add_theme_stylebox_override("focus", UIStyle.panel(Color.TRANSPARENT, Color("7de2f2")))
	mute.text = "静音"
	mute.button_pressed = SaveStore.data.settings.audio_muted
	mute.toggled.connect(func(muted: bool):
		GameAudio.set_muted(muted)
		SaveStore.flush())
	column.add_child(mute)
	if frame_report:
		column.add_child(UIStyle.button("保存性能报告", func():
			var error := _write_report("manual_snapshot")
			var info := overlay.find_child("Detail", true, false) as Label
			info.text = "报告已保存到本地 perf_reports" if error == OK else "保存失败，请检查存储空间"))
	column.add_child(UIStyle.button("回到车库", show_menu))

func _begin_resume() -> void:
	if get_viewport().get_visible_rect().size.x < get_viewport().get_visible_rect().size.y:
		return
	resume_wait = 3.0
	resume_audio_tick = 0
	var column := _show_overlay("准备继续", "3")
	var digit := column.get_node("Detail") as Label
	digit.add_theme_font_size_override("font_size", hud.message.get_theme_font_size("font_size"))
	DriveInput.clear()

func _show_overlay(title: String, detail: String) -> VBoxContainer:
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(0.025, 0.06, 0.11, 0.92)
	ui.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(440, 0)
	column.add_theme_constant_override("separation", 18)
	center.add_child(column)
	var heading := UIStyle.label(title, 40)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var info := UIStyle.label(detail, 24)
	info.name = "Detail"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(info)
	return column

func _on_completed(seconds: float, key: String) -> void:
	if is_instance_valid(hud): hud.hide()
	var previous_best := float(SaveStore.data.records.get(key, INF))
	var new_record := SaveStore.save_record(key, seconds)
	GameAudio.stop_events()
	GameAudio.play_music("garage")
	GameAudio.play_sfx("record" if new_record else "finish")
	_write_report("completed")
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
	overlay = preload("res://src/ui/race_results.gd").new()
	overlay.summary = {
		"seconds": seconds, "best": float(SaveStore.data.records.get(key, seconds)),
		"previous_best": previous_best, "new_record": new_record,
		"save_failed": new_record and SaveStore.last_error != OK,
		"rescues": session.rescues, "friendly": session.friendly,
		"place": session.placement(), "racers": session.opponents.size() + 1,
		"map": session.map.display_name, "vehicle": session.vehicle_config.display_name,
		"vehicle_id": session.vehicle_config.id,
	}
	overlay.retry_requested.connect(retry_race)
	overlay.garage_requested.connect(show_menu)
	ui.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	# Owned signal connections are released with the app, including suspended loads.
	transition_frame.emit()
	_sample_report()
	if resume_wait > 0:
		var tick := ceili(resume_wait)
		if tick != resume_audio_tick:
			resume_audio_tick = tick
			GameAudio.play_sfx("countdown")
		resume_wait -= delta
		var label := overlay.find_child("Detail", true, false) as Label
		if label:
			label.text = str(maxi(1, ceili(resume_wait)))
		if resume_wait <= 0:
			GameAudio.play_sfx("go")
			ui.remove_child(overlay)
			overlay.queue_free()
			overlay = null
			DriveInput.clear()
			get_tree().paused = false

func _go_back() -> void:
	if is_queued_for_deletion(): return
	if is_loading:
		if loading_screen.back.visible and not loading_cancelled: show_menu()
	elif is_instance_valid(map_dialog):
		map_dialog.close()
	elif is_instance_valid(attribute_dialog):
		attribute_dialog.closed.emit()
	elif is_instance_valid(settings_overlay) and settings_overlay.visible:
		_close_settings()
	elif is_instance_valid(menu):
		title_requested.emit()
	elif is_instance_valid(session):
		if session.phase == RaceSession.Phase.FINISHED:
			show_menu()
		elif resume_wait > 0:
			resume_wait = 0
			get_tree().paused = false
			pause_race()
		elif get_tree().paused:
			_begin_resume()
		else:
			pause_race()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_race"):
		get_viewport().set_input_as_handled()
		_go_back()
	elif event.is_action_pressed("rescue") and is_instance_valid(session) and not get_tree().paused:
		_manual_rescue()

func _notification(what: int) -> void:
	if what not in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]: return
	if is_loading:
		loading_backgrounded = true
		return
	if resume_wait > 0:
		resume_wait = 0
		get_tree().paused = false
	pause_race()

func _relayout() -> void:
	if is_instance_valid(map_dialog):
		map_dialog.safe_override = layout_safe_override
		map_dialog.relayout()
	if is_instance_valid(attribute_dialog):
		attribute_dialog.safe_override = layout_safe_override
		attribute_dialog.relayout()
	if menu:
		var safe := layout_safe_override if layout_safe_override.has_area() else DeviceLayout.safe_rect(get_viewport())
		GarageLayout.apply(self, safe, get_viewport().get_visible_rect().size)
	var portrait := get_viewport().get_visible_rect().size.x < get_viewport().get_visible_rect().size.y
	if orientation_notice:
		orientation_notice.visible = portrait
	if launch_button and is_instance_valid(launch_button) and menu:
		launch_button.disabled = portrait or not Content.errors.is_empty()
	if portrait and is_instance_valid(session):
		if resume_wait > 0:
			resume_wait = 0
			get_tree().paused = false
		pause_race()
	if hud:
		hud.relayout()

func _manual_rescue() -> void:
	if not is_loading and is_instance_valid(session) and not get_tree().paused:
		session.rescue(true)

func _begin_report(load_started: int) -> void:
	if not profiling or not OS.is_debug_build():
		return
	var now := Time.get_ticks_usec()
	var args := OS.get_cmdline_args()
	var synthetic := "--test-mode" in OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--fixed-fps") or arg == "--headless":
			synthetic = true
	var viewport_size := get_viewport().get_visible_rect().size
	var safe := DeviceLayout.safe_rect(get_viewport())
	frame_report = FrameReport.new({
		"build": ProjectSettings.get_setting("application/config/version", "unknown"),
		"engine": Engine.get_version_info().string,
		"platform": OS.get_name(), "os_version": OS.get_version(), "device_model": OS.get_model_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "display_backend": DisplayServer.get_name(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"quality": quality_id, "render_scale": get_viewport().scaling_3d_scale,
		"fps_cap": Engine.max_fps, "viewport": [viewport_size.x, viewport_size.y],
		"safe_area": [safe.position.x, safe.position.y, safe.size.x, safe.size.y],
		"map": session.map.id, "map_revision": session.map.content_revision,
		"vehicle": session.vehicle_config.id, "vehicle_revision": session.vehicle_config.content_revision,
		"assist": assist, "control_scale": control_scale, "friendly_race": friendly,
		"tutorial": session.tutorial != null,
		"load_ms": (now - load_started) / 1000.0,
		"benchmark_eligible": not synthetic and DisplayServer.get_name() != "headless",
		"warmup_driving_seconds": 5,
	}, now)
	var base := "res://.godot/perf_reports" if "--test-mode" in OS.get_cmdline_user_args() else "user://perf_reports"
	report_path = "%s/race-%d-%d.json" % [base, int(Time.get_unix_time_from_system()), now]
	warmup_us = 0
	profile_last_us = now
	profile_previous_racing = false
	memory_last_us = 0

func _sample_report() -> void:
	if frame_report == null or not is_instance_valid(session):
		return
	var now := Time.get_ticks_usec()
	var racing := not get_tree().paused and session.phase == RaceSession.Phase.RACING
	if racing and profile_previous_racing:
		warmup_us += now - profile_last_us
	var phase := "countdown"
	if get_tree().paused:
		phase = "paused"
	elif session.phase == RaceSession.Phase.FINISHED:
		phase = "finished"
	elif racing:
		phase = "warmup" if warmup_us < 5000000 else "driving"
	frame_report.sample(now, phase)
	profile_last_us = now
	profile_previous_racing = racing
	if now - memory_last_us >= 1000000:
		frame_report.peak_engine_static_bytes = maxi(frame_report.peak_engine_static_bytes, int(Performance.get_monitor(Performance.MEMORY_STATIC)))
		memory_last_us = now

func _write_report(reason: String) -> Error:
	if frame_report == null:
		return OK
	frame_report.metadata["save_reason"] = reason
	var error := frame_report.write_json(report_path, Time.get_ticks_usec())
	if error == OK:
		print("PERF REPORT: " + ProjectSettings.globalize_path(report_path))
	else:
		push_warning("Could not save performance report: " + str(error))
	return error

func _finish_report(reason: String) -> void:
	_write_report(reason)
	frame_report = null

func _exit_tree() -> void:
	shutting_down = true
	if active_warmup:
		active_warmup.close()
		active_warmup = null
	# Unwind awaits while the script still exists, releasing their local resources.
	transition_frame.emit()
	_finish_report("application_exit")
