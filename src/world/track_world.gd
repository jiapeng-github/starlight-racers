class_name TrackWorld
extends Node3D

const SEGMENTS := 96
const GATE_COUNT := 8
var definition: MapDefinition
var points := PackedVector3Array()
var gates: Array[Transform3D] = []

func queue_build(queue: SceneBuildQueue, map: MapDefinition, quality: Dictionary) -> void:
	queue.add("铺设赛道", build.bind(map, quality))

func build(map: MapDefinition, quality: Dictionary) -> void:
	definition = map
	for i in SEGMENTS:
		var angle := TAU * float(i) / SEGMENTS
		points.append(Vector3(sin(angle) * map.radius_x, 0, cos(angle) * map.radius_z))
	_build_road()
	for i in GATE_COUNT:
		var index := i * SEGMENTS / GATE_COUNT
		var forward := (points[(index + 1) % SEGMENTS] - points[index]).normalized()
		gates.append(Transform3D(Basis.looking_at(forward, Vector3.UP), points[index]))
		if i == 0:
			var arch := Node3D.new()
			arch.transform = gates[i]
			add_child(arch)
			_box(arch, Vector3(-map.road_width / 2, 3, 0), Vector3(0.6, 6, 0.6), map.accent_color)
			_box(arch, Vector3(map.road_width / 2, 3, 0), Vector3(0.6, 6, 0.6), map.accent_color)
			_box(arch, Vector3(0, 6, 0), Vector3(map.road_width, 0.7, 0.7), map.accent_color)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = map.sky_color
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("c2d6eb")
	environment.environment.ambient_light_energy = 0.65
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_color = Color("ffedcf")
	sun.light_energy = 1.4
	sun.shadow_enabled = quality.shadows
	add_child(sun)
	for i in int(quality.decorations):
		var angle := TAU * float(i) / int(quality.decorations)
		var height := 5.0 + 5.0 * absf(sin(angle * 3.0))
		var position_on_island := Vector3(sin(angle) * (map.radius_x - 25), -height / 2 - 1, cos(angle) * (map.radius_z - 25))
		_box(self, position_on_island, Vector3(10, height, 10), map.accent_color.darkened(0.25))

func _build_road() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		var next := (i + 1) % SEGMENTS
		var side_a := (points[(i + 1) % SEGMENTS] - points[(i - 1 + SEGMENTS) % SEGMENTS]).normalized().cross(Vector3.UP)
		var side_b := (points[(next + 1) % SEGMENTS] - points[i]).normalized().cross(Vector3.UP)
		var a := points[i] + side_a * definition.road_width / 2
		var b := points[i] - side_a * definition.road_width / 2
		var c := points[next] + side_b * definition.road_width / 2
		var d := points[next] - side_b * definition.road_width / 2
		for vertex in [a, b, c, b, d, c]:
			surface.add_vertex(vertex)
		for sign_value in [-1.0, 1.0]:
			var edge_a: Vector3 = points[i] + side_a * (definition.road_width / 2) * sign_value
			var edge_b: Vector3 = points[next] + side_b * (definition.road_width / 2) * sign_value
			var rail := StaticBody3D.new()
			add_child(rail)
			rail.position = (edge_a + edge_b) / 2 + Vector3.UP * 0.65
			rail.look_at(rail.position + (edge_b - edge_a))
			var size := Vector3(0.4, 1.3, edge_a.distance_to(edge_b) + 0.2)
			_box(rail, Vector3.ZERO, size, definition.accent_color if i % 2 == 0 else Color("edf5fa"))
			var collision := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = size
			collision.shape = shape
			rail.add_child(collision)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = definition.road_color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = material
	add_child(mesh)
	mesh.create_trimesh_collision()
	# Chunky floating platform under the road is a replaceable graybox asset.
	var base := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 0.7
	cylinder.height = 18.0
	base.mesh = cylinder
	base.scale = Vector3(definition.radius_x + 14, 1, definition.radius_z + 14)
	base.position.y = -10
	var base_material := StandardMaterial3D.new()
	base_material.albedo_color = definition.accent_color.darkened(0.45)
	base.material_override = base_material
	add_child(base)

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	item.mesh = mesh
	item.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	item.material_override = material
	parent.add_child(item)
	return item

func spawn_at(gate: int = 0) -> Transform3D:
	# Walk the route instead of extending a gate's tangent into a hill or a bend.
	var index := nearest_sample(gates[gate].origin)
	var remaining := 12.0
	for unused in points.size():
		var next := (index + 1) % points.size()
		var segment := points[next] - points[index]
		var length := segment.length()
		if remaining <= length:
			var at := points[index].lerp(points[next], remaining / length)
			var forward := Vector3(segment.x, 0, segment.z).normalized()
			return Transform3D(Basis.looking_at(forward, Vector3.UP), at + Vector3.UP)
		remaining -= length
		index = next
	return gates[gate]

func crossed_gate(previous: Vector3, current: Vector3, gate_index: int) -> bool:
	var gate := gates[gate_index]
	var forward := -gate.basis.z
	var before := (previous - gate.origin).dot(forward)
	var after := (current - gate.origin).dot(forward)
	if before >= 0 or after < 0:
		return false
	var intersection := previous.lerp(current, -before / (after - before))
	var local := gate.affine_inverse() * intersection
	return absf(local.x) < definition.road_width / 2 and absf(local.y) < 4.0

func nearest_sample(at: Vector3) -> int:
	var best := 0
	var distance := INF
	for i in points.size():
		var candidate := at.distance_squared_to(points[i])
		if candidate < distance:
			distance = candidate
			best = i
	return best

func guidance(at: Vector3, forward: Vector3) -> float:
	var nearest := nearest_sample(at)
	var target := points[(nearest + 3) % points.size()] - at
	target.y = 0
	return clampf(-forward.signed_angle_to(target.normalized(), Vector3.UP), -1.0, 1.0)
