extends Node

var failures := 0
var checks := 0
var root: Window

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = get_tree().root
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> void:
	var app: Node = load("res://scenes/app.tscn").instantiate()
	root.add_child(app)
	await frames(3)
	check(app.menu != null, "Main menu loads")
	var input := root.get_node("DriveInput")
	var content := root.get_node("Content")
	for map_index in content.maps.size():
		app.map_choice.select(map_index)
		app.vehicle_choice.select(map_index % content.vehicles.size())
		app.profile_choice.button_pressed = true
		app.assist = false
		app.teach_next = true
		await app.start_race()
		await frames(3)
		var race: RaceSession = app.session
		if race == null:
			check(false, "Selected content must create a race")
			get_tree().quit(1)
			return
		check(not root.get_node("SaveStore").data.settings.assist, "Assistance selection persists")
		check(app.frame_report != null and not app.frame_report.metadata.benchmark_eligible, "Automated run report is not a performance benchmark")
		check(race.tutorial != null, "Replay instruction starts teaching")
		check(race.track.gates.size() >= 3 and race.progress.gate_count == race.track.gates.size(), "Map supplies its complete ordered checkpoints")
		if race.map.id == "cloud_carnival":
			check(race.track.has_node("Observatory") and race.track.has_node("FloatingIsland") and race.track.has_node("CloudSea"), "Cloud map loads authored art assets")
			check(race.track.has_node("RouteChevrons"), "Cloud route supplies forward direction markings")
			check(race.track.has_node("DriveableRoad"), "Cloud map loads its independent bridge scene")
			check(race.car.visual.has_node("Model/Body"), "Comet loads its independent curved vehicle mesh")
			var space := race.track.get_world_3d().direct_space_state
			for sample in range(0, race.track.points.size(), 12):
				var at := race.track.points[sample]
				var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4, at - Vector3.UP * 2)
				query.exclude = [race.car.get_rid()]
				var hit := space.intersect_ray(query)
				check(not hit.is_empty() and absf(hit.position.y - at.y) < 0.05, "Cloud bridge collision covers route sample %d" % sample)
		check(race.car.definition == content.vehicles[map_index % content.vehicles.size()], "Selected vehicle instantiated")
		await frames(190)
		check(race.phase == RaceSession.Phase.RACING, "Countdown starts race")
		var start := race.car.global_position
		await frames(60)
		check(race.car.global_position.distance_to(start) > 1, "Vehicle actually drives")
		check(race.car.global_position.y > -1, "Road collision supports vehicle")
		Input.action_press("steer_left")
		await frames(40)
		Input.action_release("steer_left")
		check(race.tutorial.step == DriveTutorial.Step.BOOST, "Real steering advances teaching")
		# The steering lesson can end against a wall. Reposition on clear road so
		# this checks tutorial activation, not the intentional impact cancellation.
		race.car.reset_to(race.track.spawn_at())
		race.previous_position = race.car.global_position
		await frames(3)
		input.key_boost = true
		await frames(3)
		check(race.tutorial.step == DriveTutorial.Step.RESCUE, "Teaching observes actual vehicle boost")
		check(race.car.boost_remaining > 0, "Boost enters active state")
		if race.map.id == "cloud_carnival":
			check(race.car.visual.exhausts[0].visible, "Boost activates the Comet exhaust visual")
			check(absf(race.car.visual.wheel_angle) > 0.01, "Driving animates the Comet wheels")
		app.pause_race()
		check(race.audio.engine.stream_paused, "Pause silences engine audio")
		var paused_at := race.elapsed
		var paused_position := race.car.global_position
		await frames(10)
		check(is_equal_approx(race.elapsed, paused_at), "Pause freezes race time")
		check(race.car.global_position.is_equal_approx(paused_position), "Pause freezes physics")
		check(input.touch.fingers.is_empty(), "Pause releases touch input")
		app._begin_resume()
		await frames(190)
		check(not get_tree().paused, "Resume countdown returns to race")
		check(not race.audio.engine.stream_paused, "Resume restores engine audio")
		race.car.global_position.y = -12
		await frames(5)
		check(race.rescues > 0 and race.car.global_position.y > -1, "Fall recovery restores safe position")
		check(race.tutorial.step == DriveTutorial.Step.RESCUE, "Automatic fall rescue does not complete manual lesson")
		app._manual_rescue()
		check(race.tutorial.status == "completed" and root.get_node("SaveStore").data.settings.tutorial_status == "completed", "Manual rescue completes and saves teaching")
		# Validate gate plane geometry independently of driving/AI skill.
		var gate := race.track.gates[1]
		var forward := -gate.basis.z
		check(race.track.crossed_gate(gate.origin - forward * 2, gate.origin + forward * 2, 1), "Forward gate sweep accepted")
		check(not race.track.crossed_gate(gate.origin + forward * 2, gate.origin - forward * 2, 1), "Reverse gate sweep rejected")
		check(not race.track.crossed_gate(gate.origin - forward * 2 + Vector3.UP * 8, gate.origin + forward * 2 + Vector3.UP * 8, 1), "Flying above gate rejected")
		race.car.active = false
		for lap in race.map.laps:
			for checkpoint in range(1, race.track.gates.size() + 1):
				var gate_index := checkpoint % race.track.gates.size()
				gate = race.track.gates[gate_index]
				forward = -gate.basis.z
				race.previous_position = gate.origin - forward * 2 + Vector3.UP
				race.car.global_position = gate.origin + forward * 2 + Vector3.UP
				race._physics_process(0.1)
		check(race.phase == RaceSession.Phase.FINISHED, "Two full laps trigger finish")
		check(app.overlay != null and not input.enabled, "Result overlay disables driving")
		check(root.get_node("SaveStore").data.records.has(race.record_key()), "Result persisted using content-specific key")
		check(root.get_node("SaveStore").last_error == OK, "Atomic save write succeeds")
		var path: String = app.report_path
		check(FileAccess.file_exists(path), "Completion writes local report")
		var result: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		check(result is Dictionary and result.get("metadata", {}).get("save_reason") == "completed" and result.metadata.get("load_ms", -1) >= 0, "Completion report includes loading metadata")
		input.key_boost = true
		await app.retry_race()
		await frames(3)
		check(not is_instance_valid(race), "Retry releases previous session")
		check(app.session.phase == RaceSession.Phase.COUNTDOWN and app.session.elapsed == 0 and app.session.rescues == 0, "Retry clears race state")
		check(app.session.tutorial == null and not input.key_boost, "Retry preserves completed tutorial and clears boost")
		check(app.session.map == content.maps[map_index] and app.overlay == null, "Retry retains selected map and dismisses result")
		check(app.session.audio.engine != null and not app.session.audio.engine.playing, "Retry has fresh inactive audio during countdown")
		await app.show_menu()
		await frames(3)
		check(app.session == null and not get_tree().paused, "Return to menu unloads race")
	app.queue_free()
	await frames(3)
	# Headless fixed-fps frames can outrun the audio mixing thread during teardown.
	OS.delay_msec(100)
	await frames(3)
	print("INTEGRATION: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)
