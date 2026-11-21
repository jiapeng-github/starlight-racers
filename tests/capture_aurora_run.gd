extends Node

const FOLDER := "res://docs/previews/aurora-run"
const Results := preload("res://src/ui/race_results.gd")
var output_folder := FOLDER
var video_start := .24
var video_end := .44
var images: Array[Dictionary] = []
var races: Array[Dictionary] = []
var videos: Array[Dictionary] = []
var failures := 0

func _ready() -> void: call_deferred("run")

func map_config() -> MapDefinition:
	for map: MapDefinition in Content.maps:
		if map.id == "aurora_run": return map
	return null

func settle() -> void:
	for unused in 6: await get_tree().process_frame
	RenderingServer.force_draw()

func screenshot(file: String, metadata: Dictionary = {}) -> void:
	RenderingServer.force_draw()
	var error := get_viewport().get_texture().get_image().save_png(output_folder+"/"+file)
	var entry := metadata.duplicate(true)
	entry.file = file
	entry.image_error = error
	entry.resolution = [get_window().size.x,get_window().size.y]
	images.append(entry)
	if error != OK:
		failures += 1
		push_error("Unable to save Aurora capture "+file)
	print("AURORA CAPTURE ",file," ",entry.get("source",""))

func layer_for(race: RaceSession) -> CanvasLayer:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := RaceHUD.new()
	hud.name = "HUD"
	hud.session = race
	layer.add_child(hud)
	return layer

func resize_hud(hud: RaceHUD, size: Vector2i) -> void:
	get_window().size = size
	hud.safe_override = Rect2(Vector2(36,0),Vector2(size.x-72,size.y)) if size.y < 400 else Rect2()
	hud.relayout()

func freeze_static_sky(race: RaceSession) -> bool:
	# Explicit shader time keeps visual comparisons reproducible without changing
	# physics clocks, countdowns, or the elapsed time in genuine driving captures.
	for node in race.track.find_children("*","WorldEnvironment",true,false):
		if node.environment == null or node.environment.sky == null: continue
		var material: Material = node.environment.sky.sky_material
		if not material is ShaderMaterial or material.shader == null: continue
		for uniform: Dictionary in material.shader.get_shader_uniform_list():
			if uniform.name == "preview_time":
				material.set_shader_parameter("preview_time",12.0)
				return true
	return false

func static_views(config: VehicleDefinition, entrance_only: bool = false) -> void:
	var race := RaceSession.new()
	add_child(race)
	if race.setup(map_config(),config,QualityProfile.apply(get_viewport(),"high"),true,false,true) != OK:
		failures += 1
		race.queue_free()
		return
	RaceAudio.set_volume(0)
	race.set_physics_process(false)
	race.camera.set_physics_process(false)
	race.car.set_physics_process(false)
	race.car.active = false
	race.phase = RaceSession.Phase.RACING
	var layer := layer_for(race)
	var hud := layer.get_node("HUD") as RaceHUD
	resize_hud(hud,Vector2i(1280,720))
	var sky_frozen := freeze_static_sky(race)
	var polish := "--polish-views" in OS.get_cmdline_user_args()
	var fractions := [.26,.38,.46,.485,.50,.53,.62,.70] if polish else [.03,.14,.26,.38,.50,.62,.74,.86,.95]
	if entrance_only: fractions = [.485]
	for fraction: float in fractions:
		var distance := race.route.length*fraction
		race.car.reset_to(race.route.pose(distance))
		race.camera.snap()
		for index in race.opponents.size():
			var partner := race.opponents[index]
			partner.distance = distance+18.0+8.0*floori(index/2.0)
			partner.transform = race.route.pose(partner.distance,partner.home_lane)
		await settle()
		var metadata := {"source":"Static actual-world composition: positioned cars, zero elapsed time and speed; not evidence of driving.","fraction":fraction,"vehicle":config.id,"sky_preview_seconds":12.0 if sky_frozen else -1.0,"sector":race.track.sector_name(race.car.global_position) if race.track.has_method("sector_name") else ""}
		if entrance_only:
			screenshot("static-cave-entry-%s.png"%config.id,metadata)
		else:
			screenshot("static-sector-%02d.png"%int(fraction*100),metadata)
			if polish and is_equal_approx(fraction,.485): screenshot("static-cave-entry-%s.png"%config.id,metadata)
	if entrance_only:
		layer.queue_free()
		race.queue_free()
		await settle()
		return
	layer.hide()
	var minimum := Vector3(INF,INF,INF)
	var maximum := Vector3(-INF,-INF,-INF)
	var samples: Array[Dictionary] = []
	for i in race.track.points.size():
		var point := race.track.points[i]
		minimum = minimum.min(point)
		maximum = maximum.max(point)
		samples.append({"x":point.x,"y":point.y,"z":point.z,"distance":race.route.distances[i]})
	var center := (minimum+maximum)*.5
	var span := maxf(maximum.x-minimum.x,maximum.z-minimum.z)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = center+Vector3(span*.60,span*1.18,span*.95)
	camera.look_at(center)
	camera.far = 2500
	camera.fov = 45
	camera.make_current()
	await settle()
	screenshot("overview.png",{"source":"Actual-world overview camera; static inspection, not player camera."})
	FileAccess.open(output_folder+"/route.json",FileAccess.WRITE).store_string(JSON.stringify({"map_revision":race.map.content_revision,"length":race.route.length,"points":samples},"\t"))
	# A dedicated map card capture is exported for review; asset replacement stays explicit.
	var view := race.route.pose(race.route.length*.49)
	camera.position = view.origin-view.basis.x*24+Vector3.UP*22+view.basis.z*80
	camera.look_at(view.origin+Vector3.UP*18-view.basis.z*28)
	camera.fov = 60
	get_window().size = Vector2i(700,360)
	await settle()
	screenshot("garage-map.png",{"source":"Actual-world scenery preview for the garage map card."})
	camera.queue_free()
	layer.queue_free()
	race.queue_free()
	await settle()

func steer(race: RaceSession) -> void:
	var index := race.track.nearest_sample(race.car.global_position)
	var direction := race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
	direction.y = 0
	var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))

func driving_views(config: VehicleDefinition) -> void:
	var options := OS.get_cmdline_user_args()
	var video_only := "--video-only" in options
	var record_video := video_only or "--video" in options
	var video_folder := "res://builds/aurora-video/"+config.id if output_folder == FOLDER else output_folder+"/video-frames/"+config.id
	if record_video:
		DirAccess.make_dir_recursive_absolute(video_folder)
		# Hundreds of review frames are encoder inputs, not game textures.
		FileAccess.open(video_folder+"/.gdignore",FileAccess.WRITE).store_string("")
	var video_frames: Array[Dictionary] = []
	var last_video_frame := -100
	var video_started := false
	var video_completed := false
	var race := RaceSession.new()
	add_child(race)
	if race.setup(map_config(),config,QualityProfile.apply(get_viewport(),"high"),true,false,true) != OK:
		failures += 1
		race.queue_free()
		return
	RaceAudio.set_volume(0)
	var layer := layer_for(race)
	var hud := layer.get_node("HUD") as RaceHUD
	resize_hud(hud,Vector2i(1280,720))
	while race.phase == RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
	var tablet_fraction := .46 if record_video else .35
	if record_video and tablet_fraction>=video_start and tablet_fraction<video_end:
		# Put the 4:3 approach shot before this review's recording window when there
		# is room after the early phone capture. Otherwise it will wait until after.
		tablet_fraction = video_start-.02 if video_start>.23 else video_end+.005
	var plan := [
		{"fraction":.05,"size":Vector2i(1280,720)},
		{"fraction":.19,"size":Vector2i(844,390)},
		{"fraction":tablet_fraction,"size":Vector2i(1280,960)},
		{"fraction":.51,"size":Vector2i(667,375)},
		{"fraction":.70,"size":Vector2i(1600,720)},
		{"fraction":.87,"size":Vector2i(1600,1200)},
	]
	var next_capture := 0
	var ticks := 0
	var grounded := 0
	var wall_ticks := 0
	var car_ticks := 0
	var trace: Array[Dictionary] = []
	for tick in 15000:
		if race.phase == RaceSession.Phase.FINISHED: break
		steer(race)
		if tick%600 == 240: DriveInput.key_boost = true
		await get_tree().physics_frame
		ticks += 1
		if race.car.is_on_floor(): grounded += 1
		var wall := false
		var car := false
		for contact in race.car.get_slide_collision_count():
			var hit := race.car.get_slide_collision(contact)
			if hit.get_collider().has_method("contact_velocity"): car = true
			elif absf(hit.get_normal().y) < .5: wall = true
		if wall: wall_ticks += 1
		if car: car_ticks += 1
		var distance := race.route.player_distance(race.progress,race.car.global_position)
		if tick%600 == 0:
			trace.append({"tick":tick,"seconds":race.elapsed,"distance":distance,"speed_kmh":race.car.speed*3.6,"place":race.placement(),"rescues":race.rescues})
		var inside_video := record_video and distance >= race.route.length*video_start and distance < race.route.length*video_end
		if inside_video:
			if not video_started:
				resize_hud(hud,Vector2i(1280,720))
				await get_tree().process_frame
				video_started = true
			var physics_frame := Engine.get_physics_frames()
			if physics_frame-last_video_frame >= 6:
				RenderingServer.force_draw()
				var file := video_folder+"/frame-%04d.png"%video_frames.size()
				var error := get_viewport().get_texture().get_image().save_png(file)
				if error != OK:
					failures += 1
					push_error("Could not save Aurora video frame "+file)
				video_frames.append({"file":ProjectSettings.globalize_path(file),"physics_frame":physics_frame,"seconds":race.elapsed,"fraction":race.route.player_distance(race.progress,race.car.global_position)/race.route.length,"speed_kmh":race.car.speed*3.6,"place":race.placement(),"image_error":error})
				last_video_frame = physics_frame
		if record_video and distance >= race.route.length*video_end:
			video_completed = video_started and not video_frames.is_empty()
			if video_only: break
		# Never change viewport size inside a video window: every encoded source
		# frame must remain 1280x720. Deferred stills report their actual location.
		if not video_only and not inside_video and next_capture < plan.size() and distance >= race.route.length*float(plan[next_capture].fraction):
			var target: Vector2i = plan[next_capture].size
			resize_hud(hud,target)
			# Resize settles while the real race keeps moving under the same steering input.
			for unused in 6:
				steer(race)
				await get_tree().physics_frame
			await get_tree().process_frame
			screenshot("drive-%s-%dx%d-%02d.png"%[config.id,target.x,target.y,int(float(plan[next_capture].fraction)*100)],{"source":"Continuous real race from its starting grid, driven with scripted steering; no player teleport, lap edits, or compositing.","vehicle":config.id,"seconds":race.elapsed,"laps":race.progress.completed_laps,"requested_fraction":float(plan[next_capture].fraction),"actual_fraction":race.route.player_distance(race.progress,race.car.global_position)/race.route.length,"speed_kmh":race.car.speed*3.6,"place":race.placement(),"rescues":race.rescues,"camera_distance":race.camera.global_position.distance_to(race.car.global_position),"position":[race.car.global_position.x,race.car.global_position.y,race.car.global_position.z]})
			next_capture += 1
	DriveInput.clear()
	var finished := race.phase == RaceSession.Phase.FINISHED and race.progress.completed_laps == race.map.laps
	var report := {"vehicle":config.id,"scope":"Real driving from the starting grid to %.1f percent of lap one; intentionally ends at the video-window boundary."%(video_end*100) if video_only else "Complete real two-lap race from the starting grid.","assist":true,"boost":true,"finished":finished,"seconds":race.elapsed,"laps":race.progress.completed_laps,"place":race.placement(),"rescues":race.rescues,"sampled_ticks":ticks,"grounded_ticks":grounded,"wall_ticks":wall_ticks,"car_ticks":car_ticks,"trace":trace}
	races.append(report)
	print("AURORA CAPTURE RACE ",JSON.stringify(report.merged({"trace":[]},true)))
	if record_video:
		var video := {"vehicle":config.id,"source":"Actual continuous physics driving from the starting grid. Only the first-lap %.1f–%.1f percent distance window is recorded. Native viewport frames with no compositing; silent capture."%[video_start*100,video_end*100],"start_fraction":video_start,"end_fraction":video_end,"resolution":[1280,720],"fps":10,"physics_hz":60,"completed_window":video_completed,"frame_count":video_frames.size(),"frames":video_frames,"rescues":race.rescues}
		videos.append(video)
		FileAccess.open(video_folder+"/manifest.json",FileAccess.WRITE).store_string(JSON.stringify(video,"\t"))
		if not video_completed:
			failures += 1
			push_error("Aurora video window did not complete for "+config.id)
		print("AURORA VIDEO: %s frames=%d completed=%s"%[config.id,video_frames.size(),video_completed])
	if finished:
		var key := race.record_key()
		var previous_best := float(SaveStore.data.records.get(key,INF))
		var new_record := SaveStore.save_record(key,race.elapsed)
		var results := Results.new()
		results.summary = {"seconds":race.elapsed,"best":float(SaveStore.data.records.get(key,race.elapsed)),"previous_best":previous_best,"new_record":new_record,"save_failed":new_record and SaveStore.last_error != OK,"rescues":race.rescues,"friendly":race.friendly,"place":race.placement(),"racers":race.opponents.size()+1,"map":race.map.display_name,"vehicle":config.display_name,"vehicle_id":config.id}
		hud.hide()
		get_window().size = Vector2i(1280,720)
		layer.add_child(results)
		results.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await settle()
		screenshot("finish-%s-1280x720.png"%config.id,{"source":"Actual completed two-lap race and its genuine time/rank, stored in an isolated capture profile.","vehicle":config.id,"seconds":race.elapsed,"place":race.placement(),"rescues":race.rescues,"saved":SaveStore.last_error == OK})
	elif not video_only:
		failures += 1
		push_error("Aurora capture did not finish an actual race for "+config.id)
	layer.queue_free()
	race.queue_free()
	await settle()

func run() -> void:
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = Vector2i(1280,720)
	var options := OS.get_cmdline_user_args()
	for option in options:
		if option.begins_with("--output="): output_folder = option.trim_prefix("--output=").trim_suffix("/")
		if option.begins_with("--video-start=") or option.begins_with("--video-end="):
			var value := option.get_slice("=",1)
			if not value.is_valid_float():
				push_error("Invalid video window fraction: "+option)
				get_tree().quit(1)
				return
			if option.begins_with("--video-start="): video_start = float(value)
			else: video_end = float(value)
	if not is_finite(video_start) or not is_finite(video_end) or video_start<0 or video_start>=video_end or video_end>1:
		push_error("Video window must satisfy 0 <= start < end <= 1")
		get_tree().quit(1)
		return
	if not output_folder.begins_with("res://") and not output_folder.is_absolute_path():
		push_error("Aurora capture output must be a res:// path or an absolute path")
		get_tree().quit(1)
		return
	var directory_error := DirAccess.make_dir_recursive_absolute(output_folder)
	if directory_error != OK:
		push_error("Cannot create Aurora capture output: "+output_folder)
		get_tree().quit(1)
		return
	SaveStore.storage_path = "res://.godot/capture_aurora_profile.json"
	SaveStore.data = SaveStore.defaults()
	if not "--driving-only" in options and not "--video-only" in options:
		await static_views(Content.vehicles[0])
		if "--polish-views" in options:
			for config: VehicleDefinition in Content.vehicles:
				if config.id != Content.vehicles[0].id: await static_views(config,true)
	if not "--static-only" in options:
		for config: VehicleDefinition in Content.vehicles:
			if "--comet-only" in options and config.id != "comet": continue
			if "--rover-only" in options and config.id != "rover": continue
			await driving_views(config)
	var suffix := "-static" if "--static-only" in options else "-comet" if "--comet-only" in options else "-rover" if "--rover-only" in options else ""
	if "--video-only" in options: suffix += "-video"
	FileAccess.open(output_folder+"/capture-manifest"+suffix+".json",FileAccess.WRITE).store_string(JSON.stringify({"quality":"high","physics_hz":60,"engine":Engine.get_version_info().string,"scope":"Desktop Godot viewport renders. Static composition, complete races and partial video windows are distinguished in their metadata. Mobile aspect ratios are desktop simulations, not mobile device performance measurements.","failures":failures,"images":images,"races":races,"videos":videos},"\t"))
	print("AURORA RUN CAPTURE: %d images, %d race records, %d videos, %d failures"%[images.size(),races.size(),videos.size(),failures])
	OS.delay_msec(100)
	get_tree().quit(0 if failures == 0 else 1)
