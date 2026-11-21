extends Node3D

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	get_window().size = Vector2i(1440, 900)
	var world: TrackWorld = load("res://scenes/worlds/cloud_carnival.tscn").instantiate()
	add_child(world)
	world.build(Content.maps[0], QualityProfile.apply(get_viewport(), "high"))
	var camera := Camera3D.new()
	camera.current = true
	camera.fov = 53
	camera.far = 650
	add_child(camera)
	var views := {"observatory-overview": [Vector3(147, 36, 18), Vector3(94, -1, -62)], "observatory-detail": [Vector3(114, 18, -12), Vector3(94, 9, -62)], "bridge-overview": [Vector3(108, 21, 96), Vector3(55, -4, 65)]}
	for view in views:
		camera.position = views[view][0]
		camera.look_at(views[view][1])
		for i in 8: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://docs/previews/art-v04/%s.png" % view)
	print("ENVIRONMENT: three actual Godot views captured")
	get_tree().quit()
