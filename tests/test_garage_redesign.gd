extends Node

var checks := 0
var failures := 0
var reports: Array[Dictionary] = []
var capture := false
const OUT := "res://docs/previews/garage-redesign"
const SIZES := [Vector2i(1280,720),Vector2i(1280,960),Vector2i(1600,1200),Vector2i(1600,720),Vector2i(844,390),Vector2i(667,375)]

func _ready() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 6: await get_tree().process_frame
	if capture: RenderingServer.force_draw()

func click(control: Control) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.pressed = pressed
		get_viewport().push_input(event,true)
		await get_tree().process_frame

func press_escape() -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = pressed
		get_viewport().push_input(event,true)
		await get_tree().process_frame

func check_overlapping_map_tap(app: Node) -> void:
	get_window().size = Vector2i(1280, 800)
	await settle()
	app._relayout()
	app.map_choice.select(0)
	app._update_map_thumbnail(0)
	app._show_map_picker()
	await settle()
	var dialog: GarageMapDialog = app.map_dialog
	var overlap: Rect2 = app.map_button.get_global_rect().intersection(dialog.cards[1].get_global_rect())
	check(overlap.has_area(), "Tablet fixture overlaps the map entry with the unselected map")
	dialog.close()
	await settle()
	if not overlap.has_area(): return

	# Deliver two activations in one input batch before the new overlay could
	# be shown. This covers repeated input landing on the same screen point.
	var point := overlap.get_center()
	for device in [-1, 0]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.device = device
		get_viewport().push_input(motion, true)
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.device = device
			event.position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			get_viewport().push_input(event, true)
	await settle()
	check(is_instance_valid(app.map_dialog), "Repeated input in the opening batch leaves the map picker open")
	check(app.map_choice.selected == 0 and SaveStore.data.garage.map_id == Content.maps[0].id,
		"Opening input does not change or save the highlighted map")
	if is_instance_valid(app.map_dialog):
		await click(app.map_dialog.cards[1])
		await settle()
		check(app.map_dialog == null and app.map_choice.selected == 1, "A new click after opening selects the map")

func check_map_picker(app: Node, safe: Rect2, context: String, dimensions: Vector2i) -> void:
	# Exercise the actual overlay at each supported aspect ratio. No native popup
	# may obscure departure controls or leak touches into the underlying garage.
	for target in [1,0]:
		var previous: int = app.map_choice.selected
		var previous_back_behavior := get_tree().quit_on_go_back
		await click(app.map_button)
		await settle()
		check(is_instance_valid(app.map_dialog),context+" opens custom map picker through GUI input")
		if not is_instance_valid(app.map_dialog): return
		var dialog: Control = app.map_dialog
		check(not get_tree().quit_on_go_back,context+" routes Android Back to the map modal")
		check(dialog.selected_index == previous,context+" opens with the selected map")
		check(safe.grow(1).encloses(dialog.card.get_global_rect()),context+" contains map dialog within safe area")
		check(dialog.cards.size() == Content.maps.size(),context+" exposes every available map")
		for index in dialog.cards.size():
			var button: Button = dialog.cards[index]
			check(button.size.x >= 44 and button.size.y >= 44,context+" keeps map choice touchable")
			check(dialog.card.get_global_rect().grow(1).encloses(button.get_global_rect()),context+" contains map choice in dialog")
			check(not button.get_global_rect().intersects(dialog.close_button.get_global_rect()),context+" separates map choices from close button")
			check(button.button_pressed == (index == previous),context+" marks the currently selected map")
		check(dialog.close_button.size.x >= 44 and dialog.close_button.size.y >= 44,context+" provides a touchable map close button")
		var focus_controls: Array[Control] = [dialog.close_button]
		focus_controls.append_array(dialog.cards)
		for control in focus_controls:
			for direction in ["focus_neighbor_left","focus_neighbor_right","focus_neighbor_top","focus_neighbor_bottom","focus_next","focus_previous"]:
				var path: NodePath = control.get(direction)
				var destination: Node = control.get_node_or_null(path) if not path.is_empty() else null
				check(is_instance_valid(destination) and dialog.is_ancestor_of(destination),context+" keeps "+direction+" navigation within map modal")
		var blocked_candidates: Array[Control] = [app.sound_button,app.settings_button,app.garage_picker.get_child(0),app.garage_picker.get_child(1),app.launch_button]
		var blocked_checks := 0
		for control in blocked_candidates:
			# On a phone the panel covers almost the whole safe area. Its empty
			# header must block controls too, so exclude only modal action targets.
			var point := control.get_global_rect().get_center()
			var hits_modal_action: bool = dialog.close_button.get_global_rect().grow(2).has_point(point)
			for map_entry: Button in dialog.cards:
				hits_modal_action = hits_modal_action or map_entry.get_global_rect().grow(2).has_point(point)
			if hits_modal_action: continue
			var vehicle_before: int = app.selected_vehicle
			var sound_before: float = app.sound_slider.value
			await click(control)
			await settle()
			check(is_instance_valid(app.map_dialog) and not is_instance_valid(app.session),context+" blocks background navigation while choosing map")
			check(app.selected_vehicle == vehicle_before and app.sound_slider.value == sound_before and not app.settings_overlay.visible,context+" blocks background car and utility controls")
			blocked_checks += 1
		check(blocked_checks > 0,context+" verifies background controls beneath the modal")
		if capture and target == 1:
			get_viewport().get_texture().get_image().save_png(OUT+"/map-picker-%dx%d.png"%[dimensions.x,dimensions.y])
		await click(dialog.cards[target])
		await settle()
		check(not is_instance_valid(app.map_dialog),context+" dismisses map picker after selection")
		check(get_tree().quit_on_go_back == previous_back_behavior,context+" restores Android Back behavior after map selection")
		check(app.map_choice.selected == target,context+" applies map selection from visual card")
		check(app.map_caption.text == Content.maps[target].display_name,context+" updates the map name after selection")
		check(app.map_thumbnail.texture != null,context+" retains map preview after selection")
		# Reopening and cancelling must retain the last selection.
		await click(app.map_button)
		await settle()
		check(is_instance_valid(app.map_dialog) and app.map_dialog.selected_index == target,context+" preserves selected map on reopen")
		if is_instance_valid(app.map_dialog):
			if target == 1: await click(app.map_dialog.close_button)
			else: await press_escape()
		await settle()
		check(not is_instance_valid(app.map_dialog) and app.map_choice.selected == target,context+" cancels map picker without changing selection")
		check(get_tree().quit_on_go_back == previous_back_behavior,context+" restores Android Back behavior after map cancellation")
	# The Android notification must close only the modal and preserve the map.
	var previous_back_behavior := get_tree().quit_on_go_back
	var selected_before: int = app.map_choice.selected
	await click(app.map_button)
	await settle()
	if is_instance_valid(app.map_dialog):
		var dialog: Control = app.map_dialog
		var close_count := [0]
		dialog.closed.connect(func(): close_count[0] += 1)
		get_window().go_back_requested.emit()
		get_window().go_back_requested.emit()
		await settle()
		check(close_count[0] == 1 and not is_instance_valid(app.map_dialog),context+" handles repeated Android Back with one modal close")
		check(app.map_choice.selected == selected_before and get_tree().quit_on_go_back == previous_back_behavior,context+" Android Back preserves selection and restores exit behavior")
	else:
		check(false,context+" reopens map modal for Android Back validation")

func hero_bounds(preview: GaragePreview) -> Rect2:
	# Project the real authored vehicle, excluding podium/contact-shadow planes.
	var result := Rect2()
	var has_point := false
	for mesh: MeshInstance3D in preview.car.visual.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null: continue
		var bounds := mesh.get_aabb()
		for corner in 8:
			var point := mesh.global_transform * bounds.get_endpoint(corner)
			if preview.camera.is_position_behind(point): continue
			var projected := preview.camera.unproject_position(point)
			projected *= preview.size / Vector2(preview.viewport.size)
			projected = preview.get_global_transform_with_canvas() * projected
			if not has_point:
				result = Rect2(projected,Vector2.ZERO)
				has_point = true
			else: result = result.expand(projected)
	return result

func check_rotated_framing(app: Node, safe: Rect2, panel: Rect2, picker: Rect2, dimensions: Vector2i, context: String) -> void:
	var preview: GaragePreview = app.garage_preview
	preview.automatic = false
	preview.reset_view()
	preview._fit_camera()
	var baseline_size := preview.camera.size
	var baseline_offset := preview.camera.frustum_offset
	for step in 8:
		preview.pivot.rotation.y = TAU*step/8.0
		var bounds := hero_bounds(preview)
		var rotated_context := context+" at yaw %d"%(step*45)
		check(safe.grow(2).encloses(bounds),rotated_context+" keeps rotated car inside safe screen: "+str(bounds))
		check(not bounds.intersects(panel),rotated_context+" keeps rotated car outside departure panel: "+str(bounds))
		check(not bounds.intersects(picker),rotated_context+" keeps rotated car above vehicle cards: "+str(bounds))
		preview._fit_camera()
		check(absf(preview.camera.size-baseline_size) <= baseline_size*.001,rotated_context+" retains zoom when layout refits")
		check(preview.camera.frustum_offset.distance_to(baseline_offset) <= .001,rotated_context+" retains framing when layout refits")
	# Resize while a long side is facing the camera, then restore dimensions.
	# Resetting the view must produce the same camera as the initial front view.
	preview.pivot.rotation.y = PI*.5
	var original_safe: Rect2 = app.layout_safe_override
	get_window().size = dimensions-Vector2i(32,0)
	if original_safe.has_area():
		app.layout_safe_override = Rect2(original_safe.position,original_safe.size-Vector2(32,0))
	await settle()
	app._relayout()
	await settle()
	get_window().size = dimensions
	app.layout_safe_override = original_safe
	await settle()
	app._relayout()
	await settle()
	preview.reset_view()
	await settle()
	var reset_bounds := hero_bounds(preview)
	check(absf(preview.camera.size-baseline_size) <= baseline_size*.001,context+" preserves zoom after rotated resize and reset")
	check(preview.camera.frustum_offset.distance_to(baseline_offset) <= .001,context+" preserves lens offset after rotated resize and reset")
	check(safe.grow(2).encloses(reset_bounds) and not reset_bounds.intersects(panel) and not reset_bounds.intersects(picker),context+" preserves complete unobstructed car after reset")

func run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	get_window().content_scale_size = Vector2i.ZERO
	get_window().always_on_top = capture
	DirAccess.make_dir_recursive_absolute(OUT)
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await settle()
	await check_overlapping_map_tap(app)
	for dimensions: Vector2i in SIZES:
		get_window().size = dimensions
		var compact := dimensions.y < 620 or dimensions.x < 1000
		app.layout_safe_override = Rect2(36,0,dimensions.x-60,dimensions.y) if compact else Rect2()
		await settle()
		app._relayout()
		await settle()
		var safe: Rect2 = app.layout_safe_override if app.layout_safe_override.has_area() else Rect2(Vector2.ZERO,dimensions)
		for index in 2:
			await click(app.garage_picker.get_child(index))
			await settle()
			var context := "%s %dx%d" % [Content.vehicles[index].id,dimensions.x,dimensions.y]
			check(app.selected_vehicle == index,context+" selects car through actual GUI input")
			var panel: Rect2 = app.departure_panel.get_global_rect()
			var picker: Rect2 = app.garage_picker.get_global_rect()
			check(panel.position.x > safe.position.x+safe.size.x*.5,context+" places departure panel on right")
			check(picker.end.x < panel.position.x,context+" keeps vehicle cards separate from departure")
			check(picker.size.x > safe.size.x*.45,context+" retains wide vehicle selection cards")
			for control in [app.departure_panel,app.garage_picker,app.garage_header,app.settings_button,app.sound_button]:
				check(safe.grow(1).encloses(control.get_global_rect()),context+" keeps "+control.name+" inside safe area")
			var departure_controls: Array[Control] = [app.map_card,app.mode_buttons,app.launch_button]
			for control in departure_controls:
				check(panel.grow(1).encloses(control.get_global_rect()),context+" contains departure control "+control.name)
				check(control.size.y >= 44,context+" provides a full-height departure tap area")
			for i in departure_controls.size():
				for j in range(i+1,departure_controls.size()):
					check(not departure_controls[i].get_global_rect().intersects(departure_controls[j].get_global_rect()),context+" separates departure controls %d/%d: %s / %s" % [i,j,departure_controls[i].get_global_rect(),departure_controls[j].get_global_rect()])
			check(app.map_thumbnail.visible and app.map_thumbnail.texture != null,context+" displays map artwork on tablet and phone")
			check(not app.map_choice.is_visible_in_tree(),context+" keeps the native map dropdown hidden")
			check(app.map_button.is_visible_in_tree(),context+" exposes the visual map selector")
			check(app.map_card.get_global_rect().grow(1).encloses(app.map_button.get_global_rect()),context+" contains actual map selector: "+str(app.map_button.get_global_rect()))
			check(not app.map_button.get_global_rect().intersects(app.mode_buttons.get_global_rect()),context+" separates actual map selector from mode buttons")
			for control in app.garage_controls.get_children():
				if control is Button and control.is_visible_in_tree():
					check(control.size.x >= 44 and control.size.y >= 44,context+" keeps preview buttons touchable")
					check(safe.grow(1).encloses(control.get_global_rect()),context+" keeps preview buttons in safe area")
					check(not control.get_global_rect().intersects(app.garage_name.get_global_rect()),context+" keeps car title unobstructed")
			for button in app.garage_picker.get_children():
				check(button.size.y >= 44,context+" makes each car choice touchable")
				var caption: Label = button.get_node("Caption")
				var text_width := caption.get_theme_font("font").get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x
				check(text_width <= caption.size.x+1,context+" displays the entire car caption: "+caption.text)
				check(button.get_global_rect().grow(1).encloses(caption.get_global_rect()),context+" keeps car caption within its card")
				if not compact:
					check(caption.text == Content.vehicles[button.get_index()].display_name,context+" retains complete vehicle names on tablet")
			for button in app.mode_buttons.get_children():
				check(button.size.x >= 44 and button.size.y >= 44,context+" makes each mode choice touchable")
			if compact:
				check(not app.garage_stats.visible,context+" uses compact attributes entry")
				var property_button: Button = app.get("garage_attributes_button")
				check(is_instance_valid(property_button) and property_button.is_visible_in_tree(),context+" exposes phone attributes entry")
				check(not panel.intersects(app.garage_name.get_global_rect()),context+" retains car name beside showroom")
			else:
				check(app.garage_stats.visible and panel.encloses(app.garage_stats.get_global_rect()),context+" displays statistics in right card")
				check(panel.encloses(app.garage_name.get_global_rect()),context+" places selected name over stats")
				check(not app.garage_stats.get_global_rect().intersects(app.map_card.get_global_rect()),context+" separates statistics and map")
			var car_rect := hero_bounds(app.garage_preview)
			check(car_rect.has_area(),context+" projects a real 3D car")
			check(safe.grow(2).encloses(car_rect),context+" keeps complete car within safe screen bounds: "+str(car_rect))
			check(not car_rect.intersects(panel),context+" does not hide car behind departure card: "+str(car_rect))
			check(not car_rect.intersects(picker),context+" does not hide car behind selection cards: "+str(car_rect))
			check(car_rect.size.x >= safe.size.x*.28 or car_rect.size.y >= safe.size.y*.35,context+" gives wide or tall car prominent showroom scale: "+str(car_rect))
			reports.append({"vehicle":Content.vehicles[index].id,"screen":[dimensions.x,dimensions.y],"hero_rect":[car_rect.position.x,car_rect.position.y,car_rect.size.x,car_rect.size.y],"panel":[panel.position.x,panel.position.y,panel.size.x,panel.size.y],"compact":compact})
			await check_rotated_framing(app,safe,panel,picker,dimensions,context)
			if capture:
				get_viewport().get_texture().get_image().save_png(OUT+"/%s-layout-%dx%d.png"%[Content.vehicles[index].id,dimensions.x,dimensions.y])
		await check_map_picker(app,safe,"Map picker %dx%d"%[dimensions.x,dimensions.y],dimensions)
	# The newly positioned controls still drive the existing game state.
	await click(app.map_button)
	await settle()
	if is_instance_valid(app.map_dialog):
		await click(app.map_dialog.cards[1])
		await settle()
	check(app.map_choice.selected == 1,"Visual map picker selects the second map before departure")
	await click(app.mode_buttons.get_child(1))
	check(app.mode_choice.selected == 1 and not app.assist,"Departure controls change actual game selections")
	await click(app.launch_button)
	if app.is_loading: await app.transition_finished
	await settle()
	check(is_instance_valid(app.session),"Primary gold button starts actual race")
	if is_instance_valid(app.session):
		check(app.session.vehicle_config.id == Content.vehicles[1].id and not app.session.friendly and not app.session.assisted,"Race uses selected car, mode and assistance")
		check(app.session.map.id == Content.maps[1].id,"Race uses the map chosen through the visual picker")
	await app.show_menu()
	await settle()
	check(app.selected_vehicle == 1 and app.mode_choice.selected == 1 and not app.assist,"Returning preserves selections after redesigned departure")
	check(app.map_choice.selected == 1 and app.map_caption.text == Content.maps[1].display_name,"Returning preserves the selected map and its displayed name")
	app.queue_free()
	await settle()
	FileAccess.open(OUT+"/layout-metrics.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"samples":reports},"\t"))
	print("GARAGE REDESIGN: %d checks, %d failures"%[checks,failures])
	get_tree().quit(0 if failures == 0 else 1)
