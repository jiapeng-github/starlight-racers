class_name AuroraWorld
extends TrackWorld
## All driving geometry, progress and map rendering share these exact samples.
const ROAD_SAMPLES := 256
const CHECKPOINTS := 12
const SECTOR_STARTS := [0.0,160.0/1840,410.0/1840,610.0/1840,900.0/1840,1080.0/1840,1280.0/1840,1600.0/1840]
const SECTOR_NAMES := ["暖灯营地","雪松 S 弯","蓝冰峡谷","冰川盘山","水晶穿山","极光山脊","星灯回旋","雪村归航"]
var palette := MeshPalette.new()
var route: RaceRoute
var scenery: Node3D
var snow: Material
var teal: Material
var amber: Material

func build(map: MapDefinition, quality: Dictionary) -> void:
	var queue := SceneBuildQueue.new()
	queue_build(queue, map, quality)
	queue.run()

func queue_build(queue: SceneBuildQueue, map: MapDefinition, quality: Dictionary) -> void:
	queue.add("描绘雪境路线", _prepare_world.bind(map))
	_queue_road(queue)
	var grid: Dictionary = {}
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-650, 651, 40):
		queue.add("铺开雪山谷地", _terrain_sample_rows.bind(grid, x, mini(x + 40, 651)))
	for x in range(-650, 650, 50):
		queue.add("塑造起伏积雪", _terrain_faces_rows.bind(grid, ground, x, mini(x + 50, 650)))
	queue.add("完成雪山谷地", _terrain_finish.bind(ground))
	queue.add("整理雪地", func(): grid.clear())
	queue.add("点亮极光天空", _sky.bind(quality))
	scenery = AuroraScenery.new()
	scenery.name = "AuroraScenery"
	add_child(scenery)
	scenery.queue_build(queue, self, quality)
	queue.add("布置起跑线", _start_line)
	queue.add("准备雪境出发", palette.flush.bind(self))

func _prepare_world(map: MapDefinition) -> void:
	definition = map
	points = CloudRoute.sample(map.route_anchors,ROAD_SAMPLES)
	snow = palette.material(Color("fff1f6"),0,.86)
	teal = palette.material(Color("156178"),.25,.40)
	amber = palette.material(Color("ffbb48"),.15,.35,.85)
	for i in CHECKPOINTS:
		var index := i*ROAD_SAMPLES/CHECKPOINTS
		var forward := (points[(index+1)%ROAD_SAMPLES]-points[(index-1+ROAD_SAMPLES)%ROAD_SAMPLES]).normalized()
		gates.append(Transform3D(Basis.looking_at(forward,Vector3.UP),points[index]))
	route = RaceRoute.new(self)

func sector_index(fraction: float) -> int:
	var result := 0
	for i in SECTOR_STARTS.size():
		if fraction >= SECTOR_STARTS[i]: result = i
	return result

func sector_name(at: Vector3) -> String:
	return SECTOR_NAMES[sector_index(float(nearest_sample(at))/points.size())]

func _side(index: int) -> Vector3:
	return (points[(index+1)%ROAD_SAMPLES]-points[(index-1+ROAD_SAMPLES)%ROAD_SAMPLES]).cross(Vector3.UP).normalized()

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a,b,c,b,d,c]: st.add_vertex(v)

func _mesh(st: SurfaceTool, node_name: String, mat: Material, smooth: bool = false) -> MeshInstance3D:
	if smooth: st.index()
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	return node

func _road() -> void:
	var queue := SceneBuildQueue.new()
	_queue_road(queue)
	queue.run()

func _queue_road(queue: SceneBuildQueue) -> void:
	var buffers: Dictionary = {}
	for key in ["road", "chevrons", "rails", "caps", "banks"]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		buffers[key] = surface
	for begin in range(0, ROAD_SAMPLES, 16):
		queue.add("铺设雪境道路", _road_rows.bind(buffers, begin, mini(begin + 16, ROAD_SAMPLES)))
	queue.add("完成道路与护栏", _road_finish.bind(buffers))

func _road_rows(buffers: Dictionary, begin: int, end: int) -> void:
	var road: SurfaceTool = buffers.road
	var chevrons: SurfaceTool = buffers.chevrons
	var rails: SurfaceTool = buffers.rails
	var caps: SurfaceTool = buffers.caps
	var banks: SurfaceTool = buffers.banks
	var w := definition.road_width * .5
	var traveled: float = route.distances[begin]
	for i in range(begin, end):
		var next := (i+1)%ROAD_SAMPLES
		var a := points[i]+_side(i)*w
		var b := points[i]-_side(i)*w
		var c := points[next]+_side(next)*w
		var d := points[next]-_side(next)*w
		var distance := points[i].distance_to(points[next])
		var uv := [Vector2(0,traveled*.2),Vector2(1,traveled*.2),Vector2(0,(traveled+distance)*.2),Vector2(1,traveled*.2),Vector2(1,(traveled+distance)*.2),Vector2(0,(traveled+distance)*.2)]
		var vertices := [a,b,c,b,d,c]
		for v in 6:
			road.set_uv(uv[v])
			road.add_vertex(vertices[v])
		traveled += distance
		for sign_ in [-1.0,1.0]:
			var edge_a: Vector3 = points[i]+_side(i)*w*sign_
			var edge_b: Vector3 = points[next]+_side(next)*w*sign_
			var center := (edge_a+edge_b)*.5
			var basis_ := Basis.looking_at(edge_b-edge_a)
			var rail_length := edge_a.distance_to(edge_b)+.18
			_strip_profile(rails,edge_a,edge_b,_side(i),_side(next),PackedVector2Array([Vector2(-.25,.10),Vector2(.25,.10),Vector2(.31,.18),Vector2(.31,1.03),Vector2(.24,1.12),Vector2(-.24,1.12),Vector2(-.31,1.03),Vector2(-.31,.18)]))
			_strip_profile(caps,edge_a,edge_b,_side(i),_side(next),PackedVector2Array([Vector2(-.40,1.12),Vector2(.40,1.12),Vector2(.40,1.22),Vector2(.27,1.35),Vector2(-.24,1.35),Vector2(-.40,1.24)]))
			var body := StaticBody3D.new()
			body.name = "SnowGuardrail"
			body.transform = Transform3D(basis_,center+Vector3.UP*.65)
			var collision := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(.62,1.3,rail_length)
			collision.shape = shape
			body.add_child(collision)
			add_child(body)
			# Visual shoulders are below the driveable surface; they never change grip.
			for k in 15:
				var t0 := float(k)/15.0
				var t1 := float(k+1)/15.0
				var a0 := _snow_shoulder(t0,traveled-distance,sign_)
				var a1 := _snow_shoulder(t1,traveled-distance,sign_)
				var b0 := _snow_shoulder(t0,traveled,sign_)
				var b1 := _snow_shoulder(t1,traveled,sign_)
				var p0: Vector3 = points[i]+_side(i)*(w+a0.x)*sign_+Vector3.UP*a0.y
				var p1: Vector3 = points[i]+_side(i)*(w+a1.x)*sign_+Vector3.UP*a1.y
				var p2: Vector3 = points[next]+_side(next)*(w+b0.x)*sign_+Vector3.UP*b0.y
				var p3: Vector3 = points[next]+_side(next)*(w+b1.x)*sign_+Vector3.UP*b1.y
				_quad(banks,p0,p1,p2,p3)
			if i%4 == 0:
				palette.batch("box",center+Vector3.UP*.7,Vector3(.68,.1,.26),amber,basis_.get_euler())
			if i%5 == 1:
				var forward := (edge_b-edge_a).normalized()
				var normal: Vector3 = _side(i)*sign_
				for offset in [-.8,.8]:
					var origin: Vector3 = center-normal*.326+Vector3.UP*.64+forward*offset
					var outline := [Vector2(-.55,.28),Vector2(-.18,.28),Vector2(.42,0),Vector2(-.18,-.28),Vector2(-.55,-.28),Vector2(.05,0)]
					for v in [0,1,2,0,2,5,5,2,3,5,3,4]:
						chevrons.add_vertex(origin+forward*outline[v].x+Vector3.UP*outline[v].y)

func _road_finish(buffers: Dictionary) -> void:
	var road: SurfaceTool = buffers.road
	var chevrons: SurfaceTool = buffers.chevrons
	var rails: SurfaceTool = buffers.rails
	var caps: SurfaceTool = buffers.caps
	var banks: SurfaceTool = buffers.banks
	var material_ := ShaderMaterial.new()
	material_.shader = load("res://assets/shaders/aurora/snow_road.gdshader")
	# Warm spill follows the existing four-sample guardrail lamps, without
	# adding a separate realtime light for every inset.
	material_.set_shader_parameter("marker_spacing",route.length/ROAD_SAMPLES*4.0)
	material_.set_shader_parameter("marker_offset",route.length/ROAD_SAMPLES*.5)
	var driveable := _mesh(road,"DriveableRoad",material_)
	driveable.create_trimesh_collision()
	_mesh(rails,"TealSnowGuardrails",teal)
	_mesh(caps,"SnowRailCaps",snow)
	var snow_ground := ShaderMaterial.new()
	snow_ground.shader = load("res://assets/shaders/aurora/terrain.gdshader")
	_mesh(banks,"SculptedSnowShoulders",snow_ground,true)
	var arrow_mat := palette.material(Color("ffe0a5"),0,.75,.35)
	arrow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(chevrons,"RouteChevrons",arrow_mat)

func _snow_shoulder(t: float, distance: float, side: float) -> Vector2:
	const PROFILE := [Vector2(.32,-.08),Vector2(2.0,.40),Vector2(7.0,-.30),Vector2(18.0,-6.0)]
	var k := mini(floori(t*3.0),2)
	var p: Vector2 = PROFILE[k].cubic_interpolate(PROFILE[k+1],PROFILE[maxi(0,k-1)],PROFILE[mini(3,k+2)],t*3.0-k)
	# Wind makes broad shallow drifts; both joins retain their original height.
	p.y += sin(PI*t)*(.18*sin(distance*.042+side)+.08*sin(distance*.11-side*2.0))
	return p

func _strip_profile(st: SurfaceTool,a: Vector3,b: Vector3,side_a: Vector3,side_b: Vector3,profile: PackedVector2Array) -> void:
	for i in profile.size():
		var next := (i+1)%profile.size()
		_quad(st,a+side_a*profile[i].x+Vector3.UP*profile[i].y,a+side_a*profile[next].x+Vector3.UP*profile[next].y,b+side_b*profile[i].x+Vector3.UP*profile[i].y,b+side_b*profile[next].x+Vector3.UP*profile[next].y)

func _terrain() -> void:
	var grid: Dictionary = {}
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	_terrain_sample_rows(grid, -650, 651)
	_terrain_faces_rows(grid, ground, -650, 650)
	_terrain_finish(ground)

func _terrain_sample_rows(grid: Dictionary, begin: int, end: int) -> void:
	for x in range(begin, end, 10):
		for z in range(-650, 651, 10):
			grid[Vector2i(x,z)] = terrain_sample(Vector2(x,z))

func _terrain_faces_rows(grid: Dictionary, ground: SurfaceTool, begin: int, end: int) -> void:
	for x in range(begin, end, 10):
		for z in range(-650,650,10):
			var keys := [Vector2i(x,z),Vector2i(x+10,z),Vector2i(x,z+10),Vector2i(x+10,z+10)]
			var near := false
			for key in keys:
				if grid[key].distance < 9.0: near = true
			if near: continue
			_quad(ground,grid[keys[0]].at,grid[keys[1]].at,grid[keys[2]].at,grid[keys[3]].at)

func _terrain_finish(ground: SurfaceTool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/aurora/terrain.gdshader")
	_mesh(ground,"SnowValley",mat,true)

func terrain_sample(at: Vector2) -> Dictionary:
	var best := INF
	var road_height := 0.0
	for point in points:
		var d := at.distance_squared_to(Vector2(point.x,point.z))
		if d < best:
			best = d
			road_height = point.y
	var distance := sqrt(best)
	var valley := -31+sin(at.x*.012)*4+cos(at.y*.014)*3
	var shoulder := road_height-.3-maxf(0,distance-14)*(5.7/11.0)
	var height := lerpf(shoulder,valley,smoothstep(35,130,distance))
	return {"at":Vector3(at.x,height,at.y),"distance":distance}

func _start_line() -> void:
	for row in 2:
		for tile in 14:
			var t := gates[0]
			palette.batch("box",t*Vector3((tile-6.5),.018,row*.65),Vector3(1,.025,.65),snow if (row+tile)%2 else teal,t.basis.get_euler())

func _sky(quality: Dictionary) -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/aurora/sky.gdshader")
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccd6f7")
	env.ambient_light_energy = .30
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color("a4aed5")
	env.fog_density = .0005
	env.fog_sky_affect = 0.0
	world.environment = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.rotation_degrees = Vector3(-38,-35,0)
	moon.light_color = Color("ffe3c2")
	moon.light_energy = .65
	moon.shadow_enabled = quality.shadows
	moon.shadow_blur = 2
	moon.shadow_opacity = .65
	moon.directional_shadow_max_distance = 120
	add_child(moon)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-32,140,0)
	fill.light_color = Color("75bdff")
	fill.light_energy = .07
	add_child(fill)
