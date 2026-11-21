extends Node3D

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	get_window().size = Vector2i(1000, 700)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("dce7eb")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d4e7fa")
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -35, 0)
	sun.light_energy = 0.8
	add_child(sun)
	var car := preload("res://scenes/vehicles/comet.tscn").instantiate()
	add_child(car)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.2
	camera.current = true
	add_child(camera)
	var views := {"front": Vector3(0, 0.25, -8), "side": Vector3(8, 0.25, 0), "rear": Vector3(0, 0.25, 8), "front-quarter": Vector3(5, 3, -7), "rear-quarter": Vector3(5, 3, 7)}
	var directory := "res://docs/previews/art-v04"
	DirAccess.make_dir_recursive_absolute(directory)
	for name in views:
		camera.position = views[name]
		camera.look_at(Vector3(0, 0.25, 0))
		for i in 8: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(directory + "/comet-%s.png" % name)
	print("MODEL: front / side / rear captured from the same GLB")
	get_tree().quit()
