extends TrackWorld

const ROAD_SAMPLES := 192
const ARCH_STRIDE := 6

var palette := MeshPalette.new()
var cream: Material
var gold: Material
var teal: Material
var foliage: Material
var arch_meshes: Array[Dictionary] = []

func build(map: MapDefinition, quality: Dictionary) -> void:
	var queue := SceneBuildQueue.new()
	queue_build(queue, map, quality)
	queue.run()

func queue_build(queue: SceneBuildQueue, map: MapDefinition, quality: Dictionary) -> void:
	queue.add("铺设云端道路", _prepare_world.bind(map))
	queue.add("架起云海长桥", _bridge)
	queue.add("点亮云端天空", _sky.bind(quality))
	var scenery := CloudScenery.new()
	scenery.name = "CloudScenery"
	add_child(scenery)
	scenery.queue_build(queue, self, quality)
	queue.add("布置起跑线", _finish_world)

func _prepare_world(map: MapDefinition) -> void:
	definition = map
	cream = palette.material(Color("f6e4c4"))
	gold = palette.material(Color("eeb75e"), 0.35, 0.35)
	teal = palette.material(Color("248c9d"), 0.1, 0.5)
	foliage = palette.material(Color("4b956c"))
	points = CloudRoute.sample(map.route_anchors, ROAD_SAMPLES)
	for i in GATE_COUNT:
		var index := i * ROAD_SAMPLES / GATE_COUNT
		var forward := (points[(index + 1) % ROAD_SAMPLES] - points[(index - 1 + ROAD_SAMPLES) % ROAD_SAMPLES]).normalized()
		gates.append(Transform3D(Basis.looking_at(forward, Vector3.UP), points[index]))

func _finish_world() -> void:
	# Start line is paint, not an obstacle or a gate that hides the chase camera.
	for row in 2:
		for tile in 12:
			var t := gates[0]
			var at := t * Vector3((tile - 5.5) * definition.road_width / 12, 0.018, row * 0.7)
			palette.batch("box", at, Vector3(definition.road_width / 12, 0.025, 0.7), cream if (row + tile) % 2 else teal, t.basis.get_euler())
	palette.flush(self)

func sector_name(at: Vector3) -> String:
	var fraction := float(nearest_sample(at)) / points.size()
	if fraction < 0.10: return "启航广场"
	if fraction < 0.28: return "彩虹 S 弯"
	if fraction < 0.42: return "云海回旋"
	if fraction < 0.60: return "星穹爬坡"
	if fraction < 0.75: return "花园连弯"
	if fraction < 0.88: return "风车高桥"
	return "归航滑坡"

func collect_arch(node: Node3D, parent_transform: Transform3D = Transform3D.IDENTITY) -> void:
	var transform_ := parent_transform*node.transform
	if node is MeshInstance3D:
		arch_meshes.append({"mesh":node.mesh,"transform":transform_,"poses":[]})
	for child in node.get_children():
		if child is Node3D: collect_arch(child,transform_)

func _bridge() -> void:
	var rail_source: Node3D = load("res://assets/models/cloud_refined/rail_bevel.glb").instantiate()
	palette.meshes["rail"] = (rail_source.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh
	rail_source.free()
	var arch_source: Node3D = load("res://assets/models/cloud_carnival/bridge_arch_v04.glb").instantiate()
	collect_arch(arch_source)
	arch_source.free()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arrow_surface := SurfaceTool.new()
	arrow_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := ShaderMaterial.new()
	stone.shader = load("res://assets/shaders/cloud_road_polish.gdshader")
	var distance_along := 0.0
	var lane := palette.material(Color("f5ca7b"))
	for i in ROAD_SAMPLES:
		var next := (i + 1) % ROAD_SAMPLES
		var side_a := (points[next] - points[(i - 1 + ROAD_SAMPLES) % ROAD_SAMPLES]).cross(Vector3.UP).normalized()
		var side_b := (points[(next + 1) % ROAD_SAMPLES] - points[i]).cross(Vector3.UP).normalized()
		var a := points[i] + side_a * definition.road_width / 2
		var b := points[i] - side_a * definition.road_width / 2
		var c := points[next] + side_b * definition.road_width / 2
		var d := points[next] - side_b * definition.road_width / 2
		var segment_length := points[i].distance_to(points[next])
		var width_uv := definition.road_width / 3.0
		var uv := [Vector2(0, distance_along / 3), Vector2(width_uv, distance_along / 3), Vector2(0, (distance_along + segment_length) / 3), Vector2(width_uv, distance_along / 3), Vector2(width_uv, (distance_along + segment_length) / 3), Vector2(0, (distance_along + segment_length) / 3)]
		var vertices := [a, b, c, b, d, c]
		for index in 6:
			st.set_uv(uv[index])
			st.add_vertex(vertices[index])
		distance_along += segment_length
		var length := points[i].distance_to(points[next])
		var rotation := Basis.looking_at(points[next] - points[i]).get_euler()
		palette.batch("box", (points[i] + points[next]) / 2 - Vector3.UP * 0.6, Vector3(definition.road_width + 0.6, 1.1, length + 0.15), cream, rotation)
		for side in [-1.0, 1.0]:
			var edge_a: Vector3 = points[i] + side_a * (definition.road_width / 2) * side
			var edge_b: Vector3 = points[next] + side_b * (definition.road_width / 2) * side
			var center := (edge_a + edge_b) / 2
			var rail_rotation := Basis.looking_at(edge_b - edge_a).get_euler()
			var rail_length := edge_a.distance_to(edge_b) + 0.15
			palette.batch("rail", center + Vector3.UP * 0.57, Vector3(0.38, 1.14, rail_length), teal, rail_rotation)
			palette.batch("rail", center + Vector3.UP * 1.18, Vector3(0.57, 0.18, rail_length), cream, rail_rotation)
			palette.batch("box", center + Vector3.UP * 1.29, Vector3(0.3, 0.045, rail_length), gold, rail_rotation)
			palette.batch("box", center - side_a * side * 0.65 + Vector3.UP * 0.02, Vector3(0.11, 0.025, rail_length), lane, rail_rotation)
			if i % 3 == 1:
				var forward := (edge_b - edge_a).normalized()
				var normal: Vector3 = forward.cross(Vector3.UP).normalized() * side
				var up: Vector3 = normal.cross(forward).normalized() * side
				for offset in [-0.8, 0.8]:
					var origin: Vector3 = center - normal * 0.205 + Vector3.UP * 0.65 + forward * offset
					# A chevron points along the route on both rails; no mirrored arrows.
					var outline := [Vector2(-0.5, 0.33), Vector2(-0.15, 0.33), Vector2(0.45, 0), Vector2(-0.15, -0.33), Vector2(-0.5, -0.33), Vector2(0.1, 0)]
					for vertex in [0, 1, 2, 0, 2, 5, 5, 2, 3, 5, 3, 4]:
						var xy: Vector2 = outline[vertex]
						arrow_surface.add_vertex(origin + forward * xy.x + up * xy.y)
			var body := StaticBody3D.new()
			body.transform = Transform3D(Basis.from_euler(rail_rotation), center + Vector3.UP * 0.65)
			var collision := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.5, 1.3, rail_length)
			collision.shape = shape
			body.add_child(collision)
			add_child(body)
			if i % ARCH_STRIDE == 0:
				var next_anchor := (i + ARCH_STRIDE) % ROAD_SAMPLES
				var next_side := (points[(next_anchor + 1) % ROAD_SAMPLES] - points[(next_anchor - 1 + ROAD_SAMPLES) % ROAD_SAMPLES]).cross(Vector3.UP).normalized()
				var anchor: Vector3 = points[next_anchor] + next_side * definition.road_width / 2 * side
				var pose := Transform3D(Basis.looking_at(anchor-edge_a).scaled_local(Vector3(1,1,edge_a.distance_to(anchor)/16)),(edge_a+anchor)/2)
				for entry in arch_meshes: entry.poses.append(pose*entry.transform)
	# Identical bridge modules share draw calls; collision remains the continuous road mesh.
	for entry in arch_meshes:
		var batch := MultiMeshInstance3D.new()
		batch.name = "BridgeArches"
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = entry.mesh
		multi.instance_count = entry.poses.size()
		for i in multi.instance_count: multi.set_instance_transform(i,entry.poses[i])
		batch.multimesh = multi
		add_child(batch)
	arrow_surface.generate_normals()
	var arrows := MeshInstance3D.new()
	arrows.name = "RouteChevrons"
	arrows.mesh = arrow_surface.commit()
	var arrow_material := palette.material(Color("a3f0eb"), 0, 0.8, 0.3)
	arrow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	arrows.material_override = arrow_material
	arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arrows)
	st.generate_normals()
	st.generate_tangents()
	var road := MeshInstance3D.new()
	road.name = "DriveableRoad"
	road.mesh = st.commit()
	road.material_override = stone
	add_child(road)
	road.create_trimesh_collision()

func _sky(quality: Dictionary) -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/cloud_sky.gdshader")
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d7e6f0")
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color("d5e3ea")
	env.fog_density = 0.00035
	env.fog_sky_affect = 0.0
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -42, 0)
	sun.light_color = Color("fff0d0")
	sun.light_energy = 0.60
	sun.shadow_enabled = quality.shadows
	sun.shadow_blur = 2.0
	sun.shadow_opacity = 0.72
	sun.directional_shadow_max_distance = 100
	add_child(sun)

