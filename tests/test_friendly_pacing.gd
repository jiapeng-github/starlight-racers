extends Node

var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _ready() -> void:
	call_deferred("run")

func corner_floor(racer: FriendlyRacer, route: RaceRoute) -> float:
	# Match speed, lane and driver; only the car's steering capability differs.
	var minimum := 1.0
	for sample in 192:
		racer.distance = route.length * sample / 192.0
		racer.speed = 25.0
		racer.lane = 0
		racer.curve_speed_factor = 1.0
		racer.advance(1.0 / 60.0, 1.0, 2)
		minimum = minf(minimum, racer.curve_speed_factor)
	return minimum

func run() -> void:
	# Use the shipped track's exact samples without creating scenery or a player.
	var track := TrackWorld.new()
	track.points = CloudRoute.sample(Content.maps[0].route_anchors, 192)
	track.gates.append(Transform3D(Basis.IDENTITY, track.points[0]))
	var route := RaceRoute.new(track)
	track.free()
	var orange := FriendlyRacer.new()
	var green := FriendlyRacer.new()
	add_child(orange)
	add_child(green)
	orange.racecraft_enabled = false
	green.racecraft_enabled = false
	orange.setup(route, Content.vehicle_by_id("rover"), 0)
	green.setup(route, Content.vehicles[0], 1)
	check(orange.vehicle_id == "rover" and orange.visual.name == "Rover", "Orange partner uses authored explorer model")
	check(green.vehicle_id == "comet" and green.visual.name == "Comet", "Green partner uses authored comet model")
	check(orange.nameplate_height > green.nameplate_height, "Nameplate anchors fit distinct roof heights")
	check(orange.find_children("*", "Label3D", true, false).is_empty() and green.find_children("*", "Label3D", true, false).is_empty(), "Partners no longer contain scaling 3D name labels")
	check(orange is CharacterBody3D and green is CharacterBody3D and orange.collision_layer == 2 and green.collision_mask == 2, "Partners use swept car collisions")
	check(orange.lane == -green.lane and absf(orange.lane) > 2.5, "Partners retain separate lanes")
	var green_paints := 0
	var originals_unchanged := true
	for mesh: MeshInstance3D in green.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			var active := mesh.get_active_material(surface) as StandardMaterial3D
			if original and active and active != original:
				green_paints += 1
				originals_unchanged = originals_unchanged and active.albedo_color.g > active.albedo_color.r and original.albedo_color != active.albedo_color
	check(green_paints > 0 and originals_unchanged, "Green paint overrides are local and preserve shared blue player materials")

	# A complete lap pair checks integration, curve response and finish timing.
	for racer: FriendlyRacer in [orange, green]:
		var peak_acceleration := 0.0
		var peak_braking := 0.0
		var integration_error := 0.0
		var min_curve := 1.0
		var max_curve_after_start := 0.0
		var time := 0.0
		for tick in 12000:
			var previous_distance := racer.distance
			var previous_speed := racer.speed
			time += 1.0 / 60.0
			racer.advance(1.0 / 60.0, time, 2)
			if racer.finish_time >= 0:
				break
			peak_acceleration = maxf(peak_acceleration, (racer.speed - previous_speed) * 60.0)
			peak_braking = maxf(peak_braking, (previous_speed - racer.speed) * 60.0)
			integration_error = maxf(integration_error, absf(racer.distance - previous_distance - racer.speed / 60.0))
			if tick > 120:
				min_curve = minf(min_curve, racer.curve_speed_factor)
				max_curve_after_start = maxf(max_curve_after_start, racer.curve_speed_factor)
		check(racer.finish_time > 0 and racer.distance == route.length * 2, racer.racer_name + " completes two laps and stops at the finish")
		check(integration_error < 0.00001, racer.racer_name + " integrates progress without teleporting")
		check(peak_acceleration <= racer.definition.acceleration + 0.001 and peak_braking <= FriendlyRacer.BRAKING + 0.001, racer.racer_name + " respects its vehicle acceleration and braking limits")
		# Each car responds to the actual route, independent of its current tuning.
		check(min_curve < 0.995 and min_curve >= 0.70 and max_curve_after_start > 0.995, racer.racer_name + " slows for real bends and returns to cruising on straights")
		var finish := racer.finish_time
		racer.advance(10.0, time + 10.0, 2, 0.0)
		check(racer.finish_time == finish and racer.speed == 0.0, racer.racer_name + " finished racer cannot restart or change result")
		print("FRIENDLY_PACE_LAP ", JSON.stringify({"vehicle":racer.vehicle_id,"seconds":finish,"min_curve":min_curve,"max_accel":peak_acceleration,"max_braking":peak_braking}))
	# Current top speeds are equal; the two original driver profiles nearly cancel
	# the steering difference. A cross-driver 2% gap is not a valid requirement.
	var rover_config: VehicleDefinition = Content.vehicle_by_id("rover").duplicate()
	var comet_config: VehicleDefinition = Content.vehicle_by_id("comet").duplicate()
	rover_config.max_speed = 26.6666666667
	comet_config.max_speed = rover_config.max_speed
	orange.setup(route, rover_config, 0)
	green.setup(route, comet_config, 0)
	check(corner_floor(orange, route) > corner_floor(green, route) + 0.001, "At equal speed and driver confidence the agile rover needs less corner braking")

	green.setup(route, Content.vehicle_by_id("comet"), 1)
	var min_pace := 1.0
	var max_pace := 1.0
	var max_pace_step := 0.0
	# Keep a constant gap as both cars travel: first player leads, then trails.
	for gap in [150.0, -200.0, 12.0]:
		for tick in 480:
			var previous_pace := green.pace_multiplier
			green.advance(1.0 / 60.0, (tick + 1) / 60.0, 3, maxf(0.0, green.distance + gap))
			min_pace = minf(min_pace, green.pace_multiplier)
			max_pace = maxf(max_pace, green.pace_multiplier)
			max_pace_step = maxf(max_pace_step, absf(green.pace_multiplier - previous_pace))
		if gap > 24:
			check(is_equal_approx(green.pace_multiplier, 1.01), "Distant partner may catch up by at most one percent")
		elif gap < -36:
			check(is_equal_approx(green.pace_multiplier, 0.99), "Leading partner gently waits by at most one percent")
		else:
			check(is_equal_approx(green.pace_multiplier, 1.0), "Close lead stays inside neutral dead zone")
	check(min_pace >= 0.99 - 0.0001 and max_pace <= 1.01 + 0.0001, "Pacing never exceeds configured bounds")
	check(max_pace_step <= FriendlyRacer.CORRECTION_RATE / 60.0 + 0.00001, "Gap reversals change pace gradually")
	# A near-finish player disables catching, even if a partner is far behind.
	green.pace_multiplier = 1.01
	for tick in 180:
		green.distance = route.length * 2 - 300.0
		green.advance(1.0 / 60.0, 100 + tick / 60.0, 2, route.length * 2 - 40.0)
	check(is_equal_approx(green.pace_multiplier, 1.0), "Final approach releases catch-up when the player is near the line")
	green.pace_multiplier = 0.99
	for tick in 360:
		green.distance = route.length * 2 - 40.0
		green.advance(1.0 / 60.0, 100 + tick / 60.0, 2, green.distance - 200.0)
	check(is_equal_approx(green.pace_multiplier, 1.0), "Final approach releases waiting when partner is near the line")
	green.setup(route, Content.vehicles[0], 1)
	for tick in 300:
		green.advance(1.0 / 60.0, tick / 60.0, 2, NAN if tick % 2 else -1.0)
	check(is_equal_approx(green.pace_multiplier, 1.0) and is_finite(green.distance), "Missing or invalid player progress keeps neutral independent pace")
	orange.free()
	green.free()
	await get_tree().process_frame
	print("FRIENDLY PACING: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)
