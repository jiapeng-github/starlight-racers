extends Node
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func frames() -> void:
	for i in 3: await get_tree().process_frame
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	SaveStore.data = SaveStore.defaults()
	GameAudio.apply_settings()
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await frames()
	var preview: GaragePreview = app.garage_preview
	check(not preview.automatic and not app.garage_controls.get_child(3).button_pressed, "Garage starts at a stable front view")
	preview.automatic = false
	check(preview.viewport.own_world_3d, "Garage uses independent world")
	check(preview.car.has_node("CometP1/Body"), "Preview uses refined Comet model")
	check(not preview.car.active and not preview.car.is_physics_processing(), "Preview does not drive or run physics")
	check(not app.settings_overlay.visible, "Advanced options are hidden by default")
	app.settings_button.pressed.emit()
	check(app.settings_overlay.visible, "Settings button opens real settings panel")
	app.settings_overlay.hide()
	app.mode_buttons.get_child(1).pressed.emit()
	check(app.mode_choice.selected == 1, "Visual mode chip changes actual race mode")
	app.mode_buttons.get_child(0).pressed.emit()
	check(app.mode_choice.selected == 0, "Friendly mode chip restores actual race mode")
	check(app.map_thumbnail.texture != null, "Map card has real rendered thumbnail")
	check(app.garage_picker.get_child(0).get_node("Thumbnail").texture != null, "Vehicle card has model thumbnail")
	preview.set_quality("battery")
	check(preview.key_light.shadow_enabled and Engine.max_fps == 60, "Legacy battery request resolves to high")
	preview.set_quality("balanced")
	check(preview.key_light.shadow_enabled and preview.viewport.msaa_3d == Viewport.MSAA_4X and Engine.max_fps == 60, "Legacy balanced request resolves to high with 4x MSAA")
	preview.set_quality("high")
	check(preview.key_light.shadow_enabled  and Engine.max_fps == 60, "High garage restores lighting")
	var original_volume: float = app.sound_slider.value
	app.sound_button.pressed.emit()
	check(SaveStore.data.settings.audio_muted and AudioServer.is_bus_mute(AudioServer.get_bus_index("GameMix")), "Sound toggle mutes the full game mix")
	app.sound_button.pressed.emit()
	check(not SaveStore.data.settings.audio_muted and not AudioServer.is_bus_mute(AudioServer.get_bus_index("GameMix")) and is_equal_approx(app.sound_slider.value, original_volume), "Unmute preserves the chosen effect volume")
	var start := preview.pivot.rotation.y
	var at := Vector2(500,300)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	var hover := InputEventMouseMotion.new()
	hover.position = at
	get_viewport().push_input(hover, true)
	press.pressed = true
	press.position = at
	get_viewport().push_input(press, true)
	var move := InputEventMouseMotion.new()
	move.position = at + Vector2(60, 0)
	move.relative = Vector2(60, 0)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(move, true)
	check(not is_equal_approx(preview.pivot.rotation.y, start), "Real GUI event routing rotates preview")
	press.pressed = false
	press.position = Vector2(1270, 10)
	get_viewport().push_input(press, true)
	check(not preview.dragging, "Release outside preview ends mouse drag")
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.pressed = true
	preview._gui_input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.relative = Vector2(80, 0)
	start = preview.pivot.rotation.y
	preview._gui_input(drag)
	check(is_equal_approx(start, preview.pivot.rotation.y), "Second finger does not take over")
	drag.index = 2
	preview._gui_input(drag)
	check(not is_equal_approx(start, preview.pivot.rotation.y), "Owning touch rotates")
	preview._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not preview.dragging and preview.finger == -1, "Focus loss clears gesture")
	app.garage_picker.get_child(1).pressed.emit()
	check(app.selected_vehicle == 1 and app.vehicle_choice.selected == 1, "Vehicle card selects race config")
	check(preview.selected_id == Content.vehicles[1].id and preview.car.definition == Content.vehicles[1], "Rover preview matches selected actual asset")
	check(preview.pivot.rotation.y == 0, "Vehicle switch resets view")
	check(preview.car.visual.has_node("Model/Body"), "Rover is now an authored model in preview and gameplay")
	check(preview.pivot.get_child_count() == 1, "Vehicle switching removes previous preview")
	preview.rotate_by(1.0)
	preview.reset_view()
	check(preview.pivot.rotation.y == 0, "Reset button returns front angle")
	var old_preview: WeakRef = weakref(preview)
	await app.start_race()
	await frames()
	check(app.session.vehicle_config.id == Content.vehicles[1].id, "Launch uses displayed selection")
	check(old_preview.get_ref() == null, "Launching releases viewport and model")
	await app.show_menu()
	await frames()
	check(app.garage_preview.selected_id == Content.vehicles[1].id, "Return to garage preserves chosen vehicle")
	check(not DriveInput.enabled, "Garage does not capture driving input")
	app.map_button.pressed.emit()
	await frames()
	app.map_dialog.cards[1].pressed.emit()
	app.mode_buttons.get_child(1).pressed.emit()
	app.queue_free()
	await frames()
	# Reload from disk as a fresh launch would, without starting another race.
	SaveStore.data = SaveStore.sanitize(JSON.parse_string(FileAccess.get_file_as_string(SaveStore.storage_path)))
	check(SaveStore.data.garage == {"map_id": "aurora_run", "vehicle_id": "rover", "mode": "practice"}, "Garage saves stable content IDs as each selection changes")
	app = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await frames()
	check(app.garage_preview.selected_id == "rover" and app.vehicle_choice.selected == 1, "Fresh garage restores the displayed vehicle")
	check(app.map_caption.text == Content.maps[1].display_name and app.map_choice.selected == 1, "Fresh garage restores the displayed track")
	check(not app.friendly and app.mode_choice.selected == 1 and app.mode_buttons.get_child(1).button_pressed, "Fresh garage restores practice mode")
	app.queue_free()
	await frames()
	SaveStore.data = SaveStore.sanitize({"version": 1, "garage": {"map_id": "retired_track", "vehicle_id": 42, "mode": "retired_mode"}, "records": {"kept": 61.0}})
	app = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await frames()
	check(app.map_choice.selected == 0 and app.garage_preview.selected_id == "comet" and app.friendly, "Unavailable selections fall back to playable defaults")
	check(SaveStore.data.records.get("kept") == 61.0, "Invalid choices do not invalidate records")
	app.queue_free()
	await frames()
	print("GARAGE: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)
