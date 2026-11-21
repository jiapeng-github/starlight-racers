extends Node
## Independent wall-clock desktop profiler, deliberately absent from tools/check.py.
## No screenshots, forced draws, per-frame logging, or disk writes during sampling.

const OUT := "res://builds/aurora-performance.json"
const RESOLUTION := Vector2i(1280, 720)
const RUN_SECONDS := 30.0
const WARMUP_SECONDS := 5.0
const START_FRACTION := 0.24

var race: RaceSession
var sampling := false
var start_usec := 0
var last_usec := 0
var end_usec := 0
var frame_ms := PackedFloat64Array()
var draw_calls_peak := 0
var primitives_peak := 0
var video_mem_peak := 0
var physics_steps := 0
var sampled_physics_steps := 0
var focus_losses := 0
var focus_losses_during_sampling := 0
var start_distance := 0.0
var sample_start_distance := -1.0
var sample_start_physics_frame := 0
var rows: Array[Dictionary] = []
var errors: Array[String] = []

func _ready() -> void:
	# Apply steering before the vehicle's normal physics step.
	process_physics_priority = -100
	call_deferred("run")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and sampling:
		focus_losses += 1
		if Time.get_ticks_usec() - start_usec >= int(WARMUP_SECONDS * 1000000):
			focus_losses_during_sampling += 1

func _physics_process(_delta: float) -> void:
	if not sampling or not is_instance_valid(race): return
	var index := race.track.nearest_sample(race.car.global_position)
	var direction := race.track.points[(index + 3) % race.track.points.size()] - race.car.global_position
	direction.y = 0
	var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(), Vector3.UP) * 2, -1, 1)
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	Input.action_press("steer_right" if turn > 0 else "steer_left", absf(turn))
	if physics_steps % 600 == 240: DriveInput.key_boost = true
	physics_steps += 1
	if Time.get_ticks_usec() - start_usec >= int(WARMUP_SECONDS * 1000000):
		sampled_physics_steps += 1

func _process(_delta: float) -> void:
	if not sampling: return
	# Godot 4 moved the monotonic microsecond clock from OS to Time. Do not use
	# delta: --fixed-fps and time scaling can make delta unrelated to real time.
	var now := Time.get_ticks_usec()
	var warmup_end := start_usec + int(WARMUP_SECONDS * 1000000)
	if last_usec >= warmup_end:
		frame_ms.append(float(now - last_usec) / 1000.0)
		draw_calls_peak = maxi(draw_calls_peak, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		primitives_peak = maxi(primitives_peak, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		video_mem_peak = maxi(video_mem_peak, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)))
	if sample_start_distance < 0 and now >= warmup_end:
		sample_start_distance = race.route.player_distance(race.progress, race.car.global_position)
		sample_start_physics_frame = Engine.get_physics_frames()
	last_usec = now
	if now - start_usec >= int(RUN_SECONDS * 1000000):
		end_usec = now
		sampling = false
		race.car.active = false
		race.set_physics_process(false)

func percentile(sorted: PackedFloat64Array, fraction: float) -> float:
	# Linear interpolation, explicitly recorded in the report for reproducibility.
	if sorted.is_empty(): return 0.0
	var position := fraction * (sorted.size() - 1)
	var lower := floori(position)
	var upper := mini(lower + 1, sorted.size() - 1)
	return lerpf(sorted[lower], sorted[upper], position - lower)

func map_config() -> MapDefinition:
	for config: MapDefinition in Content.maps:
		if config.id == "aurora_run": return config
	return null

func profile_vehicle(config: VehicleDefinition) -> void:
	race = RaceSession.new()
	add_child(race)
	var error := race.setup(map_config(), config, QualityProfile.apply(get_viewport(), "high"), true, false, true)
	if error != OK:
		errors.append("Unable to set up " + config.id + ": " + error_string(error))
		race.queue_free()
		race = null
		await get_tree().process_frame
		return
	RaceAudio.set_volume(0)
	Engine.max_fps = 60
	# This is a performance fixture starting inside the course, not a complete
	# race or checkpoint validation. Initialize its leg once, before warmup.
	start_distance = race.route.length * START_FRACTION
	for gate in race.route.gate_distances.size():
		if race.route.gate_distances[gate] <= start_distance:
			race.progress.last_gate = gate
			race.progress.next_gate = (gate + 1) % race.track.gates.size()
	race.car.reset_to(race.route.pose(start_distance))
	race.previous_position = race.car.global_position
	for index in race.opponents.size():
		var partner := race.opponents[index]
		partner.distance = start_distance + 18.0 + 8.0 * floori(index / 2.0)
		partner.transform = race.route.pose(partner.distance, partner.home_lane)
		partner.force_update_transform()
	race._reset_pass_tracking()
	race.phase = RaceSession.Phase.RACING
	race.car.active = true
	race.camera.snap()
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := RaceHUD.new()
	hud.session = race
	layer.add_child(hud)
	hud.relayout()
	DriveInput.clear()
	DriveInput.enabled = true
	frame_ms.clear()
	draw_calls_peak = 0
	primitives_peak = 0
	video_mem_peak = 0
	physics_steps = 0
	sampled_physics_steps = 0
	focus_losses = 0
	focus_losses_during_sampling = 0
	sample_start_distance = -1.0
	sample_start_physics_frame = 0
	print("AURORA PROFILE BEGIN: ", config.id, " (30 s real time; first 5 s excluded)")
	start_usec = Time.get_ticks_usec()
	last_usec = start_usec
	sampling = true
	while sampling: await get_tree().process_frame
	DriveInput.clear()
	var end_distance := race.route.player_distance(race.progress, race.car.global_position)
	var sorted := frame_ms.duplicate()
	sorted.sort()
	var total_ms := 0.0
	for value in frame_ms: total_ms += value
	var row := {
		"vehicle": config.id,
		"racers": race.opponents.size() + 1,
		"assist": true,
		"periodic_boost": true,
		"run_wall_seconds": float(end_usec - start_usec) / 1000000.0,
		"game_elapsed_seconds": race.elapsed,
		"sampled_wall_seconds": total_ms / 1000.0,
		"sampled_frames": frame_ms.size(),
		"frame_ms_p50": percentile(sorted, 0.50),
		"frame_ms_p95": percentile(sorted, 0.95),
		"frame_ms_p99": percentile(sorted, 0.99),
		"frame_ms_max": sorted[-1] if not sorted.is_empty() else 0.0,
		"average_fps": float(frame_ms.size()) * 1000.0 / total_ms if total_ms > 0 else 0.0,
		"draw_calls_peak": draw_calls_peak,
		"primitives_peak": primitives_peak,
		"video_mem_peak_bytes": video_mem_peak,
		"physics_steps": physics_steps,
		"sampled_physics_steps": sampled_physics_steps,
		"sample_start_physics_frame": sample_start_physics_frame,
		"start_fraction": START_FRACTION,
		"sample_start_fraction": sample_start_distance / race.route.length,
		"end_fraction": end_distance / race.route.length,
		"distance_travelled_m": end_distance - start_distance,
		"rescues": race.rescues,
		"focus_losses": focus_losses,
		"focus_losses_during_sampling": focus_losses_during_sampling,
		"window_focused_at_end": get_window().has_focus(),
		"finished": race.phase == RaceSession.Phase.FINISHED,
		"map_revision": race.map.content_revision,
	}
	rows.append(row)
	print("AURORA PROFILE RESULT: ", JSON.stringify(row))
	race.car.active = false
	race.set_physics_process(false)
	layer.queue_free()
	race.queue_free()
	race = null
	for unused in 6: await get_tree().process_frame

func run() -> void:
	# Refuse synthetic timing and headless rendering instead of producing an
	# apparently valid desktop render report under those conditions.
	for argument in OS.get_cmdline_args():
		if argument == "--fixed-fps" or argument.begins_with("--fixed-fps=") or argument == "--headless":
			push_error("Aurora profiling requires a rendered desktop window without --fixed-fps or --headless.")
			get_tree().quit(2)
			return
	if DisplayServer.get_name() == "headless":
		push_error("Aurora profiling requires a rendered desktop window.")
		get_tree().quit(2)
		return
	if map_config() == null:
		push_error("Aurora profiling requires the aurora_run map.")
		get_tree().quit(2)
		return
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = RESOLUTION
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	# No player records or preferences are written by this scene.
	for id: String in ["comet", "rover"]:
		var config := Content.vehicle_by_id(id)
		if config == null:
			errors.append("Missing vehicle " + id)
			continue
		await profile_vehicle(config)
	var report := {
		"scope": "Desktop real-time rendering and ArcadeVehicle physics with HUD and the current friendly field. Each car starts at 24 percent with initialized checkpoint state, then drives for 30 wall-clock seconds; first 5 seconds excluded. Partial-course performance sample, not a complete race, mobile benchmark, or isolated CPU/GPU timing.",
		"clock": "Time.get_ticks_usec monotonic process-frame intervals; Godot 4 equivalent of the old OS timer",
		"percentiles": "Linear interpolation on sorted frame intervals (index = p * (n - 1))",
		"average_fps_method": "sampled frame count / sum of sampled wall-clock frame intervals",
		"created_utc": Time.get_datetime_string_from_system(true),
		"engine": Engine.get_version_info(),
		"os": {"name": OS.get_name(), "version": OS.get_version(), "processor": OS.get_processor_name(), "processor_count": OS.get_processor_count()},
		"video_adapter": RenderingServer.get_video_adapter_name(),
		"display_server": DisplayServer.get_name(),
		"renderer_setting": ProjectSettings.get_setting("rendering/renderer/rendering_method", ""),
		"resolution": [RESOLUTION.x, RESOLUTION.y],
		"quality": "high",
		"fps_cap": 60,
		"physics_hz": Engine.physics_ticks_per_second,
		"vsync_requested": "enabled",
		"vsync_actual_mode": DisplayServer.window_get_vsync_mode(),
		"warmup_seconds": WARMUP_SECONDS,
		"run_seconds_per_vehicle": RUN_SECONDS,
		"boost_schedule_physics_ticks": {"period": 600, "offset": 240},
		"audio_muted": true,
		"order": ["comet", "rover"],
		"cache_note": "Sequential in one process, separate 5 s warmups; later vehicle may benefit from shared resource and shader caches.",
		"measurement_note": "Includes VSync and 60 FPS cap waiting, OS scheduling and rendering. Render counters are per-frame monitor peaks during sampled intervals; video memory is Godot-reported, not total system GPU memory. A zero memory monitor can indicate unsupported reporting. Run without concurrent captures or heavy workloads. Focus changes are recorded, not filtered away.",
		"rows": rows,
		"errors": errors,
	}
	DirAccess.make_dir_recursive_absolute("res://builds")
	var output := FileAccess.open(OUT, FileAccess.WRITE)
	if output == null:
		push_error("Cannot write Aurora profile: " + error_string(FileAccess.get_open_error()))
		get_tree().quit(2)
		return
	output.store_string(JSON.stringify(report, "\t"))
	output.close()
	print("AURORA PROFILE COMPLETE: ", ProjectSettings.globalize_path(OUT))
	get_tree().quit(0 if errors.is_empty() else 2)
