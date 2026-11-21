extends Node

var checks := 0
var failures := 0

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for unused in count:
		await get_tree().physics_frame

func run() -> void:
	var race := RaceSession.new()
	add_child(race)
	var error := race.setup(Content.maps[0], Content.vehicles[0], QualityProfile.PROFILES.high, false, false, true)
	if error != OK:
		check(false, "Driving fixture must load")
		get_tree().quit(1)
		return
	var max_grade := 0.0
	var min_segment := INF
	var max_segment := 0.0
	var finite := true
	for i in race.track.points.size():
		var segment := race.track.points[(i + 1) % race.track.points.size()] - race.track.points[i]
		finite = finite and segment.is_finite()
		max_grade = maxf(max_grade, absf(segment.y) / Vector2(segment.x, segment.z).length())
		min_segment = minf(min_segment, segment.length())
		max_segment = maxf(max_segment, segment.length())
	check(finite and min_segment > 1, "Route has no invalid or zero-length segments")
	check(max_segment / min_segment < 1.05, "Distance-resampled route has uniform road segments")
	check(max_grade < 0.09, "Child-friendly hill stays under nine percent grade")
	check(race.route.length > 1500 and race.route.length < 1700, "Expanded cloud lap spans approximately 1.6 km")
	print("ROUTE: length=%.1f max_grade=%.3f segment=[%.2f,%.2f]" % [race.route.length, max_grade, min_segment, max_segment])
	await frames(190)
	var max_height := 0.0
	var min_pitch := 0.0
	var max_pitch := 0.0
	var grounded := 0
	# Deterministic steering fixture exercises actual physics; not shipped as auto-driving.
	var driven_frames := 0
	for tick in 9000:
		if race.phase == RaceSession.Phase.FINISHED:
			break
		driven_frames += 1
		var index := race.track.nearest_sample(race.car.global_position)
		var direction := race.track.points[(index + 3) % race.track.points.size()] - race.car.global_position
		direction.y = 0
		var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(), Vector3.UP) * 2.0, -1, 1)
		Input.action_release("steer_left")
		Input.action_release("steer_right")
		Input.action_press("steer_right" if turn > 0 else "steer_left", absf(turn))
		await frames(1)
		max_height = maxf(max_height, race.car.global_position.y)
		min_pitch = minf(min_pitch, race.car.visual.rotation.x)
		max_pitch = maxf(max_pitch, race.car.visual.rotation.x)
		if race.car.is_on_floor(): grounded += 1
	DriveInput.clear()
	check(max_height > 20, "Actual driving reaches the new observatory summit")
	check(race.phase == RaceSession.Phase.FINISHED and race.progress.completed_laps == 2, "Actual physics driving completes two full laps")
	check(race.car.global_position.y < 1.5, "Actual driving returns down to flat road")
	check(grounded > driven_frames * 0.95, "Vehicle remains grounded for at least 95 percent of full race")
	check(race.rescues == 0, "Hill traversal does not require rescue")
	check(min_pitch < -0.025 and max_pitch > 0.025, "Body follows both uphill and downhill slopes")
	check(absf(race.camera.global_position.distance_to(race.car.global_position) - race.camera.desired_offset().length()) < 0.5, "High-speed camera maintains configured framing instead of drifting behind")
	print("HILL: max_y=%.2f grounded=%d/%d pitch=[%.3f, %.3f] rescues=%d" % [max_height, grounded, driven_frames, min_pitch, max_pitch, race.rescues])
	# Rescue all checkpoints, including the two on the raised section.
	for gate in race.track.gates.size():
		race.car.reset_to(race.track.spawn_at(gate))
		race.car.active = true
		await frames(35)
		check(race.car.is_on_floor(), "Rescue lands on roadway at gate %d" % gate)
		check(absf(race.car.global_basis.y.dot(Vector3.UP) - 1.0) < 0.001, "Rescue preserves upright collision body")
	# Place a physical barrier across the chase-camera arm.
	race.car.active = false
	race.car.reset_to(race.track.spawn_at())
	await frames(2)
	var pivot := race.car.global_position + Vector3.UP * 0.9
	var desired := race.car.global_position + race.car.global_basis.z * 6.4 + Vector3.UP * 3.2
	var wall := StaticBody3D.new()
	wall.position = pivot.lerp(desired, 0.5)
	wall.basis = Basis.looking_at(desired - pivot)
	var shape := BoxShape3D.new()
	shape.size = Vector3(5, 5, 0.25)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	add_child(wall)
	await frames(2)
	var blocked := race.camera.safe_position(pivot, desired)
	check(blocked.distance_to(pivot) < desired.distance_to(pivot) * 0.5, "Camera sphere stops before wall")
	wall.queue_free()
	await frames(2)
	var clear := race.camera.safe_position(pivot, desired)
	check(clear.distance_to(desired) < 0.0001, "Camera preserves exact full distance without obstruction")
	# Far above the scene, repeated clear sweeps must not compound shortening.
	race.car.global_position += Vector3.UP * 200
	race.camera.snap()
	var initial_offset := race.camera.global_position - race.car.global_position
	for tick in 1200:
		race.car.global_position += -race.car.global_basis.z * 0.45
		race.camera._update_camera(1 - exp(-6.0 / 60.0))
	check((race.camera.global_position - race.car.global_position).distance_to(initial_offset) < 0.002, "Twenty seconds of clear moving-camera updates preserve snapped distance")
	RaceAudio.set_volume(0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "Zero sound volume mutes SFX bus")
	race.queue_free()
	await frames(2)
	# Headless fixed-fps frames can outrun the audio mixing thread during teardown.
	OS.delay_msec(100)
	await frames(3)
	print("DRIVING: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)
