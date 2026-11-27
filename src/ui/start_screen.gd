class_name StartScreen
extends Control
## Illustrated title page. Text and controls remain native, touchable UI.

signal start_requested
const BACKDROP := "res://assets/ui/title_screen/adventure-panorama-v1.png"
var artwork: Texture2D
var emblem: TextureRect
var title: Label
var wordmark: Label
var tagline: Label
var start_button: Button
var sound_button: Button
var hint: Label
var safe_override := Rect2()
var entering := false
var entry_message := ""
var drift: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = GarageStyle.theme()
	artwork = load(BACKDROP)
	emblem = TextureRect.new()
	emblem.texture = GarageStyle.icon("star-orbit")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(emblem)
	title = _text("星途赛车", Color("fff5d8"))
	title.add_theme_font_override("font", GarageStyle.headline_font())
	title.add_theme_color_override("font_outline_color", Color("144467"))
	title.add_theme_constant_override("outline_size", 5)
	title.add_theme_color_override("font_shadow_color", Color(0.02, 0.12, 0.24, 0.65))
	title.add_theme_constant_override("shadow_offset_y", 5)
	wordmark = _text("S T A R L I G H T   R A C E R S", Color("b9ecf4"))
	tagline = _text("下一段冒险，等你出发", Color("fff5dc"))
	for label in [wordmark, tagline]:
		label.add_theme_color_override("font_shadow_color", Color(0.02, 0.10, 0.22, 0.8))
		label.add_theme_constant_override("shadow_offset_y", 2)
	start_button = Button.new()
	start_button.text = "开始游戏"
	start_button.icon = GarageStyle.icon("launch-arrow")
	start_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	start_button.expand_icon = true
	start_button.add_theme_font_override("font", GarageStyle.headline_font())
	GarageStyle.skin_button(start_button, "gold")
	start_button.pressed.connect(_request_start)
	add_child(start_button)
	sound_button = Button.new()
	GarageStyle.skin_button(sound_button, "circle")
	sound_button.pressed.connect(_toggle_sound)
	add_child(sound_button)
	_sync_sound()
	hint = _text("", Color("f4f4e6"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_outline_color", Color("103451"))
	hint.add_theme_constant_override("outline_size", 5)
	resized.connect(relayout)
	relayout()

func _text(value: String, color: Color) -> Label:
	var label := UIStyle.label(value)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label

func _draw() -> void:
	if artwork == null or size.x <= 0 or size.y <= 0: return
	var source := artwork.get_size()
	var fill := maxf(size.x / source.x, size.y / source.y)
	var crop_size := size / fill
	# Keep the explorer at the right edge visible on squarer tablets.
	var origin := (source - crop_size) * Vector2(1.0, 0.5)
	draw_texture_rect_region(artwork, Rect2(Vector2.ZERO, size), Rect2(origin, crop_size))
	# Restrained shading behind the title; preserve the warm road and car colors.
	var shade := 0.48 if size.y > size.x else 0.28
	var dark := Color(0.02, 0.10, 0.23, shade)
	var clear := Color(0.02, 0.10, 0.23, 0)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x * .70,0),Vector2(size.x * .70,size.y),Vector2(0,size.y)]), PackedColorArray([dark,clear,clear,dark]))

func relayout() -> void:
	if not is_instance_valid(title): return
	var safe := safe_override if safe_override.has_area() else DeviceLayout.safe_rect(get_viewport())
	var portrait := safe.size.y > safe.size.x
	var tablet := safe.size.x / safe.size.y < 1.5 and not portrait
	var unit := clampf(minf(safe.size.x / 1280.0, safe.size.y / 720.0), 0.5, 1.35)
	var margin := maxf(20, 52 * unit)
	var left := safe.position.x + margin
	var column_width := minf(420 * unit, safe.size.x - margin * 2)
	var title_y := safe.position.y + safe.size.y * (0.26 if tablet else 0.30)
	if portrait:
		column_width = safe.size.x - margin * 2
		title_y = safe.position.y + safe.size.y * 0.26
	var font_size := int(minf(76 * unit, column_width / 4.25))
	title.add_theme_font_size_override("font_size", font_size)
	title.position = Vector2(left, title_y)
	var title_height := font_size * 1.4
	title.set_deferred("size", Vector2(column_width, title_height))
	wordmark.add_theme_font_size_override("font_size", maxi(10, int(15 * unit)))
	wordmark.position = Vector2(left + 5 * unit, title_y + title_height + 3 * unit)
	wordmark.set_deferred("size", Vector2(column_width, 26 * unit))
	tagline.add_theme_font_size_override("font_size", maxi(15, int(21 * unit)))
	tagline.position = Vector2(left + 5 * unit, wordmark.position.y + 46 * unit)
	tagline.set_deferred("size", Vector2(column_width, 36 * unit))
	emblem.size = Vector2.ONE * (92 * unit)
	emblem.position = Vector2(left - 5 * unit, title_y - emblem.size.y - 10 * unit)
	if drift: drift.kill()
	drift = create_tween().set_loops()
	drift.tween_property(emblem, "position:y", emblem.position.y - 5 * unit, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(emblem, "position:y", emblem.position.y, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var button_width := minf(maxf(240, 340 * unit), safe.size.x - margin * 2)
	var button_height := maxf(56, 78 * unit)
	var button_y := safe.position.y + safe.size.y * 0.73
	var button_x := left
	if tablet or portrait:
		button_x = safe.get_center().x - button_width / 2
		button_y = safe.end.y - button_height - maxf(62, 72 * unit)
	start_button.add_theme_font_size_override("font_size", maxi(24, int(32 * unit)))
	start_button.add_theme_constant_override("icon_max_width", int(34 * unit))
	start_button.position = Vector2(button_x, button_y)
	start_button.size = Vector2(button_width, button_height)
	start_button.disabled = entering or portrait
	var sound_size := maxf(48, 56 * unit)
	sound_button.size = Vector2.ONE * sound_size
	sound_button.position = Vector2(safe.end.x - margin - sound_size, safe.position.y + maxf(16, 24 * unit))
	sound_button.add_theme_constant_override("icon_max_width", int(sound_size * 0.48))
	hint.add_theme_font_size_override("font_size", maxi(14, int(16 * unit)))
	hint.position = start_button.position + Vector2(-40 * unit, button_height + 12 * unit)
	hint.size = Vector2(button_width + 80 * unit, 30 * unit)
	hint.text = "请横置设备，开启冒险" if portrait else entry_message
	queue_redraw()

func _request_start() -> void:
	if entering or start_button.disabled: return
	start_requested.emit()

func set_entry_status(active: bool, message: String = "") -> void:
	entering = active
	entry_message = message
	relayout()

func _toggle_sound() -> void:
	GameAudio.set_muted(not bool(SaveStore.data.settings.audio_muted))
	SaveStore.flush()
	_sync_sound()

func _sync_sound() -> void:
	sound_button.accessibility_name = "开启声音" if SaveStore.data.settings.audio_muted else "静音"
	sound_button.icon = load("res://assets/ui/icons/sound-off.svg" if SaveStore.data.settings.audio_muted else "res://assets/ui/icons/sound.svg")

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		if not start_button.disabled:
			start_button.pressed.emit()
			get_viewport().set_input_as_handled()

