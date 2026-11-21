extends Node
## Art regression: inspect actual imported meshes, then compare identical driving
## inputs with and without scenery. Visual captures remain a separate acceptance step.

const OUTPUT := "res://docs/previews/aurora-polish"
const BASELINE := "res://tests/fixtures/aurora-polish-before.json"
var checks := 0
var failures := 0
var report: Dictionary = {}
var parts: Array[Dictionary] = []
var face_cache: Dictionary = {}

func _ready() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int = 1) -> void:
	for unused in count: await get_tree().physics_frame

func aurora() -> MapDefinition:
	for map: MapDefinition in Content.maps:
		if map.id == "aurora_run": return map
	return null

func new_race(config: VehicleDefinition) -> RaceSession:
	var race := RaceSession.new()
	add_child(race)
	check(race.setup(aurora(),config,QualityProfile.PROFILES.high,true,false,false) == OK,"Polished world initializes for "+config.id)
	RaceAudio.set_volume(0)
	# This headless geometry/physics fixture does not exercise audio. Muting still
	# creates asynchronous playback; disable its loop to keep teardown deterministic.
	race.audio.set_physics_process(false)
	return race

func inspect_baseline() -> void:
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASELINE))
	var hashes: Dictionary = {}
	for file: String in baseline.sha256:
		var source := FileAccess.get_file_as_string("res://"+file)
		if file == "content/maps/aurora_run.tres":
			# A longer sky/mountain draw distance is presentation-only. Check all
			# original route and driving fields while allowing that explicit addition.
			var lines := PackedStringArray()
			for line: String in source.split("\n"):
				if not line.begins_with("backdrop_view_distance ="): lines.append(line)
			source = "\n".join(lines)
		var actual := source.sha256_text()
		hashes[file] = {"expected":baseline.sha256[file],"actual":actual,"unchanged":actual == baseline.sha256[file]}
		check(actual == baseline.sha256[file],"Art-only pass preserves gameplay source/config: "+file)
	report.gameplay_source_comparison = hashes

func add_part(mesh: Mesh, pose: Transform3D, label: String) -> void:
	if mesh == null: return
	var key := mesh.get_rid().get_id()
	if not face_cache.has(key): face_cache[key] = mesh.get_faces()
	parts.append({"inverse":pose.affine_inverse(),"faces":face_cache[key],"bounds":mesh.get_aabb().grow(.002),"label":label})

func collect_parts(scenery: Node3D) -> void:
	# Meshes have no collision. Test the same render triangles the player sees,
	# including each transformed MultiMesh instance, instead of trusting metadata.
	parts.clear()
	face_cache.clear()
	for node in scenery.find_children("*","MeshInstance3D",true,false):
		add_part(node.mesh,node.global_transform,str(node.get_path()))
	for node in scenery.find_children("*","MultiMeshInstance3D",true,false):
		if node.multimesh == null: continue
		for i in node.multimesh.instance_count:
			add_part(node.multimesh.mesh,node.global_transform*node.multimesh.get_instance_transform(i),str(node.get_path())+"[%d]"%i)

func segment_blocker(from: Vector3, to: Vector3) -> String:
	for part: Dictionary in parts:
		var a: Vector3 = part.inverse*from
		var b: Vector3 = part.inverse*to
		var bounds: AABB = part.bounds
		if bounds.intersects_segment(a,b) == null: continue
		var faces: PackedVector3Array = part.faces
		for i in range(0,faces.size(),3):
			if Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2]) != null:
				return part.label
	return ""

func inspect_smooth_normals(node: MeshInstance3D) -> Dictionary:
	# Read the committed render mesh: a smooth-group flag alone does not prove
	# smoothing survived UV/colour splits or the final SurfaceTool commit.
	var result := {"vertices":0,"triangles":0,"smooth_triangles":0,"invalid_normals":0,"duplicate_positions":0,"maximum_duplicate_normal_delta":0.0}
	var by_position: Dictionary = {}
	if node == null or node.mesh == null: return result
	for surface in node.mesh.get_surface_count():
		var arrays: Array = node.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		result.vertices += vertices.size()
		if normals.size() != vertices.size():
			result.invalid_normals += vertices.size()
			continue
		for i in vertices.size():
			var normal := normals[i]
			if not normal.is_finite() or absf(normal.length()-1.0) > .02:
				result.invalid_normals += 1
				continue
			var key := vertices[i].snapped(Vector3.ONE*.0001)
			if by_position.has(key):
				result.duplicate_positions += 1
				result.maximum_duplicate_normal_delta = maxf(result.maximum_duplicate_normal_delta,normal.distance_to(by_position[key]))
			else:
				by_position[key] = normal
		var count := indices.size() if not indices.is_empty() else vertices.size()
		for offset in range(0,count,3):
			var a := indices[offset] if not indices.is_empty() else offset
			var b := indices[offset+1] if not indices.is_empty() else offset+1
			var c := indices[offset+2] if not indices.is_empty() else offset+2
			if (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).length_squared()<.00000001: continue
			result.triangles += 1
			if normals[a].distance_squared_to(normals[b])>.00000001 or normals[a].distance_squared_to(normals[c])>.00000001:
				result.smooth_triangles += 1
	result.smooth_triangle_ratio = float(result.smooth_triangles)/maxi(1,result.triangles)
	check(result.vertices>0 and result.invalid_normals==0,"Committed %s mesh has finite unit normals"%node.name)
	check(result.maximum_duplicate_normal_delta<=.02,"Committed %s shares continuous normals at coincident positions"%node.name)
	check(result.triangles>0 and result.smooth_triangle_ratio>=.70,"Committed %s uses interpolated curved shading, rather than per-face normals"%node.name)
	return result

func inspect_cave_mesh_budget(cave: AuroraIceCave) -> Dictionary:
	var meshes: Array[Dictionary] = []
	for node: MeshInstance3D in cave.find_children("*","MeshInstance3D",true,false):
		meshes.append({"mesh":node.mesh,"instances":1,"override":node.material_override,"label":str(node.name)})
	for node: MultiMeshInstance3D in cave.find_children("*","MultiMeshInstance3D",true,false):
		if node.multimesh != null:
			meshes.append({"mesh":node.multimesh.mesh,"instances":node.multimesh.instance_count,"override":node.material_override,"label":str(node.name)})
	var actual_triangles := 0
	var invalid_materials: Array[String] = []
	var checked_shaders: Dictionary = {}
	var comments := RegEx.create_from_string("(?s)/\\*.*?\\*/|//[^\\n]*")
	var transparent_path := RegEx.create_from_string("\\b(ALPHA(?:_[A-Z_]+)?|SCREEN_TEXTURE|DEPTH_TEXTURE|hint_screen_texture|hint_depth_texture)\\b")
	for item: Dictionary in meshes:
		var mesh: Mesh = item.mesh
		if mesh == null: continue
		actual_triangles += int(mesh.get_faces().size()/3)*int(item.instances)
		for surface in mesh.get_surface_count():
			var material: Material = item.override if item.override != null else mesh.surface_get_material(surface)
			if material is ShaderMaterial:
				var shader: Shader = material.shader
				if shader == null:
					invalid_materials.append(item.label+": missing shader")
				elif not checked_shaders.has(shader.get_instance_id()):
					var code := comments.sub(shader.code,"",true)
					var forbidden := transparent_path.search(code)
					checked_shaders[shader.get_instance_id()] = shader.resource_path
					if forbidden != null: invalid_materials.append(shader.resource_path+": "+forbidden.get_string())
			elif material is BaseMaterial3D:
				if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					invalid_materials.append(item.label+": transparent material")
			else:
				invalid_materials.append(item.label+": missing or unsupported material")
	var shadowed_lights := 0
	var local_lights := cave.find_children("*","OmniLight3D",true,false)
	for light: OmniLight3D in local_lights:
		if light.shadow_enabled: shadowed_lights += 1
	check(actual_triangles==int(cave.geometry_summary.get("triangles",-1)),"Glacier triangle metadata matches all real meshes and lantern instances")
	check(actual_triangles>0 and actual_triangles<=24000,"Refined glacier stays within its 24,000-triangle geometry budget")
	check(invalid_materials.is_empty(),"Actual glacier materials remain opaque with no screen/depth refraction path: "+", ".join(invalid_materials))
	check(local_lights.size()==2 and shadowed_lights==0,"Actual glacier keeps two local lights with no shadow maps")
	return {"actual_triangles":actual_triangles,"triangle_budget":24000,"mesh_batches":meshes.size(),"shader_paths":checked_shaders.values(),"material_violations":invalid_materials,"local_lights":local_lights.size(),"shadowed_lights":shadowed_lights}

func inspect_art(race: RaceSession) -> void:
	var scenery := race.track.get_node_or_null("AuroraScenery") as AuroraScenery
	check(scenery != null,"Refined world contains its scenery")
	if scenery == null: return
	var materials: Dictionary = scenery.shared_materials
	check(materials.has("AuroraSharedAtlas") and materials.has("AuroraMountainAtlas"),"Original kit and refined mountains retain separate shared atlases")
	var mountain_batches := 0
	var surfaces := 0
	var mismatches: Array[String] = []
	for node in scenery.find_children("*","MultiMeshInstance3D",true,false):
		# Procedural tunnel lamps have their own materials; this assertion covers
		# imported GLB batches in the scenery's eight asset sectors.
		if not node.get_parent() in scenery.sectors: continue
		var mesh: Mesh = node.multimesh.mesh
		for surface in mesh.get_surface_count():
			var mat := mesh.surface_get_material(surface)
			surfaces += 1
			if mat == null:
				mismatches.append(str(node.get_path())+": absent material")
				continue
			var expected: Material = null
			for name: String in materials:
				if mat.resource_name.begins_with(name): expected = materials[name]
			if expected == null or expected != mat: mismatches.append(str(node.get_path())+": unshared material")
			if mat.resource_name.begins_with("AuroraMountainAtlas"): mountain_batches += 1
	check(mountain_batches >= 3,"Refined mountain geometry is actually instanced in the world")
	check(surfaces > 0 and mismatches.is_empty(),"Imported surfaces share their intended atlas instances: "+", ".join(mismatches))
	var cave: AuroraIceCave
	for node in scenery.get_children():
		if node is AuroraIceCave: cave = node
	check(cave != null,"Refined glacier passage is active")
	if cave:
		var shell := cave.get_node_or_null("ContinuousIceCave") as MeshInstance3D
		check(shell != null and shell.mesh != null and shell.mesh.get_faces().size() > 0,"Continuous cave shell has real render geometry")
		check(cave.geometry_summary.get("transparent_materials",-1) == 0,"Glacier shell does not depend on transparent overdraw")
		check(cave.geometry_summary.get("shadowed_lights",-1) == 0,"Local cave lights do not add shadow maps")
		report.cave = cave.geometry_summary
		report.cave_render_audit = inspect_cave_mesh_budget(cave)
		var snow := cave.get_node_or_null("WindLoadedGlacierSnow") as MeshInstance3D
		check(snow != null and snow.mesh != null,"Glacier snow has its own committed rounded mesh")
		report.cave_normals = {}
		if shell != null: report.cave_normals.shell = inspect_smooth_normals(shell)
		if snow != null: report.cave_normals.snow = inspect_smooth_normals(snow)
	collect_parts(scenery)
	var ray_count := 0
	var blocked: Array[String] = []
	for step in 31:
		var fraction := .445+float(step)*.0045
		var pose := race.route.pose(race.route.length*fraction)
		var road := pose.origin-Vector3.UP*.52
		# At least twelve metres remain visually unobstructed at car height. Vertical
		# probes cover both lane edges, not just the attractive centreline camera.
		for lane: float in [-6.0,0.0,6.0]:
			var from := road+pose.basis.x*lane+Vector3.UP*.15
			var hit := segment_blocker(from,from+Vector3.UP*5.85)
			ray_count += 1
			if not hit.is_empty(): blocked.append("%.4f lane %.1f: %s"%[fraction,lane,hit])
		var crossroad := segment_blocker(road-pose.basis.x*6+Vector3.UP*1.4,road+pose.basis.x*6+Vector3.UP*1.4)
		ray_count += 1
		if not crossroad.is_empty(): blocked.append("%.4f across road: %s"%[fraction,crossroad])
		for config: VehicleDefinition in Content.vehicles:
			race.car.reset_to(pose)
			race.camera.configure(config)
			race.camera.snap()
			var pivot := race.car.global_position+Vector3.UP*.9
			var camera_hit := segment_blocker(pivot,race.camera.global_position)
			ray_count += 1
			if not camera_hit.is_empty(): blocked.append("%.4f %s camera: %s"%[fraction,config.id,camera_hit])
	check(blocked.is_empty(),"Actual glacier/scenery meshes preserve the car corridor and both chase-camera arms: "+", ".join(blocked))
	report.render_geometry_clearance = {"scope":"186 segment probes through actual transformed scenery triangles around the glacier, at three road lanes and both car camera arms. Not an exhaustive mathematical mesh intersection proof.","parts":parts.size(),"unique_meshes":face_cache.size(),"probes":ray_count,"blocked":blocked}
	report.atlases = {"shared_sets":materials.size(),"mountain_surfaces":mountain_batches,"all_surfaces":surfaces,"mismatches":mismatches}

func steer(race: RaceSession) -> void:
	var index := race.track.nearest_sample(race.car.global_position)
	var direction := race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
	direction.y = 0
	var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))

func drive_window(config: VehicleDefinition, decorated: bool) -> Dictionary:
	var race := new_race(config)
	if not decorated:
		var scenery := race.track.get_node("AuroraScenery")
		race.track.remove_child(scenery)
		scenery.free()
	race.set_physics_process(false)
	race.car.set_physics_process(false)
	race.camera.set_physics_process(false)
	var initial := race.route.pose(race.route.length*.46)
	race.car.reset_to(initial)
	race.camera.snap()
	await frames(3)
	race.car.active = true
	var samples: Array[Dictionary] = []
	var grounded := 0
	var wall_ticks := 0
	for tick in 650:
		steer(race)
		if tick == 180: DriveInput.key_boost = true
		# A fixed 60 Hz manual dispatch isolates the comparison from frame scheduling.
		# Movement still calls ArcadeVehicle's real move_and_slide and collision code.
		race.car._physics_process(1.0/60.0)
		race.camera._physics_process(1.0/60.0)
		if race.car.is_on_floor(): grounded += 1
		for contact in race.car.get_slide_collision_count():
			if absf(race.car.get_slide_collision(contact).get_normal().y)<.5: wall_ticks += 1
		if tick%25 == 0 or tick == 649:
			samples.append({"position":race.car.global_position,"camera":race.camera.global_position,"speed":race.car.speed,"boost":race.car.boost_remaining})
		await frames()
	DriveInput.clear()
	var result := {"vehicle":config.id,"decorated":decorated,"ticks":650,"grounded":grounded,"wall_ticks":wall_ticks,"rescued":race.car.rescue_requested,"ending_fraction":float(race.track.nearest_sample(race.car.global_position))/race.track.points.size(),"samples":samples}
	check(not race.car.rescue_requested,"Glacier driving needs no rescue: %s decorated=%s"%[config.id,decorated])
	check(result.ending_fraction>.56,"Actual physics drives through the whole glacier: %s decorated=%s"%[config.id,decorated])
	race.queue_free()
	await frames(3)
	return result

func compare_driving(config: VehicleDefinition) -> void:
	var decorated := await drive_window(config,true)
	var bare := await drive_window(config,false)
	var position_error := 0.0
	var camera_error := 0.0
	var speed_error := 0.0
	var boost_error := 0.0
	for i in decorated.samples.size():
		var a: Dictionary = decorated.samples[i]
		var b: Dictionary = bare.samples[i]
		position_error = maxf(position_error,a.position.distance_to(b.position))
		camera_error = maxf(camera_error,a.camera.distance_to(b.camera))
		speed_error = maxf(speed_error,absf(a.speed-b.speed))
		boost_error = maxf(boost_error,absf(a.boost-b.boost))
	check(position_error<.002 and camera_error<.002 and speed_error<.0001 and boost_error<.0001,"Refined visuals cannot change %s driving, nitro or chase-camera position"%config.id)
	check(decorated.grounded==bare.grounded and decorated.wall_ticks==bare.wall_ticks,"Visual refinement preserves real ground and guardrail contacts for "+config.id)
	report.driving.append({"vehicle":config.id,"ticks_per_case":650,"comparison_samples":decorated.samples.size(),"decorated_end_fraction":decorated.ending_fraction,"bare_end_fraction":bare.ending_fraction,"maximum_position_error_m":position_error,"maximum_camera_error_m":camera_error,"maximum_speed_error_mps":speed_error,"maximum_boost_error_s":boost_error,"grounded_ticks":decorated.grounded,"wall_ticks":decorated.wall_ticks})

func run() -> void:
	SaveStore.storage_path = "res://.godot/test_aurora_polish_profile.json"
	SaveStore.data = SaveStore.defaults()
	if "--baseline-check" in OS.get_cmdline_user_args(): inspect_baseline()
	var race := new_race(Content.vehicles[0])
	race.set_physics_process(false)
	race.car.set_physics_process(false)
	race.camera.set_physics_process(false)
	await frames(3)
	inspect_art(race)
	race.queue_free()
	await frames(3)
	report.driving = []
	for config: VehicleDefinition in Content.vehicles: await compare_driving(config)
	report.checks = checks
	report.failures = failures
	report.scope = "Headless mesh/clearance and paired physical driving regression. Rendering quality, frame rate, and mobile hardware require separate evidence."
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	FileAccess.open(OUTPUT+"/validation-polish.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	if "--baseline-check" in OS.get_cmdline_user_args():
		# The normal all-project runner omits the one-off baseline flag. Preserve
		# this task's source comparison when it later refreshes the regular report.
		FileAccess.open(OUTPUT+"/validation-polish-baseline.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("AURORA POLISH: %d checks, %d failures"%[checks,failures])
	get_tree().quit(0 if failures == 0 else 1)
