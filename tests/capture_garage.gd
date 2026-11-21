extends Node
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	get_window().always_on_top = true
	DirAccess.make_dir_recursive_absolute("res://docs/previews/garage-concept-v04")
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	app.garage_preview.set_quality("high")
	app.garage_preview.automatic = false
	app.garage_controls.get_child(3).set_pressed_no_signal(false)
	for size in [Vector2i(1280,720), Vector2i(1280,960), Vector2i(1600,720)]:
		get_window().size = size
		for index in 2:
			app._select_garage_vehicle(index)
			for frame in 12: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://docs/previews/garage-concept-v04/car-%d-%dx%d.png" % [index,size.x,size.y])
	get_window().size = Vector2i(1280,720)
	app._select_garage_vehicle(0)
	app.garage_preview.rotate_by(PI * 0.9)
	for frame in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://docs/previews/garage-concept-v04/rotated.png")
	app.settings_overlay.show()
	for frame in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://docs/previews/garage-concept-v04/settings.png")
	app.settings_overlay.hide()
	app.garage_preview.set_quality("high")
	app.garage_preview.reset_view()
	for frame in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://docs/previews/garage-concept-v04/high.png")
	print("GARAGE CAPTURE: complete")
	get_tree().quit()
