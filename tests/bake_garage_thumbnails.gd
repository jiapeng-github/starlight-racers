extends Node
func _ready() -> void:
	call_deferred("run")
func settle() -> void:
	for i in 10: await get_tree().process_frame
	await RenderingServer.frame_post_draw
func run() -> void:
	get_window().always_on_top = true
	DirAccess.make_dir_recursive_absolute("res://assets/ui/garage")
	for index in Content.vehicles.size():
		var viewport := SubViewport.new()
		viewport.size = Vector2i(420, 260)
		viewport.own_world_3d = true
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.msaa_3d = Viewport.MSAA_4X
		add_child(viewport)
		var world := Node3D.new()
		viewport.add_child(world)
		var car := ArcadeVehicle.new()
		world.add_child(car)
		car.configure(Content.vehicles[index], null)
		car.set_physics_process(false)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.7
		world.add_child(env)
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-45,-45,0)
		light.light_energy = 1.0
		world.add_child(light)
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.position = Vector3(4,2.5,-6)
		camera.look_at(Vector3(0,0.3,0))
		camera.fov = 30
		await settle()
		var image := viewport.get_texture().get_image()
		var used := image.get_used_rect().grow(12).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		image.get_region(used).save_png("res://assets/ui/garage/car-%d.png" % index)
		viewport.queue_free()
		await settle()
	for index in Content.maps.size():
		var viewport := SubViewport.new()
		viewport.size = Vector2i(700, 360)
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.msaa_3d = Viewport.MSAA_2X
		add_child(viewport)
		var race := RaceSession.new()
		viewport.add_child(race)
		race.setup(Content.maps[index], Content.vehicles[0], QualityProfile.PROFILES.high, true)
		race.set_physics_process(false)
		race.camera.set_physics_process(false)
		race.car.hide()
		RaceAudio.set_volume(0)
		var camera := Camera3D.new()
		race.add_child(camera)
		var target: Vector3 = race.track.get_node("Observatory").position + Vector3.UP * 12 if index == 0 else Vector3(0,0,0)
		camera.position = target + Vector3(35,17,-48) if index == 0 else Vector3(110,90,130)
		camera.fov = 43
		camera.look_at(target)
		camera.make_current()
		await settle()
		viewport.get_texture().get_image().save_png("res://assets/ui/garage/map-%d.png" % index)
		viewport.queue_free()
		await settle()
	print("GARAGE THUMBNAILS: rendered from game assets")
	get_tree().quit()
