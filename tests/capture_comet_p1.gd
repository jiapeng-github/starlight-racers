extends Node
const OUT := "res://docs/previews/garage-v2/p1"
var errors: Array[String] = []
var surfaces := 0
var triangles := 0
func _ready() -> void:
	call_deferred("run")
func inspect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			surfaces += 1
			var arrays: Array = node.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			if uvs.size() != vertices.size(): errors.append("Missing UV: " + str(node.name))
			for v in vertices:
				if not v.is_finite(): errors.append("Invalid vertex: " + str(node.name))
			triangles += arrays[Mesh.ARRAY_INDEX].size() / 3 if arrays[Mesh.ARRAY_INDEX] != null else vertices.size() / 3
	for child in node.get_children(): inspect_meshes(child)
func run() -> void:
	get_window().always_on_top = true
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = Vector2i(1280,960)
	DirAccess.make_dir_recursive_absolute(OUT)
	var demo: Control = load("res://scenes/experiments/comet_p1_review.tscn").instantiate()
	add_child(demo)
	var model: Node = demo.car.get_node("CometP1")
	for name in ["Body","Glazing","FrontLeft","FrontRight","RearLeft","RearRight","ExhaustLeft","ExhaustRight","BoostSocket"]:
		if not model.has_node(name): errors.append("Missing interface node: " + name)
	var glazing: MeshInstance3D = model.get_node("Glazing")
	if not glazing.get_active_material(0) is ShaderMaterial:
		errors.append("Glazing preview shader missing")
	if glazing.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		errors.append("Glass should not cast opaque shadow")
	var paint_surfaces := 0
	var body: MeshInstance3D = model.get_node("Body")
	for i in body.mesh.get_surface_count():
		var material: Material = body.get_active_material(i)
		if material is StandardMaterial3D and "paint UV" in material.resource_name:
			paint_surfaces += 1
			if material.albedo_texture == null: errors.append("Missing paint texture")
	if paint_surfaces != 2: errors.append("Expected body and roof UV paint")
	inspect_meshes(model)
	await demo.freeze_background()
	for angle in [0,90,180,270]:
		demo.pivot.rotation.y = deg_to_rad(float(angle))
		await demo.settle()
		get_viewport().get_texture().get_image().save_png(OUT + "/godot-%d.png" % angle)
	var report := {"paint_surfaces":paint_surfaces,"glazing":"single shell Fresnel preview", "surfaces":surfaces,"triangles":triangles,"errors":errors,"scope":"candidate GLB import and still rotation views, not mobile performance or visual approval"}
	FileAccess.open(OUT+"/import-audit.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("COMET_P1_IMPORT ",JSON.stringify(report))
	get_tree().quit(0 if errors.is_empty() else 1)
