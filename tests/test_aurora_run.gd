extends Node

const FOLDER := "res://docs/previews/aurora-run"
const MAX_TICKS := 15000
var checks := 0
var failures := 0
var geometry: Dictionary = {}
var cases: Array[Dictionary] = []

func _ready() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for unused in count: await get_tree().physics_frame

func map_by_id(id: String) -> MapDefinition:
	for map: MapDefinition in Content.maps:
		if map.id == id: return map
	return null

func route_metrics(points: PackedVector3Array) -> Dictionary:
	var length := 0.0
	var ascent := 0.0
	var min_radius := INF
	var max_grade := 0.0
	var highest := -INF
	var lowest := INF
	var min_segment := INF
	var max_segment := 0.0
	var turn_total := 0.0
	var left := 0
	var right := 0
	var peaks := 0
	var finite := true
	for i in points.size():
		var before := points[i] - points[(i-1+points.size())%points.size()]
		var after := points[(i+1)%points.size()] - points[i]
		var flat := Vector2(after.x,after.z).length()
		var turn := Vector2(before.x,before.z).angle_to(Vector2(after.x,after.z))
		length += after.length()
		ascent += maxf(0,after.y)
		highest = maxf(highest,points[i].y)
		lowest = minf(lowest,points[i].y)
		max_grade = maxf(max_grade,absf(after.y)/maxf(flat,.00001))
		min_radius = minf(min_radius,flat/maxf(absf(turn),.00001))
		min_segment = minf(min_segment,after.length())
		max_segment = maxf(max_segment,after.length())
		turn_total += absf(turn)
		finite = finite and points[i].is_finite() and flat > .001
		if turn > .025: left += 1
		if turn < -.025: right += 1
		if before.y > .001 and after.y <= .001 and points[i].y > 5: peaks += 1
	return {"length":length,"ascent":ascent,"highest":highest,"lowest":lowest,"min_radius":min_radius,"max_grade":max_grade,"min_segment":min_segment,"max_segment":max_segment,"turn_degrees_per_100m":rad_to_deg(turn_total)/length*100,"left_samples":left,"right_samples":right,"peaks":peaks,"finite":finite}

func inspect_route(race: RaceSession) -> void:
	var points := race.track.points
	geometry = route_metrics(points)
	var cloud := map_by_id("cloud_carnival")
	var cloud_metrics := route_metrics(CloudRoute.sample(cloud.route_anchors,192))
	geometry.cloud_comparison = cloud_metrics
	check(not cloud.follow_continuous_slopes,"Cloud Carnival keeps its established slope handling")
	check(race.map.follow_continuous_slopes,"Aurora opts into continuous mountain-slope contact")
	check(geometry.finite and geometry.min_segment > 1,"Aurora route contains finite nonzero segments")
	check(geometry.max_segment/geometry.min_segment < 1.06,"Aurora route samples stay approximately equidistant")
	check(race.route.length >= 1750 and race.route.length <= 1900,"Aurora loop follows the approximately 1.84 km design")
	check(is_equal_approx(race.map.road_width,14),"Aurora retains a continuous 14 metre road")
	check(geometry.min_radius >= 32,"Aurora minimum sampled radius is at least 32 metres")
	check(geometry.max_grade <= .1001,"Aurora maximum grade stays at or below ten percent")
	check(geometry.peaks >= 4,"Aurora has four meaningful rises")
	check(geometry.turn_degrees_per_100m >= 60 and geometry.turn_degrees_per_100m <= 68,"Aurora turning density is 60–68 degrees per 100 metres")
	check(geometry.turn_degrees_per_100m > cloud_metrics.turn_degrees_per_100m,"Aurora increases technical turning density relative to Cloud Carnival")
	check(geometry.left_samples >= 15 and geometry.right_samples >= 15,"Aurora requires sustained steering in both directions")
	check(geometry.ascent >= 60 and geometry.ascent <= 75,"Aurora cumulative climbing stays within the 60–75 metre design")
	check(geometry.highest >= 40 and geometry.highest <= 45,"Aurora highest road surface stays within 40–45 metres")
	var intersections := 0
	var min_clearance := INF
	for i in points.size():
		var a := Vector2(points[i].x,points[i].z)
		var b := Vector2(points[(i+1)%points.size()].x,points[(i+1)%points.size()].z)
		for j in range(i+1,points.size()):
			var delta := mini(j-i,points.size()-(j-i))
			if delta <= 1: continue
			var c := Vector2(points[j].x,points[j].z)
			var d := Vector2(points[(j+1)%points.size()].x,points[(j+1)%points.size()].z)
			if Geometry2D.segment_intersects_segment(a,b,c,d) != null: intersections += 1
			var separation := absf(race.route.distances[j]-race.route.distances[i])
			if minf(separation,race.route.length-separation) < 60: continue
			min_clearance = minf(min_clearance,a.distance_to(Geometry2D.get_closest_point_to_segment(a,c,d)))
	geometry.intersections = intersections
	geometry.min_nonadjacent_clearance = min_clearance
	check(intersections == 0,"Aurora road centreline never crosses itself")
	check(min_clearance > race.map.road_width+8,"Nonadjacent snow-road ribbons have scenery clearance")
	var space := race.track.get_world_3d().direct_space_state
	var lane_edge := race.map.road_width*.5-1.0
	for i in range(0,points.size(),4):
		for lane: float in [-lane_edge,0.0,lane_edge]:
			var at := race.route.pose(race.route.distances[i],lane).origin
			var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*3,at-Vector3.UP*3,1)
			var hit := space.intersect_ray(ray)
			check(not hit.is_empty() and absf(hit.position.y-(at.y-.52)) < .2,"Aurora road supports sample %d lane %.1f"%[i,lane])
	check(race.track.has_method("sector_name"),"Aurora provides location names to the existing HUD")
	if race.track.has_method("sector_name"):
		for i in range(0,points.size(),8): check(not str(race.track.sector_name(points[i])).is_empty(),"Aurora sector has a readable name at sample %d"%i)
	var samples: Array[Dictionary] = []
	for i in points.size(): samples.append({"x":points[i].x,"y":points[i].y,"z":points[i].z,"distance":race.route.distances[i]})
	geometry.points = samples
	print("AURORA GEOMETRY ",JSON.stringify(geometry.merged({"points":[]},true)))

func inspect_scenery(race: RaceSession) -> void:
	var scenery := race.track.get_node_or_null("AuroraScenery") as AuroraScenery
	check(scenery != null,"Aurora world instantiates its scenery kit")
	if scenery == null: return
	check(scenery.loaded_assets >= 17,"Aurora runtime loads the active original kit and refined mountain assets")
	check(not scenery.roadside_clearances.is_empty(),"Aurora scenery records actual roadside placements")
	var nearest := INF
	for clearance: float in scenery.roadside_clearances: nearest = minf(nearest,clearance)
	check(nearest >= 1.5,"All placed Aurora props keep at least 1.5 metres beyond their road-clearance radius")
	check(scenery.shared_atlas != null,"Aurora runtime has a shared atlas material")
	check(scenery.shared_materials.has("AuroraSharedAtlas") and scenery.shared_materials.has("AuroraMountainAtlas"),"Aurora retains separate shared material families for props and mountains")
	var batches := 0
	var material_surfaces := 0
	var invalid_bindings: Array[String] = []
	for node in scenery.find_children("*","MultiMeshInstance3D",true,false):
		if not node.get_parent() in scenery.sectors: continue
		var batch := node as MultiMeshInstance3D
		batches += 1
		if batch.multimesh == null or batch.multimesh.mesh == null:
			invalid_bindings.append(str(batch.get_path())+": missing mesh")
			continue
		if batch.material_override != null and batch.material_override not in scenery.shared_materials.values():
			invalid_bindings.append(str(batch.get_path())+": unexpected material override")
		for surface in batch.multimesh.mesh.get_surface_count():
			material_surfaces += 1
			var material := batch.multimesh.mesh.surface_get_material(surface)
			if material == null or material != scenery.shared_materials.get(material.resource_name):
				invalid_bindings.append(str(batch.get_path())+": atlas instance differs")
	check(batches > 0 and material_surfaces > 0,"Aurora creates actual GLB MultiMesh batches")
	check(invalid_bindings.is_empty(),"Aurora GLB batches share the exact atlas instance for each material family: "+", ".join(invalid_bindings))
	var cave := scenery.get_node_or_null("SculptedIceCave/ContinuousIceCave") as MeshInstance3D
	check(cave != null and cave.mesh != null and cave.mesh.get_surface_count() > 0,"Aurora contains the continuous ice-cave interior mesh")
	geometry.scenery = {"loaded_assets":scenery.loaded_assets,"minimum_roadside_clearance":nearest,"placements":scenery.roadside_clearances.size(),"multimesh_batches":batches,"material_surfaces":material_surfaces,"shared_atlas_families":scenery.shared_materials.size(),"all_batches_share_family_atlas":invalid_bindings.is_empty(),"continuous_ice_cave":cave != null}
	print("AURORA SCENERY ",JSON.stringify(geometry.scenery))

func inspect_gates_and_rescue(race: RaceSession) -> void:
	race.set_physics_process(false)
	race.phase = RaceSession.Phase.RACING
	check(race.track.gates.size() >= 10 and race.track.gates.size() <= 12,"Aurora uses 10–12 ordered checkpoints")
	var count := race.track.gates.size()
	var progress := RaceProgress.new(count,2)
	check(not progress.cross_gate(2,true) and progress.next_gate == 1,"Skipping an Aurora checkpoint cannot advance the race")
	for gate in count:
		var pose := race.track.gates[gate]
		var forward := -pose.basis.z
		check(race.track.crossed_gate(pose.origin-forward*2,pose.origin+forward*2,gate),"Aurora gate accepts a forward crossing %d"%gate)
		check(not race.track.crossed_gate(pose.origin+forward*2,pose.origin-forward*2,gate),"Aurora gate rejects reverse crossing %d"%gate)
		var outside := pose.basis.x*(race.map.road_width*.5+1)
		check(not race.track.crossed_gate(pose.origin+outside-forward*2,pose.origin+outside+forward*2,gate),"Aurora gate rejects an off-road crossing %d"%gate)
		race.progress.last_gate = gate
		race.progress.next_gate = (gate+1)%count
		race.car.global_position += Vector3.UP*25
		var expected := race.track.spawn_at(gate)
		var prior_rescues := race.rescues
		race.rescue(true)
		check(race.rescues == prior_rescues+1 and race.car.global_position.distance_to(expected.origin) < .001,"Rescue uses the last validated Aurora checkpoint %d"%gate)
		check(race.progress.last_gate == gate and race.progress.next_gate == (gate+1)%count,"Rescue does not award unvisited Aurora checkpoints %d"%gate)
		race.car.active = true
		for tick in 45:
			steer(race)
			await frames(1)
		check(race.car.is_on_floor(),"Aurora rescue settles on the road at checkpoint %d"%gate)
		check(not race.car.rescue_requested,"Aurora rescue does not immediately request another rescue %d"%gate)
		check(absf(race.car.global_basis.y.dot(Vector3.UP)-1) < .001,"Aurora rescue collision body stays upright %d"%gate)
	DriveInput.clear()
	# Real airborne states remain ballistic: the snow-road seam aid must not pull a
	# spawned/falling car straight down onto a nearby road or stop an off-road fall.
	var airborne_pose := race.track.spawn_at(0)
	airborne_pose.origin += Vector3.UP*3
	race.car.reset_to(airborne_pose)
	race.car.active = true
	var start_height := race.car.global_position.y
	await frames(3)
	check(not race.car.is_on_floor() and race.car.global_position.y > start_height-.25,"A genuinely airborne car above the road is not magnetized to the surface")
	check(race.car.velocity.y < 0,"A genuinely airborne car retains downward gravity")
	var offroad := Transform3D(Basis.IDENTITY,Vector3(3000,15,3000))
	race.car.reset_to(offroad)
	race.car.active = true
	await frames(12)
	check(not race.car.is_on_floor() and race.car.global_position.y < offroad.origin.y-.1,"A car outside the roadway falls normally instead of snapping to a remote road")
	check(race.car.global_position.x > 2990 and race.car.global_position.z > 2990,"Slope assistance cannot teleport an off-road car onto the course")
	race.car.active = false

func steer(race: RaceSession) -> void:
	# Inputs drive the real ArcadeVehicle; this fixture never advances player progress or position.
	var index := race.track.nearest_sample(race.car.global_position)
	var direction := race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
	direction.y = 0
	var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))

func drive_case(config: VehicleDefinition, assist: bool, boost: bool) -> void:
	var race := RaceSession.new()
	add_child(race)
	var label := "%s assist=%s boost=%s"%[config.id,assist,boost]
	var error := race.setup(map_by_id("aurora_run"),config,QualityProfile.PROFILES.high,assist,false,true)
	check(error == OK,"Aurora race loads "+label)
	if error != OK:
		race.queue_free()
		await frames(3)
		return
	RaceAudio.set_volume(0)
	while race.phase == RaceSession.Phase.COUNTDOWN: await frames(1)
	var ticks := 0
	var grounded := 0
	var wall_ticks := 0
	var car_ticks := 0
	var boost_ticks := 0
	var max_speed := 0.0
	var airborne_run := 0
	var longest_airborne := 0
	var airborne_start := 0.0
	var max_airborne_gap := 0.0
	var airborne_by_sector: Dictionary = {}
	var airborne_spans: Array[Dictionary] = []
	var consecutive_wall := 0
	var longest_wall := 0
	var min_camera_ratio := 1.0
	var min_pitch := 0.0
	var max_pitch := 0.0
	var previous_partners: Array[float] = []
	for partner in race.opponents: previous_partners.append(partner.distance)
	var continuous := true
	var bounded := true
	var trace: Array[Dictionary] = []
	for tick in MAX_TICKS:
		if race.phase == RaceSession.Phase.FINISHED: break
		steer(race)
		if boost and tick%600 == 240: DriveInput.key_boost = true
		await frames(1)
		ticks += 1
		if race.car.is_on_floor():
			grounded += 1
			if airborne_run > 0: airborne_spans.append({"fraction":airborne_start,"frames":airborne_run})
			airborne_run = 0
		else:
			if airborne_run == 0: airborne_start = float(race.track.nearest_sample(race.car.global_position))/race.track.points.size()
			airborne_run += 1
			longest_airborne = maxi(longest_airborne,airborne_run)
			var sector := str(race.track.sector_name(race.car.global_position)) if race.track.has_method("sector_name") else "unknown"
			airborne_by_sector[sector] = int(airborne_by_sector.get(sector,0))+1
			var probe := PhysicsRayQueryParameters3D.create(race.car.global_position+Vector3.UP*.2,race.car.global_position-Vector3.UP*3,1)
			var floor_hit := race.get_world_3d().direct_space_state.intersect_ray(probe)
			if not floor_hit.is_empty(): max_airborne_gap = maxf(max_airborne_gap,race.car.global_position.y-floor_hit.position.y-config.collision_size.y*.5)
		if race.car.boost_remaining > 0: boost_ticks += 1
		max_speed = maxf(max_speed,race.car.speed)
		var touched_wall := false
		var touched_car := false
		for contact in race.car.get_slide_collision_count():
			var hit := race.car.get_slide_collision(contact)
			if hit.get_collider().has_method("contact_velocity"): touched_car = true
			elif absf(hit.get_normal().y) < .5: touched_wall = true
		if touched_wall: wall_ticks += 1
		if touched_car: car_ticks += 1
		consecutive_wall = consecutive_wall+1 if touched_wall else 0
		longest_wall = maxi(longest_wall,consecutive_wall)
		min_pitch = minf(min_pitch,race.car.visual.rotation.x)
		max_pitch = maxf(max_pitch,race.car.visual.rotation.x)
		if tick > 30:
			min_camera_ratio = minf(min_camera_ratio,race.camera.global_position.distance_to(race.car.global_position)/race.camera.desired_offset().length())
		for i in race.opponents.size():
			var partner := race.opponents[i]
			var step := partner.distance-previous_partners[i]
			continuous = continuous and step >= -.001 and step < 1.0
			bounded = bounded and partner.pace_multiplier >= .879 and partner.pace_multiplier <= 1.061
			previous_partners[i] = partner.distance
		if tick%600 == 0:
			trace.append({"seconds":race.elapsed,"player_distance":race.route.player_distance(race.progress,race.car.global_position),"place":race.placement(),"speed_kmh":race.car.speed*3.6,"wall_frames":wall_ticks,"car_frames":car_ticks})
	DriveInput.clear()
	check(race.phase == RaceSession.Phase.FINISHED and race.progress.completed_laps == 2,"Aurora real physics finishes both laps "+label)
	check(race.rescues == 0,"Aurora full race requires no rescue "+label)
	check(boost_ticks > 0 if boost else boost_ticks == 0,"Aurora race exercises its declared nitro setting "+label)
	check(grounded >= ticks*.985,"Aurora full race stays grounded for at least 98.5 percent "+label)
	check(wall_ticks < ticks*.015,"Aurora full race does not rely on riding barriers "+label)
	check(longest_wall < 60,"Aurora has no sustained one-second barrier lock "+label)
	check(min_pitch < -.025 and max_pitch > .025,"Aurora car visually follows both slope directions "+label)
	check(min_camera_ratio > .7,"Aurora camera avoids severe persistent framing contraction "+label)
	check(continuous and bounded,"Aurora partners remain continuous with bounded pacing "+label)
	check(race.final_place >= 1 and race.final_place <= race.opponents.size()+1,"Aurora placement is within the actual field size "+label)
	var expected_place := 1
	for partner in race.opponents:
		if partner.finish_time >= 0 and partner.finish_time < race.elapsed-.000001: expected_place += 1
	check(race.final_place == expected_place,"Aurora placement reflects actual finish order "+label)
	var result := {"vehicle":config.id,"assist":assist,"boost":boost,"boost_ticks":boost_ticks,"max_speed_kmh":max_speed*3.6,"finished":race.phase == RaceSession.Phase.FINISHED,"seconds":race.elapsed,"laps":race.progress.completed_laps,"place":race.final_place,"racers":race.opponents.size()+1,"ticks":ticks,"grounded":grounded,"longest_airborne_ticks":longest_airborne,"max_airborne_gap":max_airborne_gap,"airborne_by_sector":airborne_by_sector,"airborne_spans":airborne_spans,"wall_ticks":wall_ticks,"car_ticks":car_ticks,"longest_wall_ticks":longest_wall,"rescues":race.rescues,"camera_min_ratio":min_camera_ratio,"pitch_min":min_pitch,"pitch_max":max_pitch,"partners_continuous":continuous,"pace_bounded":bounded,"trace":trace}
	cases.append(result)
	print("AURORA DRIVE ",JSON.stringify(result.merged({"trace":[],"airborne_spans":[]},true)))
	race.queue_free()
	await frames(4)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	SaveStore.storage_path = "res://.godot/test_aurora_profile.json"
	SaveStore.data = SaveStore.defaults()
	var map := map_by_id("aurora_run")
	check(map != null and not map.world_scene_path.is_empty() and map.route_anchors.size() >= 4,"Aurora has a dedicated authored world")
	if map == null or map.world_scene_path.is_empty():
		print("AURORA RUN: %d checks, %d failures"%[checks,failures])
		get_tree().quit(1)
		return
	var fixture := RaceSession.new()
	add_child(fixture)
	var error := fixture.setup(map,Content.vehicles[0],QualityProfile.PROFILES.high,false,false,false)
	check(error == OK,"Aurora geometry fixture loads")
	if error != OK:
		fixture.queue_free()
		await frames(3)
		print("AURORA RUN: %d checks, %d failures"%[checks,failures])
		get_tree().quit(1)
		return
	RaceAudio.set_volume(0)
	await frames(3)
	inspect_route(fixture)
	inspect_scenery(fixture)
	await inspect_gates_and_rescue(fixture)
	fixture.queue_free()
	await frames(4)
	var options := OS.get_cmdline_user_args()
	for config: VehicleDefinition in Content.vehicles:
		if "--comet-only" in options and config.id != "comet": continue
		if "--rover-only" in options and config.id != "rover": continue
		for assist: bool in [false,true]:
			if "--assist-only" in options and not assist: continue
			if "--manual-only" in options and assist: continue
			for boost: bool in [false,true]:
				if "--boost-only" in options and not boost: continue
				if "--normal-only" in options and boost: continue
				await drive_case(config,assist,boost)
	var report_name := "validation.json" if cases.size() == Content.vehicles.size()*4 else "validation-diagnostic.json"
	FileAccess.open(FOLDER+"/"+report_name,FileAccess.WRITE).store_string(JSON.stringify({"scope":"Real ArcadeVehicle physics with deterministic test steering. Geometry fixtures and rescue checks are separate from the untouched full-race runs. No claim of child playtesting or mobile device performance.","complete_matrix":cases.size() == Content.vehicles.size()*4,"map_revision":map.content_revision,"checks":checks,"failures":failures,"geometry":geometry,"cases":cases},"\t"))
	print("AURORA RUN: %d checks, %d failures"%[checks,failures])
	OS.delay_msec(100)
	get_tree().quit(0 if failures == 0 else 1)
