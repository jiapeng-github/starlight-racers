class_name MeshPalette
extends RefCounted

# Shared meshes/materials let static scenery batch by actual geometry and finish.
var materials: Dictionary = {}
var meshes: Dictionary = {}
var batches: Dictionary = {}

func material(color: Color, metal: float = 0.0, rough: float = 0.65, glow: float = 0.0) -> StandardMaterial3D:
	var key := str([color, metal, rough, glow])
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.metallic = metal
		mat.roughness = rough
		if glow > 0:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = glow
		materials[key] = mat
	return materials[key]

func primitive(kind: String) -> Mesh:
	if not meshes.has(kind):
		var mesh: Mesh
		match kind:
			"sphere":
				var sphere := SphereMesh.new()
				sphere.radius = 0.5
				sphere.height = 1.0
				sphere.radial_segments = 24
				sphere.rings = 12
				mesh = sphere
			"cylinder", "cone":
				var cylinder := CylinderMesh.new()
				cylinder.top_radius = 0.5 if kind == "cylinder" else 0.0
				cylinder.bottom_radius = 0.5
				cylinder.height = 1.0
				cylinder.radial_segments = 24
				mesh = cylinder
			_:
				var box := BoxMesh.new()
				box.size = Vector3.ONE
				mesh = box
		meshes[kind] = mesh
	return meshes[kind]

func add(parent: Node3D, kind: String, at: Vector3, size: Vector3, mat: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = primitive(kind)
	node.material_override = mat
	node.transform = Transform3D(Basis.from_euler(rotation).scaled_local(size), at)
	parent.add_child(node)
	return node

func batch(kind: String, at: Vector3, size: Vector3, mat: Material, rotation: Vector3 = Vector3.ZERO) -> void:
	var key := kind + str(mat.get_instance_id())
	if not batches.has(key):
		batches[key] = {"mesh": primitive(kind), "material": mat, "transforms": []}
	batches[key].transforms.append(Transform3D(Basis.from_euler(rotation).scaled_local(size), at))

func flush(parent: Node3D) -> void:
	for entry: Dictionary in batches.values():
		var instance := MultiMeshInstance3D.new()
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = entry.mesh
		multi.instance_count = entry.transforms.size()
		for i in multi.instance_count:
			multi.set_instance_transform(i, entry.transforms[i])
		instance.multimesh = multi
		instance.material_override = entry.material
		parent.add_child(instance)
	batches.clear()
