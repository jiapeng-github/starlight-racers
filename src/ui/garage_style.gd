class_name GarageStyle
extends RefCounted
const INK := Color("173e58")
const ART := "res://assets/ui/garage-redesign/"

static func surface(control: Control, kind: String = "cream") -> GarageSurface:
	# Keep actual text, controls and input independent from the decorative skin.
	if control is Panel or control is PanelContainer:
		control.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	if control is Label:
		control.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	return GarageSurface.attach(control,kind)

static func skin_button(button: Button, normal_skin: String, selected_skin: String = "") -> GarageSurface:
	var horizontal_padding := 20.0 if normal_skin == "gold" else 12.0
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var spacing := StyleBoxEmpty.new()
		spacing.set_content_margin(SIDE_LEFT,horizontal_padding)
		spacing.set_content_margin(SIDE_RIGHT,horizontal_padding)
		spacing.set_content_margin(SIDE_TOP,0)
		spacing.set_content_margin(SIDE_BOTTOM,0)
		button.add_theme_stylebox_override(state,spacing)
	# Native Button icons default to the left edge, even without a text label.
	# Expanded icons retain a 44px button's bounds and shrink within its padding.
	# Rotation buttons receive their icon-only layout after creation.
	if normal_skin == "circle":
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.expand_icon = true
	var focus := card(Color.TRANSPARENT,Color("54d8e8"),100 if normal_skin == "circle" else 18)
	focus.shadow_size = 0
	focus.set_border_width_all(2)
	focus.set_content_margin_all(0)
	button.add_theme_stylebox_override("focus",focus)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var skin := GarageSurface.attach(button,normal_skin)
	skin.bind_button(button,normal_skin,selected_skin)
	return skin

static func sync_button(button: Button) -> void:
	var skin := button.get_node_or_null("ConceptSurface") as GarageSurface
	if skin: skin.sync_button()

static func icon(name: String) -> Texture2D:
	return load(ART+name+".svg")

static func headline_font() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC","Noto Sans CJK SC","Droid Sans Fallback","sans-serif"])
	font.font_weight = 900
	font.font_italic = true
	return font

static func card(color: Color, border: Color = Color("e1d1b7"), radius: int = 24) -> StyleBoxFlat:
	var box := UIStyle.panel(color, border)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0.12, 0.22, 0.25, 0.10)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 3)
	return box
static func vehicle_card(selected: bool) -> StyleBoxFlat:
	var box := card(Color("ecfaf9") if selected else Color("fffcf5"), Color("23acc1") if selected else Color("e8decd"),18)
	box.set_border_width_all(3 if selected else 1)
	box.shadow_size = 4 if selected else 0
	box.shadow_color = Color(0.07,0.61,0.67,0.16)
	return box
static func theme() -> Theme:
	var result := UIStyle.theme()
	var font := result.default_font as SystemFont
	font.font_weight = 550
	for kind in ["Label", "Button", "OptionButton", "CheckButton"]:
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			result.set_color(state, kind, INK)
	for kind in ["Button", "OptionButton"]:
		result.set_stylebox("normal", kind, card(Color("fffcf5"),Color("e7ddcc"),16))
		result.set_stylebox("hover", kind, card(Color("ffffff"), Color("52b6c8"),16))
		result.set_stylebox("pressed", kind, card(Color("d9f4f4"), Color("25abc0"),16))
		result.set_stylebox("focus", kind, card(Color(0,0,0,0), Color("42bcd4")))
	result.set_icon("checked", "CheckButton", load("res://assets/ui/icons/toggle-on.svg"))
	result.set_icon("unchecked", "CheckButton", load("res://assets/ui/icons/toggle-off.svg"))
	for kind in ["Button", "OptionButton"]:
		result.set_stylebox("disabled", kind, card(Color("e0ddd5"), Color("c7c5bd")))
		result.set_color("font_disabled_color",kind,Color("7a8587"))
		result.set_stylebox("hover_pressed",kind,card(Color("54cde0"),Color("dcfcff")))
	return result
