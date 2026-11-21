extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func settle(count: int = 8) -> void:
	for i in count:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

func capture(filename: String) -> void:
	var image := get_viewport().get_texture().get_image()
	image.save_png("res://.godot/previews/" + filename)

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://.godot/previews")
	var app: Node = load("res://scenes/app.tscn").instantiate()
	get_tree().root.add_child(app)
	await settle()
	capture("menu-16x9.png")
	await app.start_race()
	if app.session == null:
		push_error("Preview could not create the selected race")
		get_tree().quit(1)
		return
	await settle(200)
	app.session.car.active = false
	capture("race-16x9.png")
	get_window().size = Vector2i(1000, 750)
	await settle()
	capture("race-4x3.png")
	get_window().size = Vector2i(1400, 630)
	await settle()
	capture("race-20x9.png")
	get_window().size = Vector2i(1280, 720)
	app.session.camera.set_physics_process(false)
	var car: ArcadeVehicle = app.session.car
	app.session.camera.global_position = car.global_position + car.global_basis * Vector3(4.2, 2.2, -5.0)
	app.session.camera.look_at(car.global_position + Vector3.UP * 0.3)
	await settle()
	capture("comet-detail.png")
	app.session.camera.snap()
	app.session.camera.set_physics_process(true)
	app.pause_race()
	await settle()
	capture("pause.png")
	print("RENDER: menu, 16:9 / 4:3 / 20:9 race and pause captured")
	get_tree().quit()
