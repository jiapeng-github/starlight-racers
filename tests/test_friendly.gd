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
func run() -> void:
	var race := RaceSession.new()
	add_child(race)
	check(race.setup(Content.maps[0], Content.vehicles[0], QualityProfile.PROFILES.high, true, false, true) == OK, "Friendly loads")
	check(race.opponents.size() == 5, "Five partners plus one player")
	var first := race.opponents[0]
	check(absf(first.lane) > 2, "Separate starting lanes")
	check(is_equal_approx(first.distance-race.route.player_distance(race.progress,race.car.global_position),8.0),"First grid row starts eight metres ahead of player")
	check(is_equal_approx(race.opponents[1].distance,first.distance) and is_equal_approx(race.opponents[2].distance-first.distance,8.0),"Two-wide grid has eight-metre row spacing")
	var start := first.distance
	await get_tree().physics_frame
	check(first.distance == start, "AI waits for countdown")
	race.phase = RaceSession.Phase.RACING
	race.car.active = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(first.distance > start, "AI starts with race")
	get_tree().paused = true
	start = first.distance
	await get_tree().process_frame
	await get_tree().process_frame
	check(first.distance == start, "Pause freezes AI")
	get_tree().paused = false
	race.set_physics_process(false)
	var route := race.route
	check(route.length > 500, "Route measured in metres")
	check(route.pose(0).origin.is_equal_approx(route.pose(route.length).origin), "Lap wraps continuously")
	var progress := RaceProgress.new(8, 2)
	var cheat := route.player_distance(progress, race.track.gates[6].origin)
	check(cheat <= route.gate_distances[1], "Shortcut cannot grant checkpoint progress")
	for gate in [1,2,3,4,5,6,7,0]: progress.cross_gate(gate, true)
	check(route.player_distance(progress, race.track.gates[0].origin) >= route.length, "Second lap outranks first")
	race.progress = RaceProgress.new(8, 2)
	first.distance = 100
	race.opponents[1].distance = 110
	check(race.placement() == 6, "Five opponents ahead gives sixth")
	race.rescue(true)
	check(race.placement() == 6, "Rescue cannot leap ahead")
	# Restore coherent physical grid poses after the ranking-only fixtures above.
	for i in race.opponents.size():
		var opponent := race.opponents[i]
		opponent.distance = RaceSession.GRID_ROW_GAP * (1 + i / 2)
		opponent.transform = race.route.pose(opponent.distance, opponent.lane)
		opponent.force_update_transform()
	for tick in 12000:
		for opponent in race.opponents: opponent.advance(1.0/60, (tick + 1)/60.0, 2)
		await get_tree().physics_frame
		if race.opponents.all(func(r): return r.finish_time > 0): break
	check(race.opponents.all(func(r): return r.finish_time > 0), "All five partners finish two laps")
	check(is_equal_approx(first.distance, route.length * 2), "AI stops at finish")
	var finish := first.finish_time
	first.advance(2, 999, 2)
	check(first.finish_time == finish, "Finish time immutable")
	check(race.record_key().ends_with("friendly7-6cars"), "Friendly records separated")
	race.queue_free()
	await get_tree().process_frame
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	app.mode_choice.select(0)
	await app.start_race()
	check(app.session.friendly and app.session.opponents.size() == 5, "Menu launches friends")
	app.session.opponents[0].distance = 200
	await app.retry_race()
	check(is_equal_approx(app.session.opponents[0].distance-app.session.route.player_distance(app.session.progress,app.session.car.global_position),8.0) and app.session.final_place == 0, "Retry resets opponents and result")
	await app.show_menu()
	app.mode_choice.select(1)
	await app.start_race()
	check(not app.session.friendly and app.session.opponents.is_empty(), "Free drive keeps no rivals")
	app.queue_free()
	await get_tree().process_frame
	print("FRIENDLY: %d checks, %d failures" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
