extends Node
var checks := 0
var failures := 0
var world: TrackWorld
var reports: Array[Dictionary] = []
func _ready() -> void: call_deferred("run")
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
func frames(count: int) -> void:
	for i in count: await get_tree().physics_frame
func solid(at: Vector3, dimensions: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	collision.shape = box
	body.add_child(collision)
	world.add_child(body)
	return body
func vehicle(config: VehicleDefinition, angle: float = 0) -> ArcadeVehicle:
	var car := ArcadeVehicle.new()
	world.add_child(car)
	car.configure(config,world)
	car.assist_enabled = false
	car.reset_to(Transform3D(Basis(Vector3.UP,angle),Vector3(0,config.collision_size.y*.5+.03,0)))
	DriveInput.enabled = true
	DriveInput.clear()
	return car
func run() -> void:
	world = TrackWorld.new()
	world.points = PackedVector3Array([Vector3.ZERO,Vector3(0,0,-1000),Vector3(1000,0,-1000),Vector3(1000,0,0)])
	add_child(world)
	solid(Vector3(0,-.5,0),Vector3(6000,1,6000))
	await frames(3)
	for config in Content.vehicles:
		check(config.validation_errors().is_empty(),config.id+" valid physical definition")
		var invalid: VehicleDefinition = config.duplicate()
		invalid.graze_speed_loss = NAN
		check(not invalid.validation_errors().is_empty(),"Nonfinite resistance rejected")
		invalid.graze_speed_loss = .8
		check(not invalid.validation_errors().is_empty(),"Excessive scrape loss rejected")
		invalid.graze_speed_loss = .1
		invalid.boost_duration = INF
		check(not invalid.validation_errors().is_empty(),"Nonfinite boost rejected")
		for key in VehicleDefinition.STAT_KEYS:
			check(config.stat_level(key) >= 1 and config.stat_level(key) <= 5,"All ratings bounded")
		var car := vehicle(config)
		await frames(3)
		car.active = true
		var acceleration_seconds := 0.0
		for tick in 180:
			await frames(1)
			if acceleration_seconds == 0 and car.speed >= 80/3.6: acceleration_seconds = (tick+1)/60.0
		check(absf(acceleration_seconds-80/3.6/config.acceleration) < .04,config.id+" actual 0-80 time follows its acceleration")
		check(absf(car.speed-config.max_speed) < .01,config.id+" actual straight speed reaches its own top speed")
		var top := car.speed
		DriveInput.key_boost = true
		await frames(2)
		check(car.boost_remaining > 0,"Boost starts")
		var remaining := car.boost_remaining
		DriveInput.key_boost = true
		await frames(2)
		check(car.boost_remaining < remaining,"Active boost cannot restart")
		check(is_equal_approx(car.cooldown_remaining,6.0),"Recharge is frozen during active jet")
		var active_ticks := 4
		while car.boost_remaining > 0 and active_ticks < 240:
			await frames(1)
			active_ticks += 1
		check(absf(active_ticks/60.0-config.boost_duration) < .04,config.id+" actual jet duration uses vehicle value")
		check(car.cooldown_remaining > 5.96 and car.cooldown_remaining <= 6,"Six seconds remain after jet ends")
		DriveInput.key_boost = true
		await frames(4)
		check(car.boost_remaining == 0,"Recharge rejects another boost")
		await frames(370)
		DriveInput.key_boost = true
		await frames(2)
		check(car.boost_remaining > 0,"Boost becomes available after recharge")
		car.reset_to(Transform3D(Basis.IDENTITY,Vector3(0,.5,0)))
		check(car.boost_remaining == 0 and car.cooldown_remaining > 5.9,"Rescue cancels jet without bypassing recharge")
		car.queue_free()
		await frames(3)
		# Isolate steering at the same 60 km/h, changing no steering or suspension values.
		var turn_config: VehicleDefinition = config.duplicate()
		turn_config.max_speed = 60/3.6
		car = vehicle(turn_config)
		await frames(3)
		car.speed = turn_config.max_speed
		car.active = true
		Input.action_press("steer_right")
		await frames(30)
		var turned := absf(car.rotation.y)
		check(turned > .3 and turned < 1.1,"Steering remains bounded and responsive")
		DriveInput.clear()
		car.queue_free()
		await frames(3)
		# Negligible throttle isolates impact losses from acceleration after the impact.
		var scrape_config: VehicleDefinition = config.duplicate()
		scrape_config.acceleration = .001
		var wall := solid(Vector3(4,2,0),Vector3(.5,4,2000))
		car = vehicle(scrape_config,-deg_to_rad(18))
		await frames(3)
		car.speed = 20
		car.active = true
		for tick in 120:
			await frames(1)
			if car.scrape_latched: break
		check(car.scrape_latched,"Real guardrail collision occurs")
		var scrape_speed := car.speed
		check(absf(scrape_speed-20*(1-config.graze_speed_loss)) < .05,"First graze uses configured loss "+config.id)
		await frames(30)
		check(absf(car.speed-scrape_speed) < .05,"Sustained graze does not deduct loss every frame")
		check(car.global_position.x < 4,"Resistance never passes through guardrail")
		car.queue_free()
		wall.queue_free()
		await frames(3)
		wall = solid(Vector3(0,2,-8),Vector3(100,4,.5))
		car = vehicle(scrape_config)
		await frames(3)
		car.speed = 20
		car.active = true
		await frames(55)
		check(car.speed < .1 and car.global_position.z > -8,"Frontal wall stops %s (speed=%.4f, at=%s, active=%s)"%[config.id,car.speed,car.global_position,car.active])
		car.queue_free()
		wall.queue_free()
		await frames(3)
		reports.append({"id":config.id,"top_kmh":top*3.6,"zero_to_80_seconds":acceleration_seconds,"turn_60kmh_half_second_radians":turned,"graze_speed_mps":scrape_speed,"boost_seconds":active_ticks/60.0})
	check(absf(reports[0].top_kmh-reports[1].top_kmh) < .01,"Both cars reach the same tuned top speed")
	check(reports[0].zero_to_80_seconds < reports[1].zero_to_80_seconds,"Comet reaches 80 km/h before Rover after acceleration tuning")
	check(reports[1].turn_60kmh_half_second_radians > reports[0].turn_60kmh_half_second_radians,"Rover turns more at identical speed and input")
	check(reports[1].graze_speed_mps > reports[0].graze_speed_mps,"Rover loses less speed at the same impact")
	check(reports[0].boost_seconds > reports[1].boost_seconds,"Comet has longer actual boost")
	world.queue_free()
	await frames(3)
	await test_partner_definitions()
	DirAccess.make_dir_recursive_absolute("res://docs/previews/vehicle-attributes")
	FileAccess.open("res://docs/previews/vehicle-attributes/physics.json",FileAccess.WRITE).store_string(JSON.stringify(reports,"\t"))
	print("VEHICLE ATTRIBUTES: %d checks, %d failures"%[checks,failures])
	get_tree().quit(0 if failures == 0 else 1)

func test_partner_definitions() -> void:
	var baselines: Array[Dictionary] = []
	for player in Content.vehicles:
		var race := RaceSession.new()
		add_child(race)
		race.setup(Content.maps[0],player,QualityProfile.PROFILES.high,true,false,true)
		race.set_physics_process(false)
		race.car.set_physics_process(false)
		RaceAudio.set_volume(0)
		for i in race.opponents.size():
			var racer := race.opponents[i]
			var config := Content.vehicle_by_id("rover" if i % 2 == 0 else "comet")
			check(racer.definition == config and racer.vehicle_id == config.id,"Partner uses its model's actual definition")
			check(is_equal_approx(racer.cruise_speed,config.max_speed*FriendlyRacer.CRUISE_FACTOR),"Partner top speed comes from its own definition")
			check(racer.acceleration_rate == config.acceleration,"Partner accelerates using its own definition")
			if player == Content.vehicles[0]: baselines.append({"cruise":racer.cruise_speed,"accel":racer.acceleration_rate})
			else: check(racer.cruise_speed == baselines[i].cruise and racer.acceleration_rate == baselines[i].accel,"Changing player car cannot rescale partners")
			for other in race.opponents: other.collision_layer = 2 if other == racer else 0
			for tick in 1200:
				racer.advance(1.0/60,20+tick/60.0,2,racer.distance+80)
				if racer.boost_remaining > 0: break
			check(racer.boost_remaining == config.boost_duration,"Partner's straight-line catch-up uses its own nitro duration")
			check(racer.target_speed > racer.cruise_speed*float(racer.driver_profile.pace)*1.2,"Partner nitro changes actual speed target")
		var key := race.record_key()
		check(key.ends_with("friendly7-6cars") and "@%d"%player.content_revision in key,"New driving rules use revised record key")
		race.queue_free()
		await frames(3)
	DriveInput.clear()
