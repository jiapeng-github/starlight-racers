extends Node
func _ready() -> void: call_deferred("run")
func run() -> void:
	var output := "res://assets/ui/garage"
	var prefix := "car-v2-"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="): output = "res://"+arg.trim_prefix("--output-dir=")
		if arg.begins_with("--prefix="): prefix = arg.trim_prefix("--prefix=")
	DirAccess.make_dir_recursive_absolute(output)
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = Vector2i(1024,768)
	var preview := WorkshopPreview.new()
	add_child(preview)
	preview.size = Vector2(1024,768)
	preview.automatic = false
	preview.platform.hide()
	preview.background_image.hide()
	for node in preview.pivot.get_parent().get_children():
		if node is GeometryInstance3D: node.hide()
	for index in Content.vehicles.size():
		preview.select_vehicle(Content.vehicles[index])
		preview.camera.h_offset = 0
		preview.camera.v_offset = 0
		preview.camera.fov = 30
		for node in preview.car.get_children():
			if node is MeshInstance3D: node.hide()
		for i in 8: await get_tree().process_frame
		RenderingServer.force_draw()
		var image := preview.viewport.get_texture().get_image()
		var used := image.get_used_rect().grow(10).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
		image.get_region(used).save_png("%s/%s%d.png" % [output,prefix,index])
	preview.queue_free()
	for i in 8: await get_tree().process_frame
	print("P5_THUMBNAILS_COMPLETE")
	get_tree().quit()
