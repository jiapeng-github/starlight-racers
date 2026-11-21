extends SceneTree

func _initialize() -> void:
	call_deferred("bake")

func bake() -> void:
	var source := Node3D.new()
	source.name = "CometModel"
	source.set_script(load("res://src/vehicle/comet_visual.gd"))
	root.add_child(source)
	await process_frame
	# Store exhaust geometry; the runtime controller owns its visibility.
	for name in ["ExhaustLeft", "ExhaustRight"]:
		source.get_node(name).visible = true
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_scene(source, state)
	if error == OK:
		error = document.write_to_filesystem(state, "res://assets/models/comet.glb")
	source.queue_free()
	await process_frame
	if error != OK:
		push_error("Comet bake failed: %s" % error)
	else:
		print("COMET: reusable GLB exported")
	quit(0 if error == OK else 1)
