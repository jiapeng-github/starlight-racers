class_name RaceHUD
extends Control

signal pause_requested
signal rescue_requested
const INK := Color("12354f")
var session: RaceSession
var minimap: RouteMinimap
var lap: Label
var timer: Label
var rank: Label
var rank_total: Label
var sector: Label
var speed: Label
var speed_unit: Label
var message: Label
var pads: Dictionary = {}
var pad_icons: Dictionary = {}
var pad_labels: Dictionary = {}
var pause_button: Button
var rescue_button: Button
var pause_skin: RaceHUDSurface
var rescue_skin: RaceHUDSurface
var info: RaceHUDSurface
var sector_skin: RaceHUDSurface
var speed_skin: RaceHUDSurface
var medal: RaceHUDSurface
var trophy: TextureRect
var lap_icon: TextureRect
var clock_icon: TextureRect
var pin_icon: TextureRect
var divider: ColorRect
var tutorial_label: Label
var skip_button: Button
var control_scale := 1.0
var last_view_size := Vector2.ZERO
var layout: Dictionary = {}
var safe_override := Rect2()
var partner_tags: Array[Label] = []
var feedback: Label

func surface(parent: Node, skin: String = "cream", radius: float = 24) -> RaceHUDSurface:
	var node := RaceHUDSurface.new()
	node.skin = skin
	node.roundness = radius
	parent.add_child(node)
	return node

func label(parent: Node, value: String = "") -> Label:
	var node := UIStyle.label(value)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.clip_text = true
	parent.add_child(node)
	return node

func icon(parent: Node, name_: String, tint: Color = INK) -> TextureRect:
	var node := TextureRect.new()
	node.texture = load("res://assets/ui/race/"+name_+".svg")
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.modulate = tint
	parent.add_child(node)
	return node

func round_button(callback: Callable, icon_name: String) -> Button:
	var node := Button.new()
	node.pressed.connect(callback)
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled"]:
		node.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("2cc4d6")
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(60)
	node.add_theme_stylebox_override("focus",focus)
	add_child(node)
	var back := surface(node,"cream",200)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glyph := icon(node,icon_name)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.anchor_left = .22
	glyph.anchor_right = .78
	glyph.anchor_top = .22
	glyph.anchor_bottom = .78
	return node

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = GarageStyle.theme()
	# Project world anchors into bounded screen labels; distance never scales the font.
	for opponent in session.opponents if session != null else []:
		var tag := label(self, opponent.racer_name)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("173b4de8")
		style.border_color = opponent.racer_color.lightened(.25)
		style.set_border_width_all(1)
		style.set_corner_radius_all(12)
		tag.add_theme_stylebox_override("normal", style)
		tag.add_theme_color_override("font_color", Color("fff9e9"))
		tag.visible = false
		partner_tags.append(tag)
	info = surface(self,"cream",60)
	medal = surface(info,"aqua",100)
	trophy = icon(medal,"trophy",Color.WHITE)
	rank = label(info)
	rank_total = label(info)
	lap = label(info)
	timer = label(info)
	lap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lap_icon = icon(info,"flag")
	clock_icon = icon(info,"clock")
	divider = ColorRect.new()
	divider.color = Color("e9d7b5")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(divider)
	sector_skin = surface(self,"cream",50)
	pin_icon = icon(sector_skin,"pin",Color("2995a6"))
	sector = label(sector_skin)
	speed_skin = surface(self,"cream",60)
	speed = label(speed_skin)
	speed_unit = label(speed_skin,"km/h")
	var number_font := SystemFont.new()
	number_font.font_names = PackedStringArray(["Menlo","Roboto Mono","monospace"])
	number_font.font_weight = 600
	for node in [speed,rank,timer]: node.add_theme_font_override("font",number_font)
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speed_unit.add_theme_color_override("font_color",Color("42647a"))
	message = label(self)
	message.add_theme_color_override("font_color",Color("fff4ce"))
	message.add_theme_color_override("font_outline_color",INK)
	message.add_theme_constant_override("outline_size",5)
	for action in ["left","right","boost"]:
		var panel := surface(self,"gold" if action=="boost" else "cream",200 if action=="boost" else 28)
		pads[action] = panel
		pad_icons[action] = icon(panel,action,Color.WHITE if action=="boost" else INK)
		pad_labels[action] = label(panel)
	pause_button = round_button(func(): pause_requested.emit(),"pause")
	pause_button.tooltip_text = "暂停"
	pause_skin = pause_button.get_child(0)
	rescue_button = round_button(func(): rescue_requested.emit(),"rescue")
	rescue_button.tooltip_text = "回到赛道"
	rescue_skin = rescue_button.get_child(0)
	tutorial_label = label(self)
	tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hint_style := GarageStyle.card(Color("fff5de"))
	hint_style.set_content_margin_all(8)
	tutorial_label.add_theme_stylebox_override("normal",hint_style)
	skip_button = UIStyle.button("跳过教学",func(): session.skip_tutorial())
	skip_button.custom_minimum_size = Vector2.ZERO
	skip_button.gui_input.connect(_on_skip_touch)
	add_child(skip_button)
	minimap = RouteMinimap.new()
	minimap.session = session
	add_child(minimap)
	feedback = label(self)
	var feedback_style := GarageStyle.card(Color("fff7df"))
	feedback_style.set_corner_radius_all(22)
	feedback_style.content_margin_top = 6
	feedback_style.content_margin_bottom = 6
	feedback_style.content_margin_left = 12
	feedback_style.content_margin_right = 12
	feedback.add_theme_stylebox_override("normal", feedback_style)
	feedback.visible = false
	resized.connect(relayout)
	relayout()

# Buttons normally activate through the emulated primary mouse. Godot also
# routes each raw touch release to the Control where that finger pressed.
func _on_skip_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed:
		if not event.canceled and Rect2(Vector2.ZERO, skip_button.size).has_point(event.position):
			session.skip_tutorial()
			skip_button.accept_event()

func place(node: Control, rect: Rect2, font_size: float = 0) -> void:
	if font_size > 0: node.add_theme_font_size_override("font_size",maxi(12,roundi(font_size)))
	node.position = rect.position
	node.size = rect.size

func local_rect(x: float, y: float, w: float, h: float, unit: float) -> Rect2:
	return Rect2(Vector2(x,y)*unit,Vector2(w,h)*unit)

func relayout() -> void:
	if info == null: return
	DriveInput.clear()
	layout = DeviceLayout.compute(get_viewport_rect().size,safe_override if safe_override.has_area() else DeviceLayout.safe_rect(get_viewport()),control_scale)
	var u: float = layout.unit
	for action in pads:
		place(pads[action],layout[action])
		pads[action].roundness = 200 if action=="boost" else 28*u
		pads[action].refresh()
		DriveInput.touch.regions[action] = pads[action].get_global_rect()
		var s: float = layout[action].size.x
		place(pad_icons[action],Rect2(Vector2.ONE*s*.23,Vector2.ONE*s*.54))
		place(pad_labels[action],Rect2(Vector2(s*.1,s*.2),Vector2(s*.8,s*.6)),s*.28)
	place(pause_button,layout.pause)
	place(rescue_button,layout.rescue)
	var rank_width := 212.0 * u if session.friendly else 0.0
	if not session.friendly:
		var compact_info: Rect2 = layout.info
		compact_info.size.x -= 212.0 * u
		layout.info = compact_info
	for control in [medal, rank, rank_total, divider]:
		control.visible = session.friendly
	place(info,layout.info)
	var ih: float = info.size.y
	place(medal,Rect2(Vector2(17*u,(ih-64*u)*.5-2),Vector2.ONE*64*u))
	place(trophy,local_rect(11,10,42,42,u))
	place(rank,Rect2(Vector2(91*u,6),Vector2(65*u,ih-16)),58*u)
	place(rank_total,Rect2(Vector2(157*u,6),Vector2(42*u,ih-16)),25*u)
	place(divider,Rect2(Vector2(210*u,14*u),Vector2(maxf(1,2*u),ih-28*u)))
	var row_height := (ih-16*u)*.5
	place(lap_icon,Rect2(Vector2(rank_width + 18*u,8*u+(row_height-24*u)*.5),Vector2.ONE*24*u))
	place(clock_icon,Rect2(Vector2(rank_width + 18*u,8*u+row_height+(row_height-24*u)*.5),Vector2.ONE*24*u))
	place(lap,Rect2(Vector2(rank_width + 54*u,6*u),Vector2(160*u,row_height)),24*u)
	place(timer,Rect2(Vector2(rank_width + 54*u,6*u+row_height),Vector2(160*u,row_height)),25*u)
	place(sector_skin,layout.sector)
	var sh: float = sector_skin.size.y
	place(pin_icon,Rect2(Vector2(15*u,(sh-22*u)*.5-2),Vector2(20,22)*u))
	place(sector,Rect2(Vector2(40*u,4),Vector2(sector_skin.size.x-54*u,sh-12)),maxf(14,21*u))
	place(speed_skin,layout.speed)
	var sw: float = speed_skin.size.x
	var h: float = speed_skin.size.y
	place(speed,Rect2(Vector2(12*u,5),Vector2(sw*.57,h-14)),maxf(26,38*u))
	place(speed_unit,Rect2(Vector2(sw*.69,5),Vector2(sw*.24,h-14)),maxf(12,15*u))
	place(minimap,layout.minimap)
	var safe: Rect2 = layout.safe
	var hint_y := maxf(layout.info.end.y,layout.minimap.end.y)+12*u
	place(message,Rect2(Vector2(safe.position.x,hint_y),Vector2(safe.size.x,110*u)),74*u)
	var hint_width := minf(480*u,safe.size.x*.64)
	var skip_width := maxf(100*u,92)
	var hint_left := safe.get_center().x-(hint_width+skip_width+10*u)*.5
	place(tutorial_label,Rect2(Vector2(hint_left,hint_y),Vector2(hint_width,maxf(56,52*u))),20*u)
	place(skip_button,Rect2(Vector2(hint_left+hint_width+10*u,hint_y),Vector2(skip_width,maxf(56,52*u))),16*u)
	var feedback_size := Vector2(clampf(340*u,232,380),maxf(36,46*u))
	var feedback_rect := Rect2(Vector2(safe.get_center().x-feedback_size.x*.5,layout.sector.end.y+8*u),feedback_size)
	if feedback_rect.intersects(layout.info.grow(6)) or feedback_rect.intersects(layout.minimap.grow(6)):
		feedback_rect.position.y = hint_y
	place(feedback,feedback_rect,maxf(16,22*u))
	for tag in partner_tags:
		place(tag,Rect2(Vector2.ZERO,Vector2(clampf(74*u,56,88),clampf(30*u,24,36))),clampf(18*u,14,21))
	last_view_size = get_viewport_rect().size

func _update_partner_tags() -> void:
	var occupied: Array[Rect2] = []
	for key in ["info","sector","minimap","pause","left","right","boost","rescue","speed"]:
		occupied.append(layout[key].grow(5))
	if tutorial_label.visible: occupied.append(tutorial_label.get_rect().grow(5))
	if skip_button.visible: occupied.append(skip_button.get_rect().grow(5))
	if feedback.visible: occupied.append(feedback.get_rect().grow(5))
	var safe: Rect2 = layout.safe
	# The foreground car and its driving controls always have priority over name tags.
	occupied.append(Rect2(Vector2(safe.get_center().x-safe.size.x*.15,safe.position.y+safe.size.y*.66),Vector2(safe.size.x*.3,safe.size.y*.34)))
	var indices := range(partner_tags.size())
	indices.sort_custom(func(a, b): return session.camera.global_position.distance_squared_to(session.opponents[a].global_position) < session.camera.global_position.distance_squared_to(session.opponents[b].global_position))
	for tag in partner_tags: tag.visible = false
	var shown := 0
	for i in indices:
		if shown >= 4: break
		var tag := partner_tags[i]
		tag.visible = false
		if not session.friendly or session.phase == RaceSession.Phase.FINISHED: continue
		var opponent := session.opponents[i]
		if opponent.finish_time >= 0: continue
		var anchor := opponent.global_position + opponent.global_basis.y * opponent.nameplate_height
		var camera := session.camera
		var distance := camera.global_position.distance_to(anchor)
		if distance < 4 or distance > 100 or camera.is_position_behind(anchor): continue
		var projected := camera.unproject_position(anchor)
		var bounds := Rect2(projected-Vector2(tag.size.x*.5,tag.size.y+6),tag.size)
		if not safe.grow(-6).encloses(bounds): continue
		var blocked := false
		for rect in occupied:
			if rect.intersects(bounds):
				blocked = true
				break
		if blocked: continue
		var query := PhysicsRayQueryParameters3D.create(camera.global_position,anchor,1,[session.car.get_rid()])
		if not session.get_world_3d().direct_space_state.intersect_ray(query).is_empty(): continue
		tag.position = bounds.position
		tag.visible = true
		shown += 1
		occupied.append(bounds.grow(4))

func _process(_delta: float) -> void:
	if session == null or not is_instance_valid(session): return
	if last_view_size != get_viewport_rect().size: relayout()
	if session.friendly:
		rank.text = str(session.placement())
		rank_total.text = "/ %d" % (session.opponents.size() + 1)
	lap.text = "第 %d / %d 圈" % [session.progress.current_lap(),session.map.laps]
	timer.text = "%02d:%04.1f" % [int(session.elapsed)/60,fmod(session.elapsed,60)]
	sector_skin.visible = session.track.has_method("sector_name")
	if sector_skin.visible: sector.text = session.track.sector_name(session.car.global_position)
	speed.text = str(maxi(0,roundi(session.car.speed*3.6)))
	message.text = str(maxi(1,ceili(session.countdown))) if session.phase==RaceSession.Phase.COUNTDOWN else ""
	var teaching := session.tutorial != null and session.tutorial.step!=DriveTutorial.Step.DONE and session.phase==RaceSession.Phase.RACING
	tutorial_label.visible = teaching or (session.phase==RaceSession.Phase.RACING and session.car.stuck_seconds>.6)
	tutorial_label.text = session.tutorial.prompt() if teaching else "卡住了？点击圆形回转箭头继续"
	skip_button.visible = teaching
	feedback.visible = session.phase == RaceSession.Phase.RACING and session.feedback_remaining > 0 and not tutorial_label.visible
	feedback.text = session.feedback_text
	feedback.modulate.a = minf(1, session.feedback_remaining / .3)
	_update_partner_tags()
	var boosting := session.car.boost_remaining>0
	var cooldown := session.car.cooldown_remaining>0 and not boosting
	speed_skin.set_state("aqua" if boosting else "cream")
	pad_labels.boost.text = "%.0f 秒" % ceilf(session.car.cooldown_remaining) if cooldown else ""
	pad_labels.boost.visible = cooldown
	pad_icons.boost.visible = not cooldown
	for action in pads:
		var down := DriveInput.touch.is_held(action) or Input.is_action_pressed({"left":"steer_left","right":"steer_right","boost":"boost"}[action])
		if action=="boost":
			pads[action].set_state("aqua" if boosting else ("cooldown" if cooldown else "gold"),down or boosting)
		else:
			pads[action].set_state("aqua" if down else "cream",down)
			pad_icons[action].modulate = Color.WHITE if down else INK
	pause_skin.set_state("aqua" if pause_button.is_pressed() else "cream",pause_button.is_pressed())
	rescue_skin.set_state("aqua" if rescue_button.is_pressed() else "cream",rescue_button.is_pressed())
