class_name UIStyle
extends RefCounted

static func theme() -> Theme:
	var result := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Droid Sans Fallback", "sans-serif"])
	result.default_font = font
	result.default_font_size = 24
	result.set_color("font_color", "Label", Color("e8f4ff"))
	for type in ["Button", "OptionButton"]:
		result.set_stylebox("normal", type, panel(Color("223f58")))
		result.set_stylebox("hover", type, panel(Color("315f7c")))
		result.set_stylebox("pressed", type, panel(Color("147f9d")))
		result.set_stylebox("focus", type, panel(Color("315f7c"), Color("7de2f2")))
	return result

static func panel(color: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(18)
	style.set_content_margin_all(16)
	if border.a > 0:
		style.border_color = border
		style.set_border_width_all(2)
	return style

static func label(text: String, size: int = 24) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	return node

static func button(text: String, callback: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(160, 64)
	node.pressed.connect(callback)
	return node

