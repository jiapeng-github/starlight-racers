extends Control

signal retry_requested
signal garage_requested

var summary: Dictionary
var safe_override := Rect2()
var panel: Panel
var context: Label
var context_icon: TextureRect
var hero_art: ResultCelebration
var vehicle_name: Label
var medal: Panel
var placement: Label
var placement_caption: Label
var heading: Label
var encouragement: Label
var stat_panels: Array[Panel] = []
var stat_captions: Array[Label] = []
var stat_values: Array[Label] = []
var stat_icons: Array[TextureRect] = []
var record_card: Panel
var record_icon: TextureRect
var record_status: Label
var retry_button: Button
var garage_button: Button

func _ready() -> void:
	theme = GarageStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(.025,.09,.15,.84)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = Panel.new()
	panel.name = "ResultsCard"
	add_child(panel)
	GarageStyle.surface(panel,"cream")
	context_icon = _icon("res://assets/ui/race/flag.svg",panel)
	context_icon.modulate = GarageStyle.INK
	context = _label("%s  ·  %s" % [summary.map,"友谊赛" if summary.friendly else "自由试驾"])
	context.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	context.add_theme_color_override("font_color",Color("587480"))
	hero_art = ResultCelebration.new()
	hero_art.setup(summary)
	panel.add_child(hero_art)
	vehicle_name = _label(summary.vehicle)
	vehicle_name.add_theme_color_override("font_color",Color("eafcfd"))
	medal = Panel.new()
	var medal_style := GarageStyle.card(Color("ffe68b") if summary.friendly and int(summary.place) == 1 else Color("e3f9f4"),Color("fff8d6"),100)
	medal_style.shadow_color = Color(.01,.08,.16,.28)
	medal_style.shadow_size = 8
	medal.add_theme_stylebox_override("panel",medal_style)
	panel.add_child(medal)
	placement = _label(str(summary.place) if summary.friendly else "★",medal)
	placement.add_theme_font_override("font",GarageStyle.headline_font())
	placement_caption = _label("/ %d 名"%summary.racers if summary.friendly else "完赛",medal)
	heading = _label(_heading_text())
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.add_theme_font_override("font",GarageStyle.headline_font())
	encouragement = _label(_encouragement_text())
	encouragement.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	encouragement.add_theme_color_override("font_color",Color("587480"))
	var values := [format_time(summary.seconds),format_time(summary.best),"%d 次"%summary.rescues]
	for i in 3:
		var card := Panel.new()
		panel.add_child(card)
		stat_panels.append(card)
		if i == 0:
			GarageStyle.surface(card,"map").set_radius(22)
		else:
			var style := GarageStyle.card(Color("f1f8f4") if i == 1 else Color("fffaf0"),Color("dbe9e1") if i == 1 else Color("e9deca"),18)
			style.set_content_margin_all(0)
			style.shadow_size = 0
			card.add_theme_stylebox_override("panel",style)
		var caption := _label(["本次用时","个人最佳","救援次数"][i],card)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		caption.add_theme_color_override("font_color",Color("cfedf0") if i == 0 else Color("587480"))
		stat_captions.append(caption)
		var value := _label(values[i],card)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		value.add_theme_color_override("font_color",Color("fff9df") if i == 0 else GarageStyle.INK)
		var number_font := SystemFont.new()
		number_font.font_names = PackedStringArray(["Menlo","DejaVu Sans Mono","monospace"])
		value.add_theme_font_override("font",number_font)
		stat_values.append(value)
		var path: String = ["clock","trophy","rescue"][i]
		var icon := _icon("res://assets/ui/race/%s.svg"%path,card)
		if i == 0: icon.modulate = Color("d4fcff")
		elif i == 2: icon.modulate = GarageStyle.INK
		stat_icons.append(icon)
	record_card = Panel.new()
	var record_style := GarageStyle.card(Color("fff0d9") if summary.save_failed else Color("e7f5ec"),Color("ecd2a6") if summary.save_failed else Color("cce8d7"),16)
	record_style.set_content_margin_all(0)
	record_style.shadow_size = 0
	record_card.add_theme_stylebox_override("panel",record_style)
	panel.add_child(record_card)
	record_icon = _icon("res://assets/ui/garage-redesign/star-orbit.svg",record_card)
	record_icon.visible = not summary.save_failed
	record_status = _label(_record_text(),record_card)
	record_status.name = "Detail"
	record_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	record_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	record_status.add_theme_color_override("font_color",Color("985725") if summary.save_failed else Color("26775e"))
	retry_button = UIStyle.button("再跑一次",func(): retry_requested.emit())
	retry_button.name = "Retry"
	retry_button.icon = GarageStyle.icon("launch-arrow")
	retry_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	retry_button.expand_icon = true
	panel.add_child(retry_button)
	GarageStyle.skin_button(retry_button,"gold")
	garage_button = UIStyle.button("回到车库",func(): garage_requested.emit())
	garage_button.name = "Garage"
	panel.add_child(garage_button)
	GarageStyle.skin_button(garage_button,"quiet")
	for button: Button in [retry_button,garage_button]:
		var other := garage_button if button == retry_button else retry_button
		button.focus_next = button.get_path_to(other)
		button.focus_previous = button.get_path_to(other)
	resized.connect(relayout)
	relayout()

func _heading_text() -> String:
	if not summary.friendly: return "试驾完成！"
	return ["冠军时刻！","漂亮的追赶！","坚持到终点！"][clampi(int(summary.place)-1,0,2)]

func _encouragement_text() -> String:
	if not summary.friendly: return "又熟悉了一段路，真棒！"
	return ["率先冲线，这一刻属于你。","每一个弯，都有新的进步。","跑完全程，就是一次成长。"][clampi(int(summary.place)-1,0,2)]

static func format_time(seconds: float) -> String:
	# Round first so the centisecond field carries across minute boundaries.
	var ticks := maxi(0,roundi(seconds*100.0))
	return "%02d:%02d.%02d"%[ticks/6000,(ticks/100)%60,ticks%100]

func _record_text() -> String:
	if summary.save_failed: return "本次纪录暂未保存，请检查存储空间"
	if summary.new_record:
		if not is_finite(float(summary.previous_best)): return "第一份完赛纪录，已保存！"
		return "刷新个人纪录！快了 %.2f 秒"%(summary.previous_best-summary.seconds)
	var gap: float = maxf(0,summary.seconds-summary.best)
	return "追平个人最佳，再接再厉！" if gap < .005 else "距离个人最佳还差 %.2f 秒，下次再挑战！"%gap

func _label(text: String, parent: Control = null) -> Label:
	var label := UIStyle.label(text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else panel).add_child(label)
	return label

func _icon(path: String, parent: Control) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load(path)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

func _place(node: Control, at: Vector2, dimensions: Vector2) -> void:
	node.position = at
	node.set_meta("layout_size",dimensions)
	node.size = dimensions

func _fit_font(label: Control, target: int, minimum: int = 14) -> void:
	var points := target
	var font := label.get_theme_font("font")
	var dimensions: Vector2 = label.get_meta("layout_size",label.size)
	label.add_theme_font_size_override("font_size",points)
	while points > minimum and (font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > dimensions.x-2 or label.get_minimum_size().y > dimensions.y):
		points -= 1
		label.add_theme_font_size_override("font_size",points)
	# A Label expanded by its previous font does not shrink when the font changes.
	label.size = dimensions

func relayout() -> void:
	if not panel: return
	var safe := safe_override if safe_override.has_area() else DeviceLayout.safe_rect(get_viewport())
	var portrait := safe.size.x < safe.size.y
	var compact := safe.size.y < 600 or portrait
	var margin: float = 18 if portrait else (16 if compact else 24)
	var gap: float = 12 if compact else 24
	panel.size = Vector2(minf(1160,safe.size.x-24),minf(790 if portrait else 640,safe.size.y-24))
	panel.position = safe.get_center()-panel.size*.5
	var w := panel.size.x
	var h := panel.size.y
	var inner := w-margin*2
	var header_h: float = 26 if compact else 32
	_place(context_icon,Vector2(margin,margin),Vector2.ONE*header_h)
	_place(context,Vector2(margin+header_h+10,margin),Vector2(inner-header_h-10,header_h))
	_fit_font(context,14 if compact else 19)
	var footer_h: float = 112 if portrait else (52 if compact else 64)
	var footer_y := h-margin-footer_h
	var body_y := margin+header_h+(8 if compact else 12)
	var body_h := footer_y-body_y-(12 if compact else 20)
	var body := Rect2(margin,body_y,inner,body_h)
	var details: Rect2
	if portrait:
		var hero_h := minf(220,body_h*.37)
		_place(hero_art,body.position,Vector2(inner,hero_h))
		details = Rect2(margin,body_y+hero_h+12,inner,body_h-hero_h-12)
	else:
		var hero_w := (inner-gap)*(.40 if compact else .44)
		_place(hero_art,body.position,Vector2(hero_w,body_h))
		details = Rect2(margin+hero_w+gap,body_y,inner-hero_w-gap,body_h)
	var medal_size: float = 64 if compact else 104
	var medal_margin: float = 10 if compact else 18
	_place(medal,hero_art.position+Vector2.ONE*medal_margin,Vector2.ONE*medal_size)
	_place(placement,Vector2(4,2),Vector2(medal_size-8,medal_size*.69))
	_fit_font(placement,40 if compact else 66)
	_place(placement_caption,Vector2(3,medal_size*.69),Vector2(medal_size-6,medal_size*.26))
	_fit_font(placement_caption,14 if compact else 18)
	_place(vehicle_name,hero_art.position+Vector2(8,hero_art.size.y-34),Vector2(hero_art.size.x-16,28))
	_fit_font(vehicle_name,16 if compact else 23)
	_layout_details(details,compact,portrait)
	for button: Button in [retry_button,garage_button]:
		button.custom_minimum_size = Vector2(0,52 if compact else 64)
		button.add_theme_font_size_override("font_size",21 if compact else 28)
		button.add_theme_constant_override("icon_max_width",24 if compact else 30)
		button.add_theme_constant_override("h_separation",16)
	if portrait:
		_place(retry_button,Vector2(margin,footer_y),Vector2(inner,52))
		_place(garage_button,Vector2(margin,footer_y+60),Vector2(inner,52))
	else:
		var secondary_w := (inner-gap)*.36
		_place(garage_button,Vector2(margin,footer_y),Vector2(secondary_w,footer_h))
		_place(retry_button,Vector2(margin+secondary_w+gap,footer_y),Vector2(inner-secondary_w-gap,footer_h))

func _layout_details(rect: Rect2, compact: bool, portrait: bool) -> void:
	var gap: float = 6 if compact and not portrait else (10 if portrait else 14)
	var heading_h: float = 32 if compact and not portrait else (40 if portrait else 56)
	var encouragement_h: float = 22 if compact else 30
	var record_h: float = 38 if compact and not portrait else (48 if portrait else 62)
	var secondary_h: float = 54 if compact and not portrait else (66 if portrait else 92)
	var primary_h := rect.size.y-heading_h-encouragement_h-record_h-secondary_h-gap*4
	_place(heading,rect.position,Vector2(rect.size.x,heading_h))
	_fit_font(heading,28 if compact and not portrait else (32 if portrait else 44))
	_place(encouragement,rect.position+Vector2(0,heading_h),Vector2(rect.size.x,encouragement_h))
	_fit_font(encouragement,14 if compact else 19)
	var primary_y := rect.position.y+heading_h+encouragement_h+gap
	_place(stat_panels[0],Vector2(rect.position.x,primary_y),Vector2(rect.size.x,primary_h))
	var secondary_y := primary_y+primary_h+gap
	var secondary_w := (rect.size.x-gap)*.5
	for i in [1,2]:
		_place(stat_panels[i],Vector2(rect.position.x+(i-1)*(secondary_w+gap),secondary_y),Vector2(secondary_w,secondary_h))
	for i in 3:
		var card := stat_panels[i]
		var inset: float = 10 if compact else 18
		var icon_size: float = 16 if compact else 24
		var caption_h: float = 22 if compact else 26
		if i == 0 and compact and not portrait:
			_place(stat_icons[i],Vector2(inset,(card.size.y-icon_size)*.5),Vector2.ONE*icon_size)
			_place(stat_captions[i],Vector2(inset+icon_size+6,(card.size.y-caption_h)*.5),Vector2(62,caption_h))
			_fit_font(stat_captions[i],14)
			_place(stat_values[i],Vector2(106,4),Vector2(card.size.x-116,card.size.y-8))
			_fit_font(stat_values[i],36)
			continue
		_place(stat_icons[i],Vector2(inset,6 if compact else 12),Vector2.ONE*icon_size)
		_place(stat_captions[i],Vector2(inset+icon_size+6,4 if compact else 10),Vector2(card.size.x-inset*2-icon_size-6,caption_h))
		_fit_font(stat_captions[i],14 if compact else 18)
		var value_y: float = 28 if compact else 40
		_place(stat_values[i],Vector2(inset,value_y),Vector2(card.size.x-inset*2,card.size.y-value_y-(4 if compact else 10)))
		var value_height: float = card.size.y-value_y-(4 if compact else 10)
		var points := mini(64 if i == 0 else 30,roundi(value_height*.85))
		_fit_font(stat_values[i],points,14)
	_place(record_card,Vector2(rect.position.x,rect.end.y-record_h),Vector2(rect.size.x,record_h))
	var icon_w: float = 24 if compact else 36
	_place(record_icon,Vector2(8,(record_h-icon_w)*.5),Vector2.ONE*icon_w)
	var text_x: float = 12 if summary.save_failed else icon_w+16
	_place(record_status,Vector2(text_x,3),Vector2(rect.size.x-text_x-10,record_h-6))
	record_status.add_theme_font_size_override("font_size",14 if compact else 18)

