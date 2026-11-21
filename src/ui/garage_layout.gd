class_name GarageLayout
extends RefCounted
## Composition follows the tablet / phone concept, with native controls over a live 3D stage.
static func place(node: Control, at: Vector2, dimensions: Vector2) -> void:
	node.position = at
	node.size = dimensions

static func apply(app: Node, safe: Rect2, view: Vector2) -> void:
	var compact := safe.size.y < 620 or safe.size.x < 1000
	var scale: float = clampf(safe.size.y/720.0,1.0,1.45) if not compact else 1.0
	var margin: float = 12.0 if compact else 20.0*scale
	var gap: float = 12.0 if compact else 24.0*scale
	var right: float = maxf(228,safe.size.x*.34) if compact else safe.size.x*.345
	var left: float = safe.size.x-right-margin*2-gap
	var top: float = 56.0 if compact else 72.0*scale
	var panel := Rect2(Vector2(safe.end.x-margin-right,safe.position.y+top),Vector2(right,safe.size.y-top-margin))
	var inset: float = 12.0 if compact else 20.0*scale
	var inner_x: float = panel.position.x+inset
	var inner_w: float = panel.size.x-inset*2
	place(app.garage_preview,Vector2.ZERO,view)
	place(app.departure_panel,panel.position,panel.size)
	var launch_h: float = 56.0 if compact else 68.0*scale
	var launch_y: float = panel.end.y-inset-launch_h
	app.launch_button.custom_minimum_size = Vector2(0,launch_h)
	app.launch_button.add_theme_font_size_override("font_size",32 if compact else roundi(42*scale))
	app.launch_button.add_theme_constant_override("icon_max_width",30 if compact else roundi(36*scale))
	app.launch_button.add_theme_constant_override("h_separation",20 if compact else roundi(52*scale))
	place(app.launch_button,Vector2(inner_x,launch_y),Vector2(inner_w,launch_h))
	var mode_h: float = 44.0 if compact else 48.0*scale
	var mode_y: float = launch_y-(4 if compact else 8*scale)-mode_h
	place(app.mode_buttons,Vector2(inner_x,mode_y),Vector2(inner_w,mode_h))
	app.mode_buttons.add_theme_constant_override("separation",8 if compact else roundi(12*scale))
	for i in 2:
		var button: Button = app.mode_buttons.get_child(i)
		button.custom_minimum_size = Vector2(0,mode_h)
		button.add_theme_font_size_override("font_size",16 if compact else roundi(21*scale))
		button.add_theme_constant_override("icon_max_width",20 if compact else roundi(29*scale))
		button.add_theme_constant_override("h_separation",6 if compact else roundi(10*scale))
		button.icon = null if compact and safe.size.x < 760 else GarageStyle.icon("friendly" if i == 0 else "free")
	app.mode_heading.hide()
	app.mode_caption.hide()
	var map_bottom: float = mode_y-(6 if compact else 8*scale)
	var map_h: float = map_bottom-(panel.position.y+inset+40) if compact else 108.0*scale
	map_h = maxf(44,map_h)
	place(app.map_card,Vector2(inner_x,map_bottom-map_h),Vector2(inner_w,map_h))
	app.map_thumbnail.show()
	app.map_caption.add_theme_font_size_override("font_size",17 if compact else roundi(21*scale))
	var map_band := GarageStyle.card(Color("236587"),Color.TRANSPARENT,16)
	map_band.set_content_margin_all(0)
	map_band.content_margin_left = 14
	map_band.content_margin_right = 44
	map_band.corner_radius_top_left = 0
	map_band.corner_radius_top_right = 0
	map_band.shadow_size = 0
	map_band.set_border_width_all(0)
	app.map_caption.add_theme_stylebox_override("normal",map_band)
	app.map_caption.add_theme_color_override("font_color",Color("fffdf1"))
	app._layout_map_card()
	app.departure_heading.visible = compact
	place(app.departure_heading,Vector2(inner_x+4,panel.position.y+8),Vector2(inner_w-8,36))
	app.departure_heading.add_theme_font_size_override("font_size",27)
	# The large-screen right card carries the selected vehicle and its five real attributes.
	app.garage_stats.visible = not compact
	app.garage_footer.visible = compact
	app.garage_name.add_theme_font_size_override("font_size",23 if compact else roundi(36*scale))
	app.garage_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not compact:
		place(app.garage_name,Vector2(inner_x+4,panel.position.y+12*scale),Vector2(inner_w-8,46*scale))
		var stats_y: float = panel.position.y+66*scale
		var stats_h: float = app.map_card.position.y-8*scale-stats_y
		place(app.garage_stats,Vector2(inner_x,stats_y),Vector2(inner_w,stats_h))
		app.garage_stats.mode = "panel"
		app.garage_stats.relayout()
	# Selection cards sit independently on the floor, not in an opaque bottom dashboard.
	var picker_h: float = 68.0 if compact else clampf(safe.size.y*.185,120,190)
	var picker := Rect2(Vector2(safe.position.x+margin,safe.end.y-margin-picker_h),Vector2(left,picker_h))
	place(app.garage_picker,picker.position,picker.size)
	app.garage_picker.add_theme_constant_override("separation",10 if compact else roundi(18*scale))
	for button: Button in app.garage_picker.get_children():
		button.custom_minimum_size = Vector2(0,picker_h)
		var index := button.get_index()
		button.get_node("Caption").text = ["彗星","探险家"][index] if compact else Content.vehicles[index].display_name
		button.get_node("Caption").add_theme_font_size_override("font_size",15 if compact else roundi(22*scale))
		app._layout_vehicle_card(button)
	# Keep original control indices stable, but place reset / auto and properties independently.
	place(app.garage_controls,Vector2.ZERO,view)
	for i in 5:
		var button: Button = app.garage_controls.get_child(i)
		button.visible = i in [2,3] or (compact and i == 4)
		button.custom_minimum_size = Vector2(44,44)
		button.text = "属性  ›" if i == 4 else ""
		button.icon = GarageStyle.icon("reset" if i == 2 else ("auto" if i == 3 else "attributes")) if i >= 2 else null
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width",22 if compact else roundi(28*scale))
		button.add_theme_constant_override("h_separation",6)
		button.add_theme_font_size_override("font_size",17)
	var round_size: float = 44.0 if compact else 52.0*scale
	var stage_bottom: float = picker.position.y-(56 if compact else 12*scale)
	var round_y: float = stage_bottom-round_size-(0 if compact else 14*scale)
	for i in 2:
		place(app.garage_controls.get_child(i+2),Vector2(picker.end.x-(2-i)*(round_size+10),round_y),Vector2.ONE*round_size)
	if compact:
		var name_y: float = picker.position.y-50
		place(app.garage_footer,Vector2(picker.position.x,name_y),Vector2(left,44))
		place(app.garage_name,Vector2(picker.position.x+12,name_y+3),Vector2(left-120,38))
		place(app.garage_attributes_button,Vector2(picker.end.x-108,name_y),Vector2(108,44))
	# The live stage is fitted to the exact free region, keeping both authored cars visible.
	var hero_top: float = safe.position.y+(58 if compact else 142*scale)
	var hero := Rect2(Vector2(safe.position.x+margin*.25,hero_top),Vector2(left+margin*.75,stage_bottom-hero_top))
	app.garage_preview.set_hero_rect(hero)
	# Compact brand mark and two accessible circular utility buttons.
	var header_w: float = 202.0 if compact else 272.0*scale
	var header_h: float = 46.0 if compact else 66.0*scale
	place(app.garage_header,safe.position+Vector2(margin+8,margin),Vector2(header_w,header_h))
	app.garage_header.add_theme_font_size_override("font_size",29 if compact else roundi(38*scale))
	app.garage_header.add_theme_constant_override("line_spacing",0)
	var header_padding := StyleBoxEmpty.new()
	header_padding.content_margin_right = 16 if compact else 18*scale
	app.garage_header.add_theme_stylebox_override("normal",header_padding)
	place(app.garage_emblem,safe.position+Vector2(margin-3,margin-8),Vector2(header_h*1.35,header_h*1.3))
	for i in 2:
		var button: Button = app.sound_button if i == 0 else app.settings_button
		var diameter: float = 44.0 if compact else 54.0*scale
		button.custom_minimum_size = Vector2.ONE*diameter
		place(button,Vector2(safe.end.x-margin-(2-i)*(diameter+12),safe.position.y+(6 if compact else 12*scale)),Vector2.ONE*diameter)
		button.add_theme_constant_override("icon_max_width",24 if compact else roundi(30*scale))
	var settings_size := Vector2(minf(520,safe.size.x-24),minf(640,safe.size.y-24))
	place(app.settings_panel,safe.get_center()-settings_size/2,settings_size)
	place(app.orientation_notice,safe.position+Vector2(margin,120),Vector2(minf(320,safe.size.x-24),48))
