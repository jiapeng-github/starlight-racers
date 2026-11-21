extends Node
const OUT := "res://docs/previews/garage-v2/p5"
var errors: Array[String] = []
var samples: Array[Dictionary] = []
var switch_memory: Array[int] = []

func _ready() -> void: call_deferred("run")

func settle() -> void:
	for i in 8: await get_tree().process_frame
	RenderingServer.force_draw()

func render_counts(viewport: Viewport) -> Dictionary:
	return {
		"draw_calls": viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"objects": viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
	}

func run() -> void:
	get_window().always_on_top = true
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = Vector2i(1280,960)
	DirAccess.make_dir_recursive_absolute(OUT)
	var preview := WorkshopPreview.new()
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(preview)
	preview.automatic = false
	for vehicle in Content.vehicles:
		for quality in ["high"]:
			var start := Time.get_ticks_usec()
			preview.select_vehicle(vehicle)
			var select_ms := (Time.get_ticks_usec()-start)/1000.0
			preview.set_quality(quality)
			await settle()
			# Explicit redraw timing is an instrumented desktop cost, not a live FPS result.
			var draw_ms: Array[float] = []
			for i in 30:
				await get_tree().process_frame
				start = Time.get_ticks_usec()
				RenderingServer.force_draw()
				draw_ms.append((Time.get_ticks_usec()-start)/1000.0)
			draw_ms.sort()
			var counts := render_counts(preview.viewport)
			if counts.draw_calls <= 0: errors.append("No rendering counters: "+vehicle.id+"/"+quality)
			samples.append({"vehicle":vehicle.id,"quality":quality,"select_warm_ms":select_ms,
				"forced_draw_cpu_median_ms":draw_ms[15],"forced_draw_cpu_p95_ms":draw_ms[28],
				"subviewport":counts,"scale_property":preview.viewport.scaling_3d_scale,
				"msaa":preview.viewport.msaa_3d,"shadows":preview.key_light.shadow_enabled,
				"global_texture_memory_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
				"global_buffer_memory_bytes":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)})
			get_viewport().get_texture().get_image().save_png(OUT+"/%s-%s.png"%[vehicle.id,quality])
			print("P5_PROFILE ",JSON.stringify(samples.back()))
	var retained := 0
	for i in 20:
		var old: WeakRef = weakref(preview.car)
		preview.select_vehicle(Content.vehicles[i%2])
		for j in 3: await get_tree().process_frame
		RenderingServer.force_draw()
		switch_memory.append(int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)))
		if old.get_ref() != null: retained += 1
		if preview.pivot.get_child_count() != 1: errors.append("Extra model after switch")
	if retained > 0: errors.append("Old vehicle nodes retained")
	preview.queue_free()
	await settle()
	# Flush deferred viewport/texture releases before checking the exit diagnostics.
	for i in 30:
		await get_tree().process_frame
		RenderingServer.force_draw()
	var report := {"engine":Engine.get_version_info().string,"os":OS.get_name(),
		"adapter":RenderingServer.get_video_adapter_name(),"window":[1280,960],
		"scope":"Desktop instrumented samples, warm resources, forced draw CPU cost; not GPU frame time or mobile FPS. Global memory counters include the whole process.",
		"samples":samples,"switches":20,"old_vehicle_nodes_retained":retained,
		"race_capture_included":false,
		"switch_global_texture_memory_bytes":switch_memory,"errors":errors}
	FileAccess.open(OUT+"/profile.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("P5_ERRORS ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)

