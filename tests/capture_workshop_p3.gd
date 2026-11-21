extends Node
const OUT := "res://docs/previews/garage-v2/p3"
var errors: Array[String] = []
var measurements: Array = []
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	get_window().content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(OUT)
	var demo: Control = load("res://scenes/experiments/workshop_p3_review.tscn").instantiate()
	add_child(demo)
	for dimensions in [Vector2i(1600,1200),Vector2i(1280,720),Vector2i(1600,720),Vector2i(1440,900)]:
		get_window().size = dimensions
		demo.reset_view()
		await demo.settle()
		var prefix := "%s/%dx%d" % [OUT,dimensions.x,dimensions.y]
		var baseline: Image = get_viewport().get_texture().get_image()
		baseline.save_png(prefix+"-hybrid.png")
		var overlay: Image = demo.viewport.get_texture().get_image()
		if overlay.get_pixel(0,0).a != 0: errors.append("Opaque overlay at " + str(dimensions))
		if baseline.get_size() != dimensions: errors.append("Capture dimensions mismatch")
		for angle in [90,180,270]:
			demo.pivot.rotation.y = deg_to_rad(float(angle))
			await demo.settle()
			var rotated: Image = get_viewport().get_texture().get_image()
			if dimensions == Vector2i(1600,1200): rotated.save_png(prefix+"-rotate-%d.png" % angle)
			var region := Rect2i(0,100,dimensions.x,50)
			if baseline.get_region(region).get_data() != rotated.get_region(region).get_data(): errors.append("Background moved")
		measurements.append({"size":str(dimensions),"plate":str(demo.plate_size),"fov":demo.camera.fov,"h_offset":demo.camera.h_offset,"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"objects":Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)})
	# Existing selection API, mouse release, touch ownership, focus cancellation and quality changes.
	for i in 20:
		demo.select_vehicle(Content.vehicles[i%2])
		await get_tree().process_frame
		if demo.pivot.get_child_count() != 1: errors.append("Vehicle accumulation")
	demo.select_vehicle(Content.vehicles[0])
	demo.reset_view()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	demo._gui_input(press)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(80,0)
	demo._gui_input(drag)
	if absf(demo.pivot.rotation.y-.8) > .001: errors.append("Mouse rotation")
	press.pressed = false
	demo._input(press)
	if demo.dragging: errors.append("Mouse release")
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.pressed = true
	demo._gui_input(touch)
	touch.index = 3
	demo._gui_input(touch)
	if demo.finger != 2: errors.append("Touch ownership")
	demo._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	if demo.dragging or demo.finger != -1: errors.append("Focus cancellation")
	for quality in ["high"]: demo.set_quality(quality)
	demo.set_quality("high")
	get_window().size = Vector2i(960,720)
	demo.caption.hide()
	# Actual sequential Godot frames, suitable for a looping review clip.
	DirAccess.make_dir_recursive_absolute(OUT+"/frames")
	for i in 48:
		demo.pivot.rotation.y = TAU*i/48.0
		await demo.settle()
		get_viewport().get_texture().get_image().save_png(OUT+"/frames/%03d.png" % i)
	var frame_ms: Array[float] = []
	for i in 120:
		var start := Time.get_ticks_usec()
		await get_tree().process_frame
		frame_ms.append((Time.get_ticks_usec()-start)/1000.0)
	frame_ms.sort()
	var report := {"desktop_frame_interval_ms":{"median":frame_ms[60],"p95":frame_ms[114],"viewport":"960x720","fps_cap":Engine.max_fps,"note":"Vsync/cap included; not GPU duration or mobile benchmark"},"errors":errors,"captures":measurements,"selection_cycles":20,"scope":"Desktop Compatibility renderer and injected gestures. No mobile benchmark or visual approval."}
	FileAccess.open(OUT+"/audit.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("P3_AUDIT ",JSON.stringify(report))
	demo.queue_free()
	for i in 8: await get_tree().process_frame
	get_tree().quit(0 if errors.is_empty() else 1)
