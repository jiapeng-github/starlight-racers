extends Node

const OUT := "res://docs/previews/results-redesign"
const PROFILE := "res://.godot/capture_results_redesign_profile.json"
const SIZES := [Vector2i(1280,720), Vector2i(1280,960), Vector2i(1600,1200), Vector2i(1600,720), Vector2i(844,390), Vector2i(667,375), Vector2i(390,844)]
var manifest: Array[Dictionary] = []

func _ready() -> void:
	call_deferred("run")

func frames() -> void:
	for i in 6: await get_tree().process_frame

func capture_fixture(app: Node, state: Dictionary, dimensions: Vector2i) -> void:
	# Production app, map, selected car and completion signal; explicit scores
	# exercise UI states. These screenshots are NOT evidence of a driven race.
	get_window().size = dimensions
	await frames()
	var race: RaceSession = app.session
	race.phase = RaceSession.Phase.FINISHED
	race.car.active = false
	race.car.set_physics_process(false)
	race.set_physics_process(false)
	race.friendly = state.friendly
	race.final_place = state.place
	race.rescues = state.rescues
	race.elapsed = state.seconds
	race.progress.completed_laps = race.map.laps
	race.car.reset_to(race.track.spawn_at())
	race.camera.snap()
	DriveInput.enabled = false
	DriveInput.clear()
	var key := race.record_key()
	if is_finite(state.best): SaveStore.data.records[key] = state.best
	else: SaveStore.data.records.erase(key)
	SaveStore.storage_path = "res://.godot/results-capture-missing-%d/profile.json" % Time.get_ticks_usec() if state.failed else PROFILE
	race.completed.emit(state.seconds, key)
	await frames()
	var result: Control = app.overlay
	result.safe_override = Rect2(36, 0, dimensions.x - 72, dimensions.y) if dimensions.x < 900 and dimensions.x > dimensions.y else Rect2()
	result.relayout()
	await frames()
	RenderingServer.force_draw()
	var filename := "results-fixture-%s-%s-%dx%d.png" % [race.vehicle_config.id, state.name, dimensions.x, dimensions.y]
	var error := get_viewport().get_texture().get_image().save_png(OUT + "/" + filename)
	manifest.append({
		"file":filename, "kind":"UI state fixture, not a completed driving run",
		"vehicle":race.vehicle_config.id, "state":state.name, "dimensions":[dimensions.x,dimensions.y],
		"seconds":state.seconds, "previous_best":state.best if is_finite(state.best) else null,
		"place":state.place if state.friendly else null, "rescues":state.rescues,
		"save_failed":result.summary.save_failed, "hud_hidden":not app.hud.is_visible_in_tree(), "image_error":error,
	})
	SaveStore.storage_path = PROFILE

func run() -> void:
	if "--test-mode" not in OS.get_cmdline_user_args():
		push_error("Result capture requires --test-mode; only isolated fixture saves are allowed.")
		get_tree().quit(1)
		return
	get_window().content_scale_size = Vector2i.ZERO
	get_window().always_on_top = true
	SaveStore.storage_path = PROFILE
	SaveStore.data = SaveStore.defaults()
	SaveStore.data.settings.tutorial_status = "completed"
	DirAccess.make_dir_recursive_absolute(OUT)
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await frames()
	var states := [
		{"name":"first", "place":1, "friendly":true, "seconds":112.02, "best":INF, "rescues":0, "failed":false},
		{"name":"new", "place":1, "friendly":true, "seconds":112.02, "best":114.27, "rescues":0, "failed":false},
		{"name":"equal-second", "place":2, "friendly":true, "seconds":112.02, "best":112.02, "rescues":0, "failed":false},
		{"name":"third", "place":3, "friendly":true, "seconds":120.82, "best":112.02, "rescues":2, "failed":false},
		{"name":"solo", "place":1, "friendly":false, "seconds":112.02, "best":114.27, "rescues":0, "failed":false},
		{"name":"save-failed", "place":1, "friendly":true, "seconds":112.02, "best":114.27, "rescues":0, "failed":true},
	]
	for vehicle_index in Content.vehicles.size():
		app.selected_vehicle = vehicle_index
		app.selected_map = 0
		app.friendly = true
		await app._launch_selected_race()
		await frames()
		for dimensions: Vector2i in SIZES:
			await capture_fixture(app, states[vehicle_index], dimensions)
		for index in states.size():
			if index == vehicle_index: continue
			await capture_fixture(app, states[index], Vector2i(1280,720))
	var file := FileAccess.open(OUT + "/capture-manifest.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"source":"Actual Godot application viewport and production completion handler with explicitly supplied result fixtures; not a concept render or a completed driving run.",
		"quality":"high", "fps_cap":Engine.max_fps, "isolated_save":PROFILE,
		"captures":manifest,
	}, "\t"))
	file.close()
	app.queue_free()
	await frames()
	print("RACE RESULTS CAPTURE: %d production UI fixtures; seven sizes, both cars, six story states; not driving records" % manifest.size())
	get_tree().quit()
