extends Node

var FOLDER := "res://docs/previews/cloud-refined/after"

func _ready() -> void:
	call_deferred("run")

func settle() -> void:
	for i in 8: await get_tree().process_frame
	RenderingServer.force_draw()

func run() -> void:
	if OS.get_cmdline_user_args().has("--before"): FOLDER = "res://docs/previews/cloud-refined/before"
	get_window().always_on_top = true
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var race := RaceSession.new()
	add_child(race)
	race.setup(Content.maps[0], Content.vehicles[0], QualityProfile.apply(get_viewport(), "high"), true, false, true)
	race.set_physics_process(false)
	race.camera.set_physics_process(false)
	race.car.active = false
	race.car.set_physics_process(false)
	race.phase = RaceSession.Phase.RACING
	RaceAudio.set_volume(0)
	for opponent in race.opponents:
		opponent.set_physics_process(false)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var hud := RaceHUD.new()
	hud.session = race
	canvas.add_child(hud)
	var samples: Array[Dictionary] = []
	for i in race.track.points.size():
		var p: Vector3 = race.track.points[i]
		samples.append({"x":p.x,"y":p.y,"z":p.z,"distance":race.route.distances[i]})
	FileAccess.open(FOLDER+"/route.json",FileAccess.WRITE).store_string(JSON.stringify({"length":race.route.length,"points":samples},"\t"))
	for fraction in [0.03, 0.14, 0.22, 0.36, 0.42, 0.48, 0.55, 0.66, 0.79, 0.91]:
		var distance: float = race.route.length * fraction
		race.car.reset_to(race.route.pose(distance))
		race.camera.snap()
		race.progress.last_gate = int(fraction * 8)
		race.progress.next_gate = (race.progress.last_gate + 1) % 8
		for opponent in race.opponents:
			opponent.distance = distance + (18 if opponent.lane < 0 else 28)
			opponent.transform = race.route.pose(opponent.distance, opponent.lane)
		await settle()
		print("POLISH_RENDER ", fraction, " draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," texture_bytes=",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
		get_viewport().get_texture().get_image().save_png(FOLDER + "/sector-%02d.png" % int(fraction*100))
	race.car.reset_to(race.route.pose(race.route.length*.42))
	race.camera.snap()
	for opponent in race.opponents:
		opponent.transform=race.route.pose(race.route.length*.42+25,opponent.lane)
	for dimensions in [Vector2i(1280,720),Vector2i(1280,960),Vector2i(1600,1200),Vector2i(1600,720),Vector2i(844,390),Vector2i(667,375)]:
		get_window().size=dimensions
		hud.safe_override=Rect2(Vector2(36,0),Vector2(dimensions.x-60,dimensions.y)) if dimensions.y<400 else Rect2()
		await settle()
		hud.relayout()
		await settle()
		get_viewport().get_texture().get_image().save_png(FOLDER+"/screen-%dx%d.png"%[dimensions.x,dimensions.y])
	hud.safe_override=Rect2()
	get_window().size = Vector2i(1280, 720)
	canvas.hide()
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(350, 580, 580)
	camera.look_at(Vector3(-15, -55, 0))
	camera.far = 2000
	camera.fov = 43
	camera.make_current()
	await settle()
	get_viewport().get_texture().get_image().save_png(FOLDER + "/overview.png")
	# Refresh only this map's garage preview using the actual rebuilt circuit.
	var target: Vector3 = race.track.get_node("Observatory").position + Vector3.UP * 12
	camera.position = target + Vector3(50, 42, -75)
	camera.look_at(target + Vector3(0, -8, 8))
	camera.fov = 48
	get_window().size = Vector2i(700, 360)
	await settle()
	if not OS.get_cmdline_user_args().has("--before"):
		get_viewport().get_texture().get_image().save_png("res://assets/ui/garage/map-0.png")
	get_viewport().get_texture().get_image().save_png(FOLDER + "/garage-map.png")
	get_window().size=Vector2i(1280,720)
	camera.position=target+Vector3(55,24,-48)
	camera.look_at(target+Vector3.UP*1.0)
	camera.fov=44
	await settle()
	get_viewport().get_texture().get_image().save_png(FOLDER+"/observatory-detail.png")
	race.queue_free()
	await settle()
	print("CLOUD ROUTE CAPTURE: complete; see ", FOLDER)
	get_tree().quit()
