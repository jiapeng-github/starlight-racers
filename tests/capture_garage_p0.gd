extends Node
const OUT := "res://docs/previews/garage-v2/p0"
var results: Array = []
var failures: Array[String] = []
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	get_window().always_on_top = true
	get_window().content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(OUT)
	var demo: Control = load("res://scenes/experiments/garage_p0.tscn").instantiate()
	add_child(demo)
	for dimensions in [Vector2i(1600,1200),Vector2i(1280,720),Vector2i(1600,720)]:
		demo.live_background()
		get_window().size = dimensions
		demo.reset_view()
		await demo.settle()
		var prefix := "%s/%dx%d" % [OUT,dimensions.x,dimensions.y]
		var live := get_viewport().get_texture().get_image()
		live.save_png(prefix + "-live.png")
		await demo.freeze_background()
		await demo.settle()
		demo.background_image.texture.get_image().save_png(prefix + "-plate.png")
		var composite := get_viewport().get_texture().get_image()
		composite.save_png(prefix + "-hybrid.png")
		var overlay: Image = demo.viewport.get_texture().get_image()
		overlay.save_png(prefix + "-overlay.png")
		var errors := 0.0
		var maximum := 0.0
		var count := 0
		for y in range(0,live.get_height(),4):
			for x in range(0,live.get_width(),4):
				var a := live.get_pixel(x,y)
				var b := composite.get_pixel(x,y)
				var delta := maxf(absf(a.r-b.r), maxf(absf(a.g-b.g),absf(a.b-b.b)))
				errors += delta
				maximum = maxf(maximum,delta)
				count += 1
		if errors/count > 0.002: failures.append("Composite mismatch: " + prefix)
		if composite.get_size() != dimensions: failures.append("Wrong image size: " + prefix)
		var alpha_corner := overlay.get_pixel(0,0).a
		if alpha_corner != 0.0: failures.append("Opaque overlay: " + prefix)
		results.append({"size":str(dimensions),"sample_mean_max_channel_error":errors/count,"max_error":maximum,"overlay_corner_alpha":alpha_corner,"camera_position":str(demo.camera.position),"fov":demo.camera.fov,"h_offset":demo.camera.h_offset})
		for angle in [90,180,270]:
			demo.pivot.rotation.y = deg_to_rad(float(angle))
			await demo.settle()
			var rotated := get_viewport().get_texture().get_image()
			rotated.save_png(prefix + "-rotate-%d.png" % angle)
			# Background above the car must remain exactly stationary while the hero rotates.
			if rotated.get_region(Rect2i(0,100,dimensions.x,60)).get_data() != composite.get_region(Rect2i(0,100,dimensions.x,60)).get_data():
				failures.append("Background moved during rotation: " + prefix)
		# The production preview gesture handler is inherited, and must still drive this pivot.
		demo.reset_view()
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		demo._gui_input(press)
		var drag := InputEventMouseMotion.new()
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		drag.relative = Vector2(80,0)
		demo._gui_input(drag)
		if absf(demo.pivot.rotation.y - 0.8) > 0.001: failures.append("Drag failed: " + prefix)
		press.pressed = false
		demo._input(press)
		if demo.dragging: failures.append("Release failed: " + prefix)
	FileAccess.open(OUT + "/measurements.json",FileAccess.WRITE).store_string(JSON.stringify(results,"\t"))
	print("P0_CAPTURE_COMPLETE ",JSON.stringify(results))
	print("P0_FAILURES ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
