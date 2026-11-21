extends Node
var checks := 0
var failures := 0
var cases: Array[Dictionary] = []
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func _ready() -> void: call_deferred("run")
func frames(count: int) -> void:
	for i in count: await get_tree().physics_frame

func inspect_route(race: RaceSession) -> void:
	var points := race.track.points
	var left := 0
	var right := 0
	var peaks := 0
	var minimum_radius := INF
	var ascent := 0.0
	var minimum_clearance := INF
	for i in points.size():
		var before := points[i]-points[(i-1+points.size())%points.size()]
		var after := points[(i+1)%points.size()]-points[i]
		var turn := Vector2(before.x,before.z).angle_to(Vector2(after.x,after.z))
		if turn > .04: left += 1
		if turn < -.04: right += 1
		minimum_radius = minf(minimum_radius,Vector2(after.x,after.z).length()/maxf(.00001,absf(turn)))
		if before.y > 0 and after.y <= 0 and points[i].y > 5: peaks += 1
		ascent += maxf(0,after.y)
		# Ignore adjacent samples; non-neighbouring ribbons must not overlap.
		for j in range(i+1,points.size()):
			var delta := mini(j-i,points.size()-(j-i))
			if delta < 6: continue
			var p := Vector2(points[i].x,points[i].z)
			var a := Vector2(points[j].x,points[j].z)
			var b := Vector2(points[(j+1)%points.size()].x,points[(j+1)%points.size()].z)
			minimum_clearance = minf(minimum_clearance,p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
	check(left >= 10 and right >= 10,"Route has substantial bends in both directions")
	check(peaks >= 3 and ascent > 32,"Route has three rises and meaningful cumulative ascent")
	check(minimum_radius > 25,"Tightest bend stays within the authored child-friendly radius budget")
	check(minimum_clearance > race.map.road_width+8,"Separate road ribbons have clearance")
	var space := race.track.get_world_3d().direct_space_state
	for i in range(0,points.size(),4):
		for lane in [-5.5,0.0,5.5]:
			var at := race.route.pose(race.route.distances[i],lane).origin
			var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*3,at-Vector3.UP*3)
			ray.exclude = [race.car.get_rid()]
			var hit := space.intersect_ray(ray)
			check(not hit.is_empty() and absf(hit.position.y-(at.y-.52))<.16,"Road supports inner/outer lane at sample %d lane %.1f"%[i,lane])
	print("EXPANDED_GEOMETRY ",JSON.stringify({"left_samples":left,"right_samples":right,"peaks":peaks,"ascent":ascent,"min_radius":minimum_radius,"min_clearance":minimum_clearance}))

func run() -> void:
	# Comet without assistance is covered by test_driving; exercise the other combinations here.
	for spec in [[0,true],[1,false],[1,true]]:
		var race := RaceSession.new()
		add_child(race)
		check(race.setup(Content.maps[0],Content.vehicles[spec[0]],QualityProfile.PROFILES.high,spec[1],false,true)==OK,"Expanded race loads")
		RaceAudio.set_volume(0)
		await frames(3)
		if cases.is_empty(): inspect_route(race)
		await frames(190)
		var grounded := 0
		var ticks := 0
		var wall_ticks := 0
		for i in 10500:
			if race.phase == RaceSession.Phase.FINISHED: break
			var index := race.track.nearest_sample(race.car.global_position)
			var direction := race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
			direction.y = 0
			var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
			Input.action_release("steer_left")
			Input.action_release("steer_right")
			Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
			# Boost on the Rover assistance case also exercises crests and tighter bends at speed.
			if spec[0]==1 and spec[1] and i%600==0: DriveInput.key_boost = true
			await frames(1)
			ticks += 1
			if race.car.is_on_floor(): grounded += 1
			# CharacterBody3D also calls car side contacts "walls". Count actual
			# guardrails so this still measures dependence on track boundaries.
			for contact_index in race.car.get_slide_collision_count():
				var hit := race.car.get_slide_collision(contact_index)
				if absf(hit.get_normal().y) < .5 and not hit.get_collider().has_method("contact_velocity"):
					wall_ticks += 1
					break
		DriveInput.clear()
		check(race.phase==RaceSession.Phase.FINISHED and race.progress.completed_laps==2,"Selected car/assist combination completes two laps")
		check(race.rescues==0,"Expanded route requires no rescue")
		check(grounded>ticks*.95,"Expanded route remains grounded")
		check(wall_ticks<ticks*.015,"Expanded route does not rely on riding barriers")
		cases.append({"vehicle":race.car.definition.id,"assist":spec[1],"boost":spec[0]==1 and spec[1],"ticks":ticks,"grounded":grounded,"wall_ticks":wall_ticks,"rescues":race.rescues,"finished":race.phase==RaceSession.Phase.FINISHED})
		print("EXPANDED_DRIVE ",JSON.stringify(cases.back()))
		race.queue_free()
		await frames(4)
	OS.delay_msec(100)
	await frames(3)
	DirAccess.make_dir_recursive_absolute("res://docs/previews/cloud-expanded")
	FileAccess.open("res://docs/previews/cloud-expanded/driving.json",FileAccess.WRITE).store_string(JSON.stringify({"cases":cases,"checks":checks,"failures":failures,"scope":"Scripted steering through actual physics; does not replace child playtesting or mobile performance checks."},"\t"))
	print("CLOUD EXPANSION: %d checks, %d failures"%[checks,failures])
	get_tree().quit(0 if failures==0 else 1)
