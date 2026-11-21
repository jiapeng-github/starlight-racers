extends Node

var checks := 0
var failures := 0
var world: TrackWorld
var objects: Array[Node] = []
var report: Array[Dictionary] = []

func _ready() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count: await get_tree().physics_frame

func solid(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	world.add_child(body)
	body.position = at
	body.force_update_transform()
	objects.append(body)
	return body

func vehicle(config: VehicleDefinition, at: Vector3, yaw: float = 0) -> ArcadeVehicle:
	var car := ArcadeVehicle.new()
	world.add_child(car)
	car.configure(config, world)
	car.reset_to(Transform3D(Basis(Vector3.UP, yaw), at))
	car.assist_enabled = false
	car.force_update_transform()
	objects.append(car)
	return car

func cleanup() -> void:
	for object in objects: object.queue_free()
	objects.clear()
	DriveInput.clear()
	await frames(3)

func run() -> void:
	world = TrackWorld.new()
	world.points = PackedVector3Array([Vector3(0,0,100), Vector3.ZERO, Vector3(0,0,-100), Vector3(0,0,-200), Vector3(0,0,-300), Vector3(500,0,-300), Vector3(500,0,100)])
	add_child(world)
	var floor_body := solid(Vector3(0,-.5,0), Vector3(4000,1,4000))
	objects.erase(floor_body)
	DriveInput.enabled = true
	await frames(3)
	for config in Content.vehicles:
		# Same-speed neighbors are harmless; resistance applies to relative side speed.
		check(RacerContact.loss(config, Vector3.FORWARD, Vector3.LEFT, 0) == 0, config.id + " equal-speed contact has no speed penalty")
		var car := vehicle(config, Vector3(0,.52,0))
		car.active = true
		car.speed = 20
		car.receive_contact(17, Vector3.LEFT, 8, car.global_position)
		var retained := car.speed
		var serial := car.impact_serial
		for i in 90:
			car.contact_clock += 1.0/60
			car.receive_contact(17, Vector3.LEFT, 8, car.global_position)
		check(car.speed == retained and car.impact_serial == serial, "Continuous pair contact is charged once " + config.id)
		check(car.contact_push.length() <= 2.0, "Contact shove is bounded " + config.id)
		check(car.feedback.kick.length() < .12, "Impact body motion is gentle " + config.id)
		var recovery := car.recovery_remaining
		await frames(50)
		check(car.recovery_remaining == 0, "Resistance recovery ends " + config.id)
		report.append({"vehicle": config.id, "side_contact_speed":retained, "recovery_seconds":recovery})
		await cleanup()
		# Real shallow rail: one impact, stable sliding and prompt release.
		solid(Vector3(4,2,0), Vector3(.5,4,500))
		car = vehicle(config, Vector3(0,.52,0), -deg_to_rad(18))
		await frames(3)
		car.active = true
		car.speed = 24
		for i in 90:
			await frames(1)
			if car.scrape_latched: break
		check(car.scrape_latched, "Shallow wall physically contacted " + config.id)
		serial = car.impact_serial
		await frames(45)
		print("RAIL ",config.id," serial=",serial," -> ",car.impact_serial," speed=",car.speed," pos=",car.position)
		check(car.impact_serial == serial, "Rail does not replay impact every tick " + config.id)
		check(car.speed > config.max_speed * .65 and car.scrape_intensity > 0, "Sustained scrape keeps forward motion " + config.id)
		check(car.global_position.x < 3.75, "Car stays inside rail " + config.id)
		var audio := RaceAudio.new()
		audio.car = car
		world.add_child(audio)
		objects.append(audio)
		RaceAudio.set_volume(0)
		await frames(12)
		check(audio.scrape.playing and audio.scrape.volume_db < -20, "Scrape has a quiet continuous sound " + config.id)
		get_tree().paused = true
		var paused_at := car.position
		for i in 4: await get_tree().process_frame
		check(audio.scrape.stream_paused and car.position == paused_at, "Pause freezes contact movement and sound " + config.id)
		get_tree().paused = false
		car.rotation.y = deg_to_rad(12)
		await frames(65)
		check(not car.scrape_latched and car.recovery_remaining == 0, "Leaving rail clears friction and recovery " + config.id)
		check(not audio.scrape.playing, "Friction sound fades after leaving wall " + config.id)
		car.active = false
		await frames(2)
		check(not audio.engine.playing and not audio.bump.playing and not audio.boost.playing, "Finishing stops collision and engine audio " + config.id)
		await cleanup()
		# Nitro head-on: stop, separate slightly, keep steering; cooldown cannot reset.
		solid(Vector3(0,2,-8), Vector3(100,4,.5))
		car = vehicle(config, Vector3(0,.52,0))
		await frames(3)
		car.active = true
		car.speed = 32
		car.boost_remaining = 2
		car.cooldown_remaining = 6
		for i in 40:
			await frames(1)
			if car.impact_serial > 0: break
		check(car.speed < .1 and car.boost_remaining == 0, "Head-on cancels nitro and stops " + config.id)
		check(car.cooldown_remaining > 5.8, "Impact preserves recharge " + config.id)
		var contact_z := car.global_position.z
		await frames(6)
		check(car.global_position.z > contact_z + .015, "Head-on creates steering room " + config.id)
		Input.action_press("steer_right")
		await frames(65)
		check(absf(car.rotation.y) > .3 and car.global_position.z > -8, "Stopped car can steer without penetrating wall " + config.id)
		car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0,.52,0)))
		check(car.contact_push == Vector3.ZERO and car.recovery_remaining == 0 and car.feedback.kick == Vector3.ZERO, "Rescue clears collision state " + config.id)
		await cleanup()
		# Two genuine moving bodies: faster rear car cannot pass through the leader.
		var slow: VehicleDefinition = config.duplicate()
		slow.max_speed = 10
		var lead := vehicle(slow, Vector3(0,.52,-7))
		lead.active = true
		lead.speed = 10
		car = vehicle(config, Vector3(0,.52,0))
		await frames(3)
		car.active = true
		car.speed = 32
		car.boost_remaining = 2
		car.cooldown_remaining = 6
		var never_crossed := true
		for i in 90:
			await frames(1)
			never_crossed = never_crossed and car.global_position.z > lead.global_position.z + config.collision_size.z * .8
		print("REAR ",config.id," positions=",car.position," / ",lead.position," serial=",car.impact_serial," boosts=",car.boost_remaining," speeds=",car.speed," / ",lead.speed," crossed=",not never_crossed," yaw=",car.rotation.y)
		check(never_crossed and car.impact_serial > 0, "Rear impact uses physical separation " + config.id)
		check(car.boost_remaining == 0 and lead.speed <= 10.01, "Rear hit cancels attacker jet without speeding up leader " + config.id)
		check(absf(car.speed - lead.speed) < 2, "Blocked speedometer follows actual travel " + config.id)
		await cleanup()
		# A side impact cannot push a stopped car through the physical rail.
		solid(Vector3(4,2,0), Vector3(.5,4,100))
		var parked: VehicleDefinition = config.duplicate()
		parked.max_speed = .01
		var pinned := vehicle(parked, Vector3(3.7-config.collision_size.x*.5,.52,0))
		car = vehicle(config, Vector3(-5,.52,0), -PI*.5)
		await frames(3)
		pinned.active = true
		car.active = true
		car.speed = 26
		var inside := true
		var level := true
		for i in 90:
			await frames(1)
			inside = inside and pinned.position.x + config.collision_size.x*.5 < 3.78
			level = level and pinned.position.y < .7 and car.position.y < .7
		check(inside and level and car.impact_serial > 0, "Side shove cannot squeeze car through rail or lift it " + config.id)
		await cleanup()
	# AI has to brake and pass a stopped player using a free lane.
	var route := RaceRoute.new(world)
	var blocker := vehicle(Content.vehicles[0], route.pose(190,-2.8).origin)
	var buddy := FriendlyRacer.new()
	world.add_child(buddy)
	objects.append(buddy)
	buddy.setup(route, Content.vehicles[1], 0)
	buddy.distance = 177
	buddy.transform = route.pose(buddy.distance, buddy.lane)
	buddy.speed = 22
	var slowed := false
	var changed_lane := false
	var bounded := true
	for i in 360:
		buddy.advance(1.0/60, i/60.0, 2)
		slowed = slowed or buddy.speed < 18
		changed_lane = changed_lane or absf(buddy.lane + 2.8) > 1
		bounded = bounded and absf(buddy.lane) < route.road_width*.5 - buddy.definition.collision_size.x*.5
		await frames(1)
	print("AI END ",buddy.distance," lane=",buddy.lane," speed=",buddy.speed," slowed=",slowed," changed=",changed_lane," at=",buddy.position," blocker=",blocker.position)
	check(slowed and changed_lane and buddy.distance > 215, "Buddy slows, changes lane and passes stopped player")
	check(bounded, "Buddy remains inside drivable corridor")
	await cleanup()
	# A narrow corridor with two blockers has no safe passing lane: wait physically.
	var narrow := RaceRoute.new(world)
	narrow.road_width = 8
	var left := vehicle(Content.vehicles[0], narrow.pose(190,-1.5).origin)
	var right := vehicle(Content.vehicles[1], narrow.pose(190,1.5).origin)
	buddy = FriendlyRacer.new()
	world.add_child(buddy)
	objects.append(buddy)
	buddy.setup(narrow, Content.vehicles[0], 0)
	buddy.distance = 177
	buddy.lane = 0
	buddy.home_lane = 0
	buddy.transform = narrow.pose(buddy.distance)
	buddy.force_update_transform()
	buddy.speed = 22
	await frames(3)
	for i in 180:
		buddy.advance(1.0/60, i/60.0, 2)
		await frames(1)
	check(buddy.distance < 187 and buddy.speed < 1, "Three-car squeeze brakes instead of crossing blocked cars")
	check(absf(buddy.position.x) < 2.2 and left.position.x == -1.5 and right.position.x == 1.5, "No free lane means no rail squeeze or teleport")
	await cleanup()
	check(report[1].side_contact_speed > report[0].side_contact_speed and report[1].recovery_seconds < report[0].recovery_seconds, "Rover resists side contacts and recovers faster than Comet")
	DirAccess.make_dir_recursive_absolute("res://builds/collision-review")
	FileAccess.open("res://builds/collision-review/physics.json", FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("COLLISIONS: %d checks, %d failures" % [checks,failures])
	get_tree().quit(0 if failures == 0 else 1)
