extends Node

var checks := 0
var failures := 0
var reports: Array[Dictionary] = []

func _ready() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	for map in Content.maps:
		var race := RaceSession.new()
		add_child(race)
		check(race.setup(map, Content.vehicles[0], QualityProfile.PROFILES.high, true, false, true) == OK, "Six racers load " + map.id)
		race.set_physics_process(false)
		race.car.set_physics_process(false)
		RaceAudio.set_volume(0)
		check(race.opponents.size() == 5 and race.placement() == 6, "Player and five rivals form the field")
		var names := {}
		var colors := {}
		for i in race.opponents.size():
			var rival := race.opponents[i]
			names[rival.racer_name] = true
			colors[rival.racer_color] = true
			check(rival.definition.id == ("rover" if i % 2 == 0 else "comet"), "Alternating car models retain real attributes")
			for j in range(i+1, race.opponents.size()):
				check(rival.position.distance_to(race.opponents[j].position) > 4.5, "Grid bodies start separated")
		check(names.size() == 5 and colors.size() == 5, "Every rival has a distinct name and color")
		var layer := CanvasLayer.new()
		add_child(layer)
		var hud := RaceHUD.new()
		hud.session = race
		layer.add_child(hud)
		for frame in 3: await get_tree().process_frame
		check(hud.rank_total.text == "/ 6" and hud.partner_tags.size() == 5, "HUD counts all six racers")
		var all_finished := false
		var continuous := true
		var inside := true
		var within_car_limits := true
		var time := 0.0
		# The player stays behind: leaders must race and use nitro on their own.
		for tick in 13200:
			time += 1.0/60
			for rival in race.opponents:
				var previous := rival.distance
				rival.advance(1.0/60, time, map.laps, 0)
				continuous = continuous and rival.distance >= previous - .034 and rival.distance - previous < .8
				inside = inside and absf(rival.lane) < map.road_width*.5-rival.definition.collision_size.x*.5
				within_car_limits = within_car_limits and rival.speed <= rival.definition.max_speed*rival.definition.boost_multiplier+.01
			await get_tree().physics_frame
			all_finished = race.opponents.all(func(r): return r.finish_time > 0)
			if all_finished: break
		check(all_finished, "All five AI complete both laps without a moving player " + map.id)
		check(continuous and inside, "Progress stays continuous and inside road corridor " + map.id)
		check(within_car_limits, "Stronger AI still respects each vehicle's physical speed limit")
		check(race.opponents.all(func(r): return r.boost_count >= 3), "Leading drivers actively use multiple nitro charges")
		var finish_times := race.opponents.map(func(r): return r.finish_time)
		check(float(finish_times.max()) - float(finish_times.min()) > 10, "Field has meaningful pace tiers instead of one equally fast pack")
		var finish_rows: Array[Dictionary] = []
		for rival in race.opponents:
			finish_rows.append({"name":rival.racer_name,"style":rival.driver_profile.style,"car":rival.vehicle_id,"seconds":rival.finish_time,"boosts":rival.boost_count,"yields":rival.yield_count})
			var final_time := rival.finish_time
			var final_distance := rival.distance
			rival.advance(2.0, time+2, map.laps, 0)
			check(rival.finish_time == final_time and rival.distance == final_distance and rival.collision_layer == 0 and not rival.visual.visible, "Finished racer clears the line without changing result")
		reports.append({"map":map.id,"racers":6,"width":map.road_width,"length":race.route.length,"results":finish_rows})
		layer.queue_free()
		race.queue_free()
		for i in 3: await get_tree().process_frame
	await test_blocked_queue()
	await test_driver_styles()
	await test_finish_sprint()
	DirAccess.make_dir_recursive_absolute("res://builds/six-challenge")
	FileAccess.open("res://builds/six-challenge/ai-races.json",FileAccess.WRITE).store_string(JSON.stringify(reports,"\t"))
	print("FRIENDLY FIELD: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func test_blocked_queue() -> void:
	var track := TrackWorld.new()
	track.points = PackedVector3Array([Vector3.ZERO,Vector3(0,0,-100),Vector3(0,0,-200),Vector3(100,0,-200),Vector3(100,0,0)])
	var route := RaceRoute.new(track)
	route.road_width = 8
	track.free()
	var cars: Array[FriendlyRacer] = []
	for i in 3:
		var car := FriendlyRacer.new()
		add_child(car)
		car.setup(route,Content.vehicles[1 if i < 2 else 0],i)
		car.distance = 140 if i < 2 else 128
		car.lane = -1.5 if i == 0 else 1.5 if i == 1 else 0.0
		car.home_lane = car.lane
		car.transform = route.pose(car.distance,car.lane)
		car.force_update_transform()
		cars.append(car)
	var follower := cars[2]
	follower.speed = 20
	var reversed := false
	var continuous := true
	for tick in 420:
		var before := follower.distance
		follower.advance(1.0/60,tick/60.0,2)
		var step := follower.distance-before
		reversed = reversed or step < -.01
		continuous = continuous and step >= -.034 and step < .5
		await get_tree().physics_frame
	check(reversed and follower.yield_count > 0, "Blocked following AI briefly reverses to make room")
	check(continuous and follower.distance < 138, "Yielding uses real bounded motion and cannot cross two blocked cars")
	for car in cars: car.queue_free()
	for i in 3: await get_tree().process_frame

func test_driver_styles() -> void:
	# Put every driver in the same car, on the same road, with no other traffic.
	# Observe actual motion to distinguish personality from model/color changes.
	var track := TrackWorld.new()
	track.points = CloudRoute.sample(Content.maps[0].route_anchors, 192)
	var route := RaceRoute.new(track)
	track.free()
	var samples: Array[Dictionary] = []
	for index in FriendlyRacer.DRIVER_PROFILES.size():
		var driver := FriendlyRacer.new()
		add_child(driver)
		driver.setup(route, Content.vehicle_by_id("comet"), index)
		driver.home_lane = 0
		var cruise_at_five := 0.0
		var min_curve := 1.0
		for tick in 12000:
			driver.advance(1.0/60, (tick+1)/60.0, 2)
			if tick == 299: cruise_at_five = driver.speed
			min_curve = minf(min_curve, driver.curve_speed_factor)
			if driver.finish_time >= 0: break
		check(driver.finish_time > 0, "Every driving style completes an isolated race")
		samples.append({"style":driver.driver_profile.style,"seconds":driver.finish_time,"cruise":cruise_at_five,"curve":min_curve,"boosts":driver.boost_count})
		driver.free()
		for i in 3: await get_tree().process_frame
	check(float(samples[0].cruise) > float(samples[4].cruise)+2, "Sprinter and learner have different actual cruising speeds in identical cars")
	check(float(samples[1].curve) > float(samples[3].curve)+.05, "Corner expert carries more speed into bends than the burst driver")
	check(int(samples[0].boosts) > int(samples[4].boosts)+2, "Sprinter uses nitro more frequently than the learner")
	check(float(samples[4].seconds) > float(samples[1].seconds)+8, "Style differences remain visible in complete race times")
	print("DRIVER STYLES ", JSON.stringify(samples))

func test_finish_sprint() -> void:
	var track := TrackWorld.new()
	track.points = PackedVector3Array([Vector3.ZERO, Vector3(0,0,-1000), Vector3(1000,0,-1000), Vector3(1000,0,0)])
	var route := RaceRoute.new(track)
	track.free()
	var driver := FriendlyRacer.new()
	add_child(driver)
	for cooldown: float in [0.0, 2.0]:
		driver.setup(route, Content.vehicle_by_id("comet"), 1)
		driver.distance = route.length*2-140
		driver.transform = route.pose(driver.distance, driver.lane)
		driver.force_update_transform()
		driver.speed = 24
		driver.nitro_ready_time = 1000
		driver.cooldown_remaining = cooldown
		for tick in 120:
			driver.advance(1.0/60, 120+tick/60.0, 2)
			if tick == 0:
				check((driver.boost_count == 1) if cooldown == 0 else (driver.boost_count == 0), "Finish sprint spends a ready charge but never skips recharge")
			if cooldown > 0 and tick == 59:
				check(driver.boost_count == 0 and driver.cooldown_remaining > .9, "Finish sprint still waits through the full cooldown")
			await get_tree().physics_frame
		for tick in 3:
			driver.advance(1.0/60, 122+tick/60.0, 2)
			await get_tree().physics_frame
		check(driver.boost_count == 1, "Ready nitro is used before the line even during the driver's usual extra wait")
		check(driver.speed <= driver.definition.max_speed*driver.definition.boost_multiplier, "Sprint obeys the car's existing boosted speed limit")
		check(driver.cooldown_remaining > 0 and driver.boost_remaining >= 0, "Sprint keeps the normal nitro charge lifecycle")
	driver.free()
	for i in 3: await get_tree().process_frame
