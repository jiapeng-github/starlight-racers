extends SceneTree

const StoreScript = preload("res://src/core/save_store.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func run() -> void:
	test_progress()
	test_touch()
	test_layout()
	test_save_validation()
	test_tutorial()
	test_frame_report()
	check(root.get_node("Content").errors.is_empty(), "All catalog resources valid")
	print("CORE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func test_progress() -> void:
	var race := RaceProgress.new(8, 2)
	check(not race.cross_gate(0, true), "Cannot finish by crossing start repeatedly")
	check(not race.cross_gate(2, true), "Skipping checkpoint rejected")
	check(not race.cross_gate(1, false), "Reverse crossing rejected")
	for lap in 2:
		for gate in range(1, 8):
			check(race.cross_gate(gate, true), "Sequential checkpoint accepted")
			check(not race.cross_gate(gate, true), "Duplicate crossing ignored")
		check(race.cross_gate(0, true), "Full lap accepted")
		check(race.completed_laps == lap + 1, "Lap count is correct")
		check(race.finished == (lap == 1), "Finish only after final full lap")
	check(not race.cross_gate(1, true), "Finished race cannot continue")

func test_touch() -> void:
	var touch := TouchState.new()
	touch.regions = {"left": Rect2(0, 0, 100, 100), "right": Rect2(120, 0, 100, 100), "boost": Rect2(300, 0, 100, 100)}
	touch.update_finger(1, Vector2(40, 40), true)
	touch.update_finger(2, Vector2(340, 40), true)
	check(touch.steering() == -1 and touch.consume_boost(), "Two-finger steer and boost")
	check(not touch.consume_boost(), "Boost fires once per press")
	touch.update_finger(1, Vector2(250, 160), true)
	check(touch.steering() == 0, "Dragging out releases steering")
	touch.update_finger(1, Vector2(160, 40), true)
	check(touch.steering() == 1, "Dragging to right transfers control")
	touch.update_finger(3, Vector2(160, 40), true)
	touch.update_finger(1, Vector2.ZERO, false)
	check(touch.steering() == 1, "Releasing one finger preserves another finger")
	touch.clear()
	check(touch.steering() == 0 and not touch.consume_boost(), "Pause/focus loss clears input")

func test_layout() -> void:
	# Logical viewport sizes after expand: 4:3 tablet, 16:10 tablet, 16:9, 20:9 phone.
	for size in [Vector2(1280, 960), Vector2(1280, 800), Vector2(1280, 720), Vector2(1600, 720)]:
		for scale in [0.85, 1.0, 1.3]:
			for inset in [0.0, 72.0]:
				var safe := Rect2(Vector2(inset, 12), size - Vector2(inset * 2, 36))
				var layout := DeviceLayout.compute(size, safe, scale)
				var names := ["left", "right", "boost", "pause", "rescue"]
				for i in names.size():
					var rect: Rect2 = layout[names[i]]
					check(safe.encloses(rect), "All controls inside safe area")
					check(rect.size.x >= 60 and rect.size.y >= 60, "Minimum logical touch target")
					for j in range(i + 1, names.size()):
						check(not rect.intersects(layout[names[j]]), "Controls do not overlap")

func test_save_validation() -> void:
	check(StoreScript.sanitize({"version": 1}).settings.sfx_volume == 0.7, "Old saves acquire default sound volume")
	check(StoreScript.sanitize({"version": 1, "settings": {"sfx_volume": 9}}).settings.sfx_volume == 1.0, "Sound volume clamped")
	check(StoreScript.sanitize({"version": 1, "settings": {"sfx_volume": 0}}).settings.sfx_volume == 0.0, "Mute survives save validation")
	check(StoreScript.sanitize(null).version == 1, "Corrupt save falls back safely")
	check(StoreScript.sanitize({"version": 99}).records.is_empty(), "Unknown save version ignored")
	var result: Dictionary = StoreScript.sanitize({"version": 1, "settings": {"quality": "bad", "control_scale": 9}, "records": {"ok": 75.2, "bad": -2, "text": "oops"}})
	check(result.settings.quality == "high", "Unknown quality falls back")
	for old in ["battery", "balanced", "high"]:
		var migrated := StoreScript.sanitize({"version":1,"settings":{"quality":old,"sfx_volume":0.3,"assist":false},"records":{"kept":80.0}})
		check(migrated.settings.quality == "high" and migrated.settings.sfx_volume == 0.3 and not migrated.settings.assist and migrated.records.kept == 80.0,"Retired quality migrates without losing settings or records")
	check(result.settings.control_scale == 1.3, "Control scale clamped")
	check(result.records.size() == 1 and result.records.ok == 75.2, "Invalid records discarded")

func test_tutorial() -> void:
	var lesson := DriveTutorial.new()
	lesson.observe(2, 0, false)
	check(lesson.step == DriveTutorial.Step.TURN, "Automatic driving cannot satisfy manual steering lesson")
	lesson.manual_rescue()
	check(lesson.step == DriveTutorial.Step.TURN, "Early rescue cannot skip lessons")
	lesson.observe(0.3, -1, true)
	check(lesson.step == DriveTutorial.Step.TURN, "Steering lesson needs deliberate input")
	lesson.observe(0.31, 1, false)
	check(lesson.step == DriveTutorial.Step.BOOST, "Accumulated steering advances lesson")
	lesson.observe(1, 0, false)
	check(lesson.step == DriveTutorial.Step.BOOST, "Boost lesson waits for actual boost")
	lesson.observe(0.1, 0, true)
	check(lesson.step == DriveTutorial.Step.RESCUE, "Actual boost advances to rescue")
	lesson.manual_rescue()
	check(lesson.status == "completed" and lesson.prompt().is_empty(), "Rescue completes tutorial")
	var skipped := DriveTutorial.new()
	skipped.skip()
	check(skipped.status == "skipped" and skipped.step == DriveTutorial.Step.DONE, "Skip has explicit saved status")
	var old: Dictionary = StoreScript.sanitize({"version": 1})
	check(old.settings.assist and old.settings.tutorial_status == "new", "Old saves default to assistance and fresh teaching")
	var saved: Dictionary = StoreScript.sanitize({"version": 1, "settings": {"assist": false, "tutorial_status": "completed"}})
	check(not saved.settings.assist and saved.settings.tutorial_status == "completed", "Assistance and completed tutorial survive validation")
	var invalid: Dictionary = StoreScript.sanitize({"version": 1, "settings": {"assist": "false", "tutorial_status": "bad"}})
	check(invalid.settings.assist and invalid.settings.tutorial_status == "new", "Malformed tutorial settings fall back safely")

func test_frame_report() -> void:
	var report := FrameReport.new({"benchmark_eligible": false}, 0)
	var now := 0
	report.sample(now, "driving")
	for duration in [10000, 20000, 30000, 40000, 50000]:
		now += duration
		report.sample(now, "driving")
	now += 10000000
	report.sample(now, "paused")
	now += 20000
	report.sample(now, "paused")
	var data := report.report(now)
	var driving: Dictionary = data.phases.driving
	check(driving.frames == 5 and driving.mean_ms == 30.0, "Wall intervals are aggregated exactly")
	check(driving.p50_ms == 30.0 and driving.p95_ms == 50.0 and driving.p99_ms == 50.0, "Histogram nearest rank percentiles")
	check(driving.min_ms == 10.0 and driving.max_ms == 50.0 and driving.over_33_34_ms == 2, "Exact min max and frame budget misses")
	check(data.phases.paused.frames == 1 and data.transition_intervals_excluded == 1, "Pause boundary cannot pollute driving stats")
	check(data.phases.warmup.p95_ms == null, "Unmeasured phases are null rather than zero")
	report.sample(now + 3000000, "paused")
	var paused: Dictionary = report.report(now + 3000000).phases.paused
	check(paused.overflow_frames == 1 and paused.p95_ms == null and paused.max_ms == 3000.0, "Very slow frame is explicit overflow, never clipped to a good percentile")
	check(report.buckets.paused.histogram.size() == FrameReport.BIN_COUNT, "Storage is bounded independently of runtime")
	var path := "res://.godot/perf-test/report.json"
	check(report.write_json(path, now) == OK, "Local report export succeeds")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(parsed is Dictionary and parsed.phases.driving.frames == 5 and parsed.temperature == null, "Export is valid JSON with explicit unmeasured sensors")
