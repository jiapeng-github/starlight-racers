extends Node
var checks := 0
var failures := 0
var capture := false
var output_path := "res://docs/previews/garage-redesign"
var case_context := "setup"
func _ready() -> void: call_deferred("run")
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[%s] %s"%[case_context,description])
func settle() -> void:
	for i in 4: await get_tree().process_frame
	if capture: RenderingServer.force_draw()
func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.relative = point-get_viewport().get_mouse_position()
	get_viewport().push_input(motion,true)
	# Keep the synthetic press/release together so native window mouse events
	# cannot change hover routing halfway through a click during GUI captures.
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event,true)
	await get_tree().process_frame
func attributes_button(app: Node) -> Button:
	var standalone: Variant = app.get("garage_attributes_button")
	if standalone is Button: return standalone
	return app.garage_controls.get_child(4) as Button
func run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-out="): output_path = "res://"+arg.trim_prefix("--capture-out=")
	get_window().content_scale_size = Vector2i.ZERO
	get_window().always_on_top = capture
	DirAccess.make_dir_recursive_absolute(output_path)
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await settle()
	var expected := [[4,4,3,2,5],[4,3,4,4,3]]
	for dimensions in [Vector2i(1280,720),Vector2i(1280,960),Vector2i(1600,1200),Vector2i(1600,720),Vector2i(844,390),Vector2i(667,375)]:
		get_window().size = dimensions
		app.layout_safe_override = Rect2(36,0,dimensions.x-60,dimensions.y) if dimensions.y < 400 else Rect2()
		await settle()
		app._relayout()
		await settle()
		for index in 2:
			case_context = "%dx%d %s"%[dimensions.x,dimensions.y,Content.vehicles[index].id]
			if capture: print("VEHICLE STATS UI CASE ",case_context)
			await click(app.garage_picker.get_child(index))
			await settle()
			var config: VehicleDefinition = Content.vehicles[index]
			check(app.garage_stats.definition == config,"Stat panel follows selected vehicle")
			check(app.garage_name.text == config.display_name,"Vehicle heading follows actual selection")
			check(not app.assist,"Garage uses manual driving")
			for i in 5:
				check(app.garage_stats.meters[i].level == expected[index][i],"Five bars represent expected physical strengths")
			if dimensions.y >= 620:
				check(app.garage_stats.visible,"Tablet shows persistent stat panel")
				var previous_bottom := -INF
				for button in app.garage_stats.buttons:
					check(app.departure_panel.get_global_rect().encloses(button.get_global_rect()),"Tablet stat row stays inside right panel")
					check(button.size.y >= 44,"Tablet attribute row has a 44px touch target")
					check(button.get_global_rect().position.y + .1 >= previous_bottom,"Tablet attribute rows stack without overlap")
					previous_bottom = button.get_global_rect().end.y
				check(not app.garage_stats.get_global_rect().intersects(app.garage_picker.get_global_rect()),"Stats and car thumbnails do not overlap")
			else: check(not app.garage_stats.visible,"Phone retains preview area with separate property button")
			var preview_angle: float = app.garage_preview.pivot.rotation.y
			if dimensions.y >= 620:
				await click(app.garage_stats.buttons[0])
			else:
				var property_button := attributes_button(app)
				check(property_button.is_visible_in_tree() and property_button.size.y >= 44,"Phone exposes a full-height attribute button")
				await click(property_button)
			await settle()
			var dialog: VehicleStatsDialog = app.attribute_dialog
			check(is_instance_valid(dialog) and dialog.definition == config,"Touch property button opens selected vehicle details")
			if not is_instance_valid(dialog): continue
			check(not app.garage_preview.is_processing(),"Property dialog pauses preview spin")
			var safe: Rect2 = app.layout_safe_override if app.layout_safe_override.has_area() else Rect2(Vector2.ZERO,dimensions)
			check(safe.encloses(dialog.card.get_rect()),"Dialog stays within screen safe area")
			for i in 5:
				await click(dialog.stats.buttons[i])
				await settle()
				var key: String = VehicleDefinition.STAT_KEYS[i]
				check(dialog.active_stat == key and dialog.detail.text == config.stat_detail(key),"Touch stat opens matching real-value explanation")
				check(dialog.stats.buttons[i].size.y >= 44,"Stat has child-friendly touch height")
				check(dialog.card.get_global_rect().encloses(dialog.stats.buttons[i].get_global_rect()),"Property row stays in card")
				check(dialog.detail.get_visible_line_count() == dialog.detail.get_line_count(),"Property explanation has no clipped lines")
			check(dialog.card.get_global_rect().encloses(dialog.done.get_global_rect()) and dialog.done.size.y >= 44,"Close button fits and remains touchable")
			check(not dialog.done.get_rect().intersects(dialog.detail.get_rect()),"Close button does not cover explanation")
			if capture:
				dialog.select_stat("nitro" if index == 0 else "graze")
				await settle()
				get_viewport().get_texture().get_image().save_png(output_path+"/%s-details-%dx%d.png"%[config.id,dimensions.x,dimensions.y])
			await click(dialog.done)
			await settle()
			check(not is_instance_valid(app.attribute_dialog) and app.garage_preview.is_processing(),"Closing returns to interactive garage")
			check(is_equal_approx(app.garage_preview.pivot.rotation.y,preview_angle),"Tapping properties never rotates car behind dialog")
			if capture:
				RenderingServer.force_draw()
				get_viewport().get_texture().get_image().save_png(output_path+"/%s-garage-%dx%d.png"%[config.id,dimensions.x,dimensions.y])
	get_window().size = Vector2i(1280,720)
	case_context = "return to race"
	app.layout_safe_override = Rect2()
	await settle()
	app._relayout()
	await settle()
	await click(app.garage_stats.buttons[3])
	await settle()
	check(app.attribute_dialog.active_stat == "graze","Tablet panel directly opens chosen attribute")
	var escape := InputEventAction.new()
	escape.action = "pause_race"
	escape.pressed = true
	get_viewport().push_input(escape)
	await settle()
	check(not is_instance_valid(app.attribute_dialog),"Escape dismisses attributes")
	await app.start_race()
	await settle()
	check(app.session.vehicle_config == Content.vehicles[1],"Race uses vehicle shown in attribute panel")
	await app.show_menu()
	await settle()
	check(app.garage_stats.definition == Content.vehicles[1],"Returning from race preserves displayed attributes")
	app.queue_free()
	await settle()
	print("VEHICLE STATS UI: %d checks, %d failures"%[checks,failures])
	get_tree().quit(0 if failures == 0 else 1)
