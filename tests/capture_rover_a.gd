extends Node
const OUT := "res://docs/previews/garage-v2/rover-a"
var errors: Array[String] = []
var surfaces := 0
var triangles := 0
func _ready() -> void: call_deferred("run")
func settle() -> void:
	for i in 8: await get_tree().process_frame
	# Explicitly draw captures even when macOS suppresses an occluded window.
	RenderingServer.force_draw()
func inspect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			surfaces += 1
			var arrays: Array = node.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			if vertices.size() != uv.size(): errors.append("Missing UV: "+str(node.name))
			for v in vertices:
				if not v.is_finite(): errors.append("Invalid vertex")
			triangles += arrays[Mesh.ARRAY_INDEX].size()/3 if arrays[Mesh.ARRAY_INDEX] != null else vertices.size()/3
	for child in node.get_children(): inspect_meshes(child)
func run() -> void:
	get_window().always_on_top = true
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = Vector2i(1280,960)
	DirAccess.make_dir_recursive_absolute(OUT+"/frames")
	var preview := WorkshopPreview.new()
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(preview)
	preview.automatic = false
	preview.select_vehicle(Content.vehicles[1])
	var model: Node3D = preview.car.visual.get_node("Model")
	for name in ["Body","Glazing","FrontLeft","FrontRight","RearLeft","RearRight","ExhaustLeft","ExhaustRight","BoostSocket"]:
		if not model.has_node(name): errors.append("Missing interface: "+name)
	inspect_meshes(model)
	preview.car.visual.update_motion(10,.5,false,.1)
	if is_zero_approx(model.get_node("FrontLeft").rotation.y): errors.append("Steering not connected")
	if is_zero_approx(model.get_node("RearLeft").get_child(0).rotation.x): errors.append("Wheel not rotating")
	preview.select_vehicle(Content.vehicles[1])
	for angle in [0,90,180,270]:
		preview.pivot.rotation.y = deg_to_rad(float(angle))
		await settle()
		get_viewport().get_texture().get_image().save_png(OUT+"/godot-%d.png" % angle)
	for i in 20:
		preview.select_vehicle(Content.vehicles[i%2])
		await get_tree().process_frame
		if preview.pivot.get_child_count() != 1: errors.append("Old model retained")
	preview.select_vehicle(Content.vehicles[1])
	get_window().size = Vector2i(960,720)
	for i in 48:
		preview.pivot.rotation.y = TAU*i/48.0
		await settle()
		get_viewport().get_texture().get_image().save_png(OUT+"/frames/%03d.png" % i)
	var report := {"surfaces":surfaces,"triangles":triangles,"errors":errors,"scope":"Model import, UV, wheel interfaces, desktop rotation/selection. No mobile performance claim."}
	FileAccess.open(OUT+"/audit.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("ROVER_A_AUDIT ",JSON.stringify(report))
	preview.queue_free()
	for i in 8: await get_tree().process_frame
	get_tree().quit(0 if errors.is_empty() else 1)
