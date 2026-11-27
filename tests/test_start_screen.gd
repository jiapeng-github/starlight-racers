extends Node

var checks := 0
var failures := 0
var capture := false
const OUTPUT := "res://docs/previews/start-screen/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("START SCREEN: " + message)

func frames(count: int = 4) -> void:
	for i in count: await get_tree().process_frame

func snapshot(filename: String) -> void:
	# macOS may stop drawing an occluded test window. Render explicitly, with
	# a second frame for the newly visible garage SubViewport's first texture.
	for i in 3:
		await frames(2)
		RenderingServer.force_draw()
	get_viewport().get_texture().get_image().save_png(OUTPUT + filename)

func click(button: Button) -> void:
	if capture:
		# Native resizes can leave the OS pointer outside the new window.
		get_viewport().warp_mouse(button.get_global_rect().get_center())
		await frames(2)
	var hover := InputEventMouseMotion.new()
	hover.position = button.get_global_rect().get_center()
	get_viewport().push_input(hover, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await get_tree().process_frame

func run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	SaveStore.data = SaveStore.defaults()
	SaveStore.data.settings.tutorial_status = "completed"
	SaveStore.data.records["title-preserves-record"] = 93.25
	GameAudio.apply_settings()
	get_window().content_scale_size = Vector2i.ZERO
	var main_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var main_scene := load(main_path) as PackedScene
	var entry = main_scene.instantiate()
	add_child(entry)
	await frames()
	check(entry.screen is StartScreen and entry.app == null, "Project opens the start screen before constructing the garage")
	check(not DriveInput.enabled and GameAudio.current_music == "garage", "Title uses menu music and no driving input")
	check(entry.screen.artwork != null, "Panoramic art is present")
	check(not get_tree().quit_on_go_back, "Android Back belongs to the game from the first frame")
	get_window().go_back_requested.emit()
	check(is_instance_valid(entry.exit_dialog) and entry.exit_dialog.visible, "Title Back asks before quitting")
	get_window().go_back_requested.emit()
	check(not entry.exit_dialog.visible and entry.app == null, "Second Back cancels exit")
	var screen: StartScreen = entry.screen
	for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(1280,960),Vector2i(1600,1200),Vector2i(1600,720),Vector2i(844,390),Vector2i(667,375),Vector2i(390,844)]:
		get_window().size = dimensions
		var safe := Rect2(Vector2.ZERO, dimensions)
		if dimensions.x in [844,667]: safe = Rect2(44, 0, dimensions.x - 88, dimensions.y - 21)
		screen.safe_override = safe
		await frames()
		screen.relayout()
		await frames()
		for control: Control in [screen.title,screen.wordmark,screen.tagline,screen.start_button,screen.sound_button,screen.hint,screen.emblem]:
			check(safe.grow(1).encloses(control.get_global_rect()), "Control fits safe area at %s: %s" % [dimensions,control.get_global_rect()])
		for label: Label in [screen.title,screen.wordmark,screen.tagline,screen.hint]:
			var width := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
			check(width <= label.size.x + 1, "Complete text fits at %s: %s" % [dimensions,label.text])
		check(screen.start_button.size.y >= 48 and screen.sound_button.size.x >= 48, "Touch targets stay large")
		check(not screen.start_button.get_global_rect().intersects(screen.tagline.get_global_rect()), "Start action and title do not overlap at %s: button=%s tagline=%s" % [dimensions,screen.start_button.get_global_rect(),screen.tagline.get_global_rect()])
		check(screen.start_button.disabled == (dimensions.y > dimensions.x), "Portrait asks for rotation; landscape permits entry")
		if capture:
			await snapshot("start-%dx%d.png" % [dimensions.x,dimensions.y])
	get_window().size = Vector2i(1280,720)
	screen.safe_override = Rect2()
	await frames()
	screen.relayout()
	await click(screen.sound_button)
	check(SaveStore.data.settings.audio_muted and AudioServer.is_bus_mute(AudioServer.get_bus_index("GameMix")), "Start screen mute controls the actual audio mix: muted=%s" % SaveStore.data.settings.audio_muted)
	await click(screen.sound_button)
	check(not SaveStore.data.settings.audio_muted, "Start screen can unmute")
	screen.start_button.pressed.emit()
	check(is_instance_valid(entry.loading_screen) and not entry.loading_screen.back.disabled and entry.app == null, "Garage entry presents loading and cancellation before building the scene")
	var cancel_deadline := Time.get_ticks_msec() + 15000
	while entry.workshop_resources == null and Time.get_ticks_msec() < cancel_deadline:
		await get_tree().process_frame
	check(entry.workshop_resources != null and entry.app == null, "Garage resources are read before building the scene")
	get_window().go_back_requested.emit()
	while entry.entering and Time.get_ticks_msec() < cancel_deadline:
		await get_tree().process_frame
	check(not entry.entering and entry.workshop_resources == null and entry.loading_screen == null and entry.app == null, "Cancelling the resource read returns to the title and releases the worker")
	check(entry.screen == screen and not screen.start_button.disabled, "Start Game can be retried after cancellation")
	var title_ref: WeakRef = weakref(screen)
	var old_music := GameAudio.current_music
	await click(screen.start_button)
	# The same production callback receives rapid repeated clicks.
	screen.start_button.pressed.emit()
	screen.start_button.pressed.emit()
	var started := Time.get_ticks_msec()
	while is_instance_valid(entry.screen) and Time.get_ticks_msec() - started < 15000:
		await get_tree().process_frame
	await frames(6)
	check(entry.screen == null and title_ref.get_ref() == null, "Start page is released after the transition")
	check(entry.get_child_count() == 1 and is_instance_valid(entry.app.menu), "Start enters exactly one garage")
	check(entry.app.session == null and not DriveInput.enabled, "Starting the game does not automatically launch a race")
	check(GameAudio.current_music == old_music, "Music continues into garage")
	check(SaveStore.data.records.get("title-preserves-record") == 93.25, "Entry preserves existing records")
	if capture:
		await snapshot("entered-garage.png")
	entry.app.settings_button.pressed.emit()
	get_window().go_back_requested.emit()
	check(not entry.app.settings_overlay.visible and entry.app.garage_preview.is_processing(), "Back closes settings and restores preview")
	entry.app._show_vehicle_attributes()
	get_window().go_back_requested.emit()
	check(entry.app.attribute_dialog == null and entry.app.menu != null, "Back closes attributes only")
	await entry.app.start_race()
	check(entry.app.session != null, "Garage can launch the normal race")
	get_window().go_back_requested.emit()
	check(get_tree().paused and entry.app.session != null, "System Back pauses the race")
	get_window().go_back_requested.emit()
	check(entry.app.resume_wait > 0 and entry.app.session != null, "Paused Back resumes with countdown")
	get_window().go_back_requested.emit()
	check(get_tree().paused and entry.app.resume_wait == 0, "Back during resume returns to pause")
	await entry.app.show_menu()
	check(entry.screen == null and entry.app.menu != null, "Returning from a race goes directly to garage")
	get_window().go_back_requested.emit()
	await frames()
	check(is_instance_valid(entry.screen) and entry.app == null, "Garage Back returns to title")
	entry.queue_free()
	await frames()
	# Desktop keyboard entry follows the same route as touch/mouse.
	entry = main_scene.instantiate()
	add_child(entry)
	await frames()
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	get_viewport().push_input(key, true)
	await frames()
	check(entry.entering, "Enter key activates Start Game")
	while is_instance_valid(entry.screen): await get_tree().process_frame
	entry.queue_free()
	await frames()
	GameAudio.shutdown()
	OS.delay_msec(100)
	print("START SCREEN: %d checks, %d failures" % [checks,failures])
	get_tree().quit(0 if failures == 0 else 1)

