class_name LoadingScreen
extends Control

signal return_requested
var title: Label
var destination: Label
var detail: Label
var progress: ProgressBar
var back: Button
var card: PanelContainer
var star: TextureRect
var clock := 0.0
var previous_back_behavior := true

func _ready() -> void:
	previous_back_behavior = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color("103b54")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	card = PanelContainer.new()
	card.theme = GarageStyle.theme()
	var panel_style := GarageStyle.card(Color("fff8e8"), Color("ebc56d"), 28)
	panel_style.set_content_margin_all(0)
	card.add_theme_stylebox_override("panel", panel_style)
	add_child(card)
	var margin := MarginContainer.new()
	for edge in ["left", "top", "right", "bottom"]: margin.add_theme_constant_override("margin_" + edge, 16)
	card.add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	star = TextureRect.new()
	star.texture = load("res://assets/ui/garage-redesign/star-orbit.svg")
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star.custom_minimum_size.y = 32
	column.add_child(star)
	title = UIStyle.label("准备出发", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	destination = UIStyle.label("", 20)
	destination.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(destination)
	progress = ProgressBar.new()
	progress.custom_minimum_size.y = 14
	progress.show_percentage = false
	for state in ["background", "fill"]:
		var color := Color("dce8e8") if state == "background" else Color("10b8cc")
		var style := GarageStyle.card(color, color, 7)
		style.set_content_margin_all(0)
		style.shadow_size = 0
		progress.add_theme_stylebox_override(state, style)
	column.add_child(progress)
	detail = UIStyle.label("正在准备", 16)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(detail)
	back = UIStyle.button("回到车库", func(): return_requested.emit())
	GarageStyle.skin_button(back, "quiet")
	back.custom_minimum_size.y = 44
	column.add_child(back)
	resized.connect(_layout)
	_layout.call_deferred()

func _layout() -> void:
	if not is_instance_valid(card): return
	var safe := DeviceLayout.safe_rect(get_viewport())
	card.size = Vector2(minf(500, safe.size.x - 32), minf(320, safe.size.y - 24))
	card.position = safe.get_center() - card.size * .5

func update_stage(value: float, message: String) -> void:
	progress.value = maxf(progress.value, clampf(value, 0, 100))
	detail.text = message

func _process(delta: float) -> void:
	clock += delta
	star.modulate.a = .85 + .15 * sin(clock * 3.0)

func _exit_tree() -> void:
	get_tree().quit_on_go_back = previous_back_behavior
