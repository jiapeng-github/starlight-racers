extends Node
var OUT := "res://docs/previews/garage-redesign"
var errors: Array[String] = []
func _ready() -> void: call_deferred("run")
func settle() -> void:
	for i in 8: await get_tree().process_frame
	RenderingServer.force_draw()
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-out="): OUT = "res://"+arg.trim_prefix("--capture-out=")
	get_window().always_on_top = true
	get_window().content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(OUT)
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	app.garage_preview.automatic = false
	for size in [Vector2i(1600,1200),Vector2i(1280,960),Vector2i(1280,720),Vector2i(1600,720),Vector2i(844,390),Vector2i(667,375)]:
		print("P4_SIZE ",size)
		get_window().size = size
		app.layout_safe_override = Rect2(Vector2(36,0),Vector2(size.x-60,size.y)) if size.y < 400 else Rect2()
		await settle()
		app._relayout()
		await settle()
		var safe: Rect2 = app.layout_safe_override if app.layout_safe_override.has_area() else Rect2(Vector2.ZERO,size)
		for control in [app.launch_button,app.garage_picker,app.settings_button,app.sound_button,app.departure_panel]:
			if not safe.encloses(control.get_global_rect()): errors.append("Outside safe area: %s %s" % [str(size),control.name])
		for control in [app.map_card,app.mode_buttons,app.launch_button]:
			if not app.departure_panel.get_global_rect().encloses(control.get_global_rect()): errors.append("Departure control escapes panel: %s %s" % [str(size),control.name])
		if not app.map_card.get_global_rect().grow(1).encloses(app.map_button.get_global_rect()): errors.append("Map selector escapes map card: "+str(size))
		for control in app.garage_controls.get_children():
			if control is Control and control.is_visible_in_tree() and control.get_global_rect().intersects(app.garage_name.get_global_rect()): errors.append("Vehicle name overlaps rotation/property control: "+str(size))
		get_viewport().get_texture().get_image().save_png(OUT+"/%dx%d.png" % [size.x,size.y])
		app.garage_picker.get_child(1).pressed.emit()
		await settle()
		get_viewport().get_texture().get_image().save_png(OUT+"/rover-%dx%d.png" % [size.x,size.y])
		app.garage_picker.get_child(0).pressed.emit()
		await settle()
	app.settings_button.pressed.emit()
	await settle()
	get_viewport().get_texture().get_image().save_png(OUT+"/phone-settings.png")
	app.settings_overlay.hide()
	# Map, mode, assistance and vehicle survive a complete race entry/return.
	app.garage_picker.get_child(1).pressed.emit()
	app.map_choice.select(1)
	app._select_mode(1)
	app.assist = false
	var old_preview: WeakRef = weakref(app.garage_preview)
	await app.start_race()
	await settle()
	if not is_instance_valid(app.session): errors.append("Race did not launch")
	else:
		if app.session.vehicle_config.id != Content.vehicles[1].id: errors.append("Wrong race vehicle")
		if app.session.map.id != Content.maps[1].id: errors.append("Wrong race map")
		if app.session.friendly: errors.append("Wrong race mode")
	if old_preview.get_ref() != null: errors.append("Garage not released")
	get_viewport().get_texture().get_image().save_png(OUT+"/rover-race.png")
	await app.show_menu()
	await settle()
	if app.selected_vehicle != 1 or app.map_choice.selected != 1 or app.mode_choice.selected != 1 or app.assist:
		errors.append("Return selection mismatch")
	app.layout_safe_override = Rect2()
	get_window().size = Vector2i(1280,720)
	app.garage_preview.automatic = false
	await settle()
	get_viewport().get_texture().get_image().save_png(OUT+"/rover-return.png")
	FileAccess.open(OUT+"/audit.json",FileAccess.WRITE).store_string(JSON.stringify({"errors":errors,"scope":"Desktop multi-size/safe-area and launch/return integration; mobile devices deferred"},"\t"))
	print("P4_ERRORS ",errors)
	app.queue_free()
	await settle()
	get_tree().quit(0 if errors.is_empty() else 1)
