extends Node

var checks := 0
var failures := 0
var app: Node
var reports: Array[Dictionary] = []
var samples: Array[Dictionary] = []
var capture := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("LOADING FAIL: " + message)

func frames(count: int = 3) -> void:
	for i in count: await get_tree().process_frame

func wait_loading() -> void:
	var started := Time.get_ticks_msec()
	while app.is_loading and Time.get_ticks_msec() - started < 30000:
		await get_tree().process_frame
	check(not app.is_loading, "Transition finishes within timeout")

func run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://builds/loading")
	SaveStore.data = SaveStore.defaults()
	SaveStore.data.settings.tutorial_status = "completed"
	var missing := ResourceWarmup.new()
	missing.begin(PackedStringArray(["res://missing-loading-test.tscn"]))
	check(missing.finished() and missing.error != OK, "Missing resource fails without orphan requests")
	app = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await frames()
	if capture: await frames(30)
	var original_back: bool = get_tree().quit_on_go_back
	for index in 2:
		app.map_choice.select(index)
		app.vehicle_choice.select(index)
		var old_go: int = GameAudio.event_counts.get("go", 0)
		app.start_race()
		check(app.is_loading and is_instance_valid(app.loading_screen), "Departure shows transition immediately")
		check(not get_tree().quit_on_go_back, "Android Back is intercepted during loading")
		app.start_race()
		app.retry_race()
		var frozen := true
		var monotonic := true
		var last_progress := 0.0
		var intervals: Array[float] = []
		var frame_stages: Array[String] = []
		var prior := Time.get_ticks_usec()
		var loading_frames := 0
		var loading_started := Time.get_ticks_msec()
		while app.is_loading:
			frozen = frozen and not DriveInput.enabled
			monotonic = monotonic and app.loading_screen.progress.value >= last_progress
			last_progress = app.loading_screen.progress.value
			if is_instance_valid(app.session):
				frozen = frozen and app.session.countdown == 3.0 and app.session.elapsed == 0
			if capture and loading_frames == 5:
				get_viewport().get_texture().get_image().save_png("res://builds/loading/loading-%d.png" % index)
			frame_stages.append(app.loading_screen.detail.text)
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			intervals.append((now-prior)/1000.0)
			prior = now
			loading_frames += 1
			if loading_frames % 100 == 0: OS.delay_msec(1)
			if Time.get_ticks_msec() - loading_started > 30000:
				print("Stuck at: ", app.loading_screen.detail.text, " progress=", app.loading_screen.progress.value)
				check(false,"Loading loop bound")
				get_tree().quit(1)
				return
		check(frozen and int(GameAudio.event_counts.get("go",0)) == old_go, "Physics, input and countdown frozen during loading")
		check(monotonic and loading_frames > 2, "Real progress advances across frames")
		check(app.session.opponents.size() == 5 and app.session.map == Content.maps[index], "Correct six-car race after repeated departure clicks")
		var report: Dictionary = app.last_loading_report.duplicate(true)
		report["process_intervals_ms"] = intervals
		report["frame_stages"] = frame_stages
		report["max_frame_ms"] = intervals.max()
		report["loading_frames"] = loading_frames
		reports.append(report)
		await app.show_menu()
		await frames(4)
		check(app.session == null and not DriveInput.enabled and app.loading_layer == null, "Garage releases race and transition")
	# Cancel both while resources are loading and after the scene has begun building.
	for after_scene in [false,true]:
		app.map_choice.select(1)
		app.start_race()
		if after_scene:
			while app.is_loading and not is_instance_valid(app.session): await get_tree().process_frame
		app._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await wait_loading()
		await frames(4)
		check(app.menu != null and app.session == null and app.overlay == null, "Cancel restores clean garage")
		check(get_tree().quit_on_go_back == original_back, "Cancel restores system back behavior")
	# Backgrounding mid-load must never start an unattended race.
	app.start_race()
	app._notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait_loading()
	check(get_tree().paused and app.session.countdown == 3.0, "Background during loading pauses before countdown")
	await app.show_menu()
	# Resource errors keep the menu usable and do not retain a partial world.
	var selected: MapDefinition = Content.maps[app.map_choice.selected]
	var original_path := selected.world_scene_path
	selected.world_scene_path = "res://missing-loading-test.tscn"
	await app.start_race()
	selected.world_scene_path = original_path
	check(app.menu != null and app.session == null and app.overlay != null and not app.is_loading, "Resource failure returns to usable garage")
	await app.show_menu()
	# Desktop windows simulate phone/tablet geometry, not physical device validation.
	get_window().content_scale_size = Vector2i.ZERO
	app._begin_transition("准备出发", "极光雪境 · 橙色探险家")
	for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(1280,960),Vector2i(844,390),Vector2i(667,375)]:
		get_window().size = dimensions
		await frames(4)
		var screen: LoadingScreen = app.loading_screen
		var safe := DeviceLayout.safe_rect(get_viewport())
		check(safe.encloses(screen.card.get_global_rect()), "Loading card fits %s: safe=%s card=%s" % [dimensions,safe,screen.card.get_global_rect()])
		for control in [screen.title,screen.destination,screen.progress,screen.detail,screen.back]:
			check(screen.card.get_global_rect().encloses(control.get_global_rect()), "Loading content fits %s" % dimensions)
		if capture:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://builds/loading/layout-%dx%d.png" % [dimensions.x,dimensions.y])
	app._end_transition()
	get_window().size = Vector2i(1280,720)
	await frames(3)
	# Repeated cross-map, cross-car launches exercise the production async path.
	var cycles := 4 if capture else 20
	for cycle in cycles:
		app.map_choice.select(cycle % 2)
		app.vehicle_choice.select((cycle / 2) as int % 2)
		await app.start_race()
		var old_race: WeakRef = weakref(app.session)
		if cycle % 5 == 0:
			await app.retry_race()
			check(old_race.get_ref() == null, "Retry releases previous world")
			old_race = weakref(app.session)
		await app.show_menu()
		await frames(4)
		check(old_race.get_ref() == null, "Return releases world in cycle %d" % cycle)
		samples.append({"cycle":cycle,"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"static_bytes":OS.get_static_memory_usage(),"texture_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)})
	if samples.size() >= 8:
		var settled := samples[7]
		check(samples[-1].nodes == settled.nodes, "No accumulated nodes after warm-up")
		check(samples[-1].orphans == settled.orphans, "No accumulated orphan nodes after warm-up")
		check(samples[-1].resources <= settled.resources + 2, "Resources remain bounded after warm-up")
		check(samples[-1].objects <= settled.objects + 4, "No growing loader object count after warm-up")
	# Closing the app while IO is running must join the worker and release its owner.
	app.start_race()
	while app.is_loading and app.active_warmup == null: await get_tree().process_frame
	check(app.active_warmup != null, "Exercise shutdown with an owned resource worker")
	var closing_app: WeakRef = weakref(app)
	var closing_worker: WeakRef = weakref(app.active_warmup)
	app.queue_free()
	await frames(4)
	check(closing_app.get_ref() == null and closing_worker.get_ref() == null, "App shutdown releases worker and transition")
	FileAccess.open("res://builds/loading/" + ("native.json" if capture else "validation.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"backend":DisplayServer.get_name(),"note":"Loading process intervals, not driving FPS or GPU time; memory is Godot static allocation.","loads":reports,"cycles":samples},"\t"))
	GameAudio.shutdown()
	OS.delay_msec(100)
	print("LOADING: %d checks, %d failures" % [checks,failures])
	get_tree().quit(0 if failures == 0 else 1)
