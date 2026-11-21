class_name CloudScenery
extends Node3D
## Original atlas-based world kit. Route/collision stays owned by TrackWorld.
const KIT := "res://assets/models/cloud_refined/"
var track: TrackWorld
var route: RaceRoute
var profile: Dictionary
var meshes: Dictionary = {}
var batches: Dictionary = {}
var atlas: StandardMaterial3D
var cloud_material: ShaderMaterial
var clock := 0.0
var rotors: Array[Node3D] = []
var banners: Array[ShaderMaterial] = []
var airship: Node3D
var ship_origin := Vector3.ZERO
var placements: Array[Dictionary] = []
var roadside_clearances: Array[float] = []
var sectors: Array[Node3D] = []
var water_materials: Array[ShaderMaterial] = []

func build(world: TrackWorld, quality: Dictionary) -> void:
	var queue := SceneBuildQueue.new()
	queue_build(queue, world, quality)
	queue.run()

func queue_build(queue: SceneBuildQueue, world: TrackWorld, quality: Dictionary) -> void:
	queue.add("布置云端嘉年华", _prepare.bind(world, quality))
	queue.add("布置星穹与风车", _landmarks)
	for begin in range(0, 192, 16):
		queue.add("装点道路花园", _roadside.bind(begin, mini(begin + 16, 192)))
	queue.add("铺开柔软云海", _clouds)
	queue.add("点亮远方城市", _distant_city)
	for sector in 7: queue.add("装点云端风景", _flush_sector.bind(sector))
	queue.add("完成云端风景", func(): batches.clear())

func _prepare(world: TrackWorld, quality: Dictionary) -> void:
	track = world
	route = RaceRoute.new(track)
	profile = quality
	atlas = StandardMaterial3D.new()
	atlas.vertex_color_use_as_albedo = true
	atlas.albedo_texture = load("res://assets/textures/cloud_refined/kit-albedo.png")
	atlas.roughness_texture = load("res://assets/textures/cloud_refined/kit-orm.png")
	atlas.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	atlas.metallic_texture = atlas.roughness_texture
	atlas.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	atlas.metallic = 1.0
	atlas.roughness = 1.0
	cloud_material = ShaderMaterial.new()
	cloud_material.shader = load("res://assets/shaders/cloud_polish.gdshader")
	for i in 7:
		var group := Node3D.new()
		group.name = "Sector%d" % i
		add_child(group)
		sectors.append(group)

func mesh_for(id: String) -> Mesh:
	if not meshes.has(id):
		var source: Node3D = load(KIT+id+".glb").instantiate()
		var found := source.find_children("*","MeshInstance3D",true,false)
		assert(not found.is_empty(),"World kit asset must contain mesh")
		meshes[id] = (found[0] as MeshInstance3D).mesh
		source.free()
	return meshes[id]

func batch(id: String, at: Vector3, scale_: Vector3 = Vector3.ONE, yaw: float = 0, sector: int = 0) -> void:
	var key := id+"_"+str(sector)
	if not batches.has(key): batches[key] = {"id":id,"sector":sector,"transforms":[]}
	batches[key].transforms.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(scale_),at))

func flush() -> void:
	for sector in 7: _flush_sector(sector)
	batches.clear()

func _flush_sector(sector: int) -> void:
	for entry: Dictionary in batches.values():
		if entry.sector != sector: continue
		var node := MultiMeshInstance3D.new()
		node.name = entry.id
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh_for(entry.id)
		multi.instance_count = entry.transforms.size()
		for i in multi.instance_count: multi.set_instance_transform(i,entry.transforms[i])
		node.multimesh = multi
		node.material_override = cloud_material if entry.id.begins_with("cloud_") else atlas
		# Cloud/foliage cast shadows only where useful; no transparent layers.
		if entry.id.begins_with("cloud_") or not profile.shadows:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if entry.id in ["shrub_flower","shrub_green","planter","pier_cap","flower_bracket"]:
			node.visibility_range_end = 420.0
			node.visibility_range_end_margin = 50.0
		sectors[entry.sector].add_child(node)

func instance(id: String, at: Vector3, scale_: Vector3 = Vector3.ONE, yaw: float = 0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh_for(id)
	node.material_override = atlas
	if not profile.shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transform = Transform3D(Basis(Vector3.UP,yaw).scaled_local(scale_),at)
	add_child(node)
	return node

func nearest_road_distance(at: Vector3) -> float:
	var result := INF
	var p := Vector2(at.x,at.z)
	for i in route.points.size():
		var a := route.points[i]
		var b := route.points[(i+1)%route.points.size()]
		result = minf(result,p.distance_to(Geometry2D.get_closest_point_to_segment(p,Vector2(a.x,a.z),Vector2(b.x,b.z))))
	return result

func island_site(fraction: float, lane: float, radius: float, id: String) -> Vector3:
	var at := route.pose(route.length*fraction,lane).origin-Vector3.UP*1.5
	for offset in range(0,100,5):
		at = route.pose(route.length*fraction,lane+signf(lane)*offset).origin-Vector3.UP*1.5
		if nearest_road_distance(at)>radius+track.definition.road_width*.5+2:
			placements.append({"id":id,"at":at,"radius":radius,"clearance":nearest_road_distance(at)-radius})
			return at
	push_error("Could not place island safely: "+id)
	return at

func _landmarks() -> void:
	var palace_at := island_site(.51,-42,29,"observatory")
	batch("garden_island",palace_at,Vector3(1.48,1.12,1.48),0,3)
	var palace := instance("observatory_palace",palace_at+Vector3.UP*.50,Vector3.ONE*1.30, 2.20)
	palace.name = "ObservatoryPalace"
	# Compatibility markers used by scene contracts remain on TrackWorld.
	var marker := Marker3D.new()
	marker.name = "Observatory"
	track.add_child(marker)
	marker.position = palace_at
	var island_marker := Marker3D.new()
	island_marker.name = "FloatingIsland"
	track.add_child(island_marker)
	island_marker.position = palace_at
	_waterfall(palace_at+Vector3(7,0,23),1.25)
	for j in 12:
		var a := j*TAU/12
		var at := palace_at+Vector3(sin(a)*23,1.56,cos(a)*21)
		batch("shrub_flower",at,Vector3.ONE*1.25,a,3)
		if j%2==0: batch("tree_cypress",at,Vector3(1.0,1.25,1.0),a,3)
	for g in 3:
		var at := island_site(.62+g*.05,-38,21,"garden%d"%g)
		batch("garden_island",at,Vector3(1.12,.8,1.12),.2*g,4)
		batch("pavilion",at+Vector3(0,.38,0),Vector3.ONE,.4*g,4)
		for j in (5 if profile.decorations<=12 else 9):
			var a := j*2.4+g
			var point := at+Vector3(sin(a)*12,.40,cos(a)*10)
			batch("tree_blossom" if (j+g)%3 else "tree_sage",point,Vector3.ONE*(.9+(j%3)*.12),a,4)
			batch("shrub_flower",point+Vector3(2,0,1),Vector3.ONE*1.3,a,4)
	for i in 3:
		var at := island_site(.77+i*.027,32,11,"windmill%d"%i)
		batch("garden_island",at,Vector3(.55,.65,.55),i,5)
		var pose := route.pose(route.length*(.77+i*.027),32)
		var yaw := pose.basis.get_euler().y
		batch("windmill_tower",at+Vector3.UP*.30,Vector3.ONE,yaw,5)
		var rotor := instance("windmill_rotor",at+Vector3.UP*8.8-pose.basis.z*2.0,Vector3.ONE,yaw)
		rotors.append(rotor)
		for j in 5: batch("shrub_flower",at+Vector3(sin(j*2.4)*6,.32,cos(j*2.4)*6),Vector3.ONE*1.5,j,5)
	# Start and returning view share a readable pair of celebration towers, outside the road.
	for side in [-1,1]:
		var at := island_site(.015,side*26,12,"start%d"%side)
		batch("garden_island",at,Vector3(.6,.55,.6),0,0)
		batch("pavilion",at+Vector3.UP*.26,Vector3.ONE*1.4,0,0)
		_flag(at+Vector3(0,12.0,0),0,0)
	var ship_at := island_site(.34,90,15,"airship")+Vector3.UP*38
	airship = instance("airship",ship_at,Vector3.ONE*1.2,.25)
	airship.name = "Airship"
	ship_origin = ship_at

func _roadside(begin: int = 0, end: int = 192) -> void:
	var intervals := [0.0,.10,.28,.42,.60,.75,.88,1.0]
	for i in range(begin, mini(end, track.points.size())):
		var fraction := float(i)/track.points.size()
		var sector := 0
		for s in 7:
			if fraction>=intervals[s]: sector=s
		for side in [-1.0,1.0]:
			var pose := route.pose(route.distances[i],side*(track.definition.road_width*.5+1.5))
			var at := pose.origin-Vector3.UP*.52
			var yaw := pose.basis.get_euler().y
			if i%6==0: batch("pier_cap",at-pose.basis.x*side*1.5,Vector3.ONE,yaw,sector)
			var flower_zone := sector in [0,1,3,4,6]
			var stride := 10 if profile.decorations<=12 else (4 if flower_zone else 12)
			if i%stride==2:
				var plant_id := "shrub_flower" if flower_zone else "shrub_green"
				var plant_scale := .80 if flower_zone else .70
				var bounds := mesh_for(plant_id).get_aabb()
				var extent := Vector2(maxf(absf(bounds.position.x),absf(bounds.end.x)),maxf(absf(bounds.position.z),absf(bounds.end.z)))
				var radius := maxf(extent.length()*plant_scale,1.35*.8)
				var flower_pose := route.pose(route.distances[i],side*(track.definition.road_width*.5+radius+.65))
				var flower_at := flower_pose.origin+Vector3.UP*.30
				var edge_pose := route.pose(route.distances[i],side*track.definition.road_width*.5)
				batch("flower_bracket",edge_pose.origin,Vector3((radius+1.40)/2.6,1,1),yaw+(PI if side<0 else 0.0),sector)
				roadside_clearances.append(nearest_road_distance(flower_at)-radius-track.definition.road_width*.5)
				batch("planter",flower_at,Vector3.ONE*.8,yaw,sector)
				batch(plant_id,flower_at+Vector3.UP*.90,Vector3.ONE*plant_scale,yaw+float(i%3)*.2,sector)
			if i%16==0: _flag(at+Vector3.UP*.3,yaw,sector)

func _flag(at: Vector3, yaw: float, sector: int) -> void:
	var pole := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius=.075
	cylinder.bottom_radius=.1
	cylinder.height=5
	cylinder.radial_segments=8
	pole.mesh=cylinder
	pole.visibility_range_end=220.0
	pole.visibility_range_end_margin=30.0
	if not profile.shadows: pole.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color=Color("d9b365")
	mat.metallic=.3
	pole.material_override=mat
	pole.position=at+Vector3.UP*2.5
	sectors[sector].add_child(pole)
	var flag := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.orientation=PlaneMesh.FACE_Z
	plane.size=Vector2(1.35,2.15)
	plane.subdivide_width=3
	plane.subdivide_depth=7
	flag.mesh=plane
	flag.visibility_range_end=220.0
	flag.visibility_range_end_margin=30.0
	flag.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cloth := ShaderMaterial.new()
	cloth.shader=load("res://assets/shaders/cloud_banner.gdshader")
	cloth.set_shader_parameter("movement",.3 if profile.decorations<=12 else 1.0)
	cloth.set_shader_parameter("banner_color",Color("df9dac") if sector==4 else Color("248c9d"))
	banners.append(cloth)
	flag.material_override=cloth
	flag.position=at+Vector3.UP*3.6+Basis(Vector3.UP,yaw).x*.68
	flag.rotation.y=yaw
	sectors[sector].add_child(flag)

func _clouds() -> void:
	var count := int(profile.decorations)
	for i in count*3:
		var a := i*2.39996
		var fraction := float(i%count)/count
		var lane: float = [-55.0,62.0,125.0][i/count]
		var at := route.pose(route.length*fraction,lane+sin(a)*15).origin
		at.y = -22.0-float(i/count)*16+sin(a)*3
		var scale_ := 1.3+(i%3)*.22
		batch("cloud_%d"%(i%3),at,Vector3(scale_*1.6,scale_,scale_*1.4),a,int(fraction*7)%7)
	# Broken, low banks leave islands and bridges readable against the sky.
	# Raised isolated cloud towers supply depth without making a wall around the lap.
	for i in 24:
		var a := i*TAU/24
		var radius := 465.0+sin(i*2.3)*55.0
		batch("cloud_%d"%(i%3),Vector3(sin(a)*radius,-40+sin(i*1.7)*8,cos(a)*radius),Vector3(3.8+(i%3)*.4,1.1+(i%4)*.16,3.5),a,i%7)
		if i%4==1:
			batch("cloud_%d"%((i+1)%3),Vector3(sin(a)*(radius+55),-12,cos(a)*(radius+55)),Vector3(1.4,2.3,1.5),a,i%7)
	var marker := Marker3D.new()
	marker.name="CloudSea"
	track.add_child(marker)

func _distant_city() -> void:
	# Compose two skyline islands in the summit departure vista, beyond the outer rail.
	for i in 2:
		var at := island_site(.54+i*.01,175+i*105,25,"summit_vista%d"%i)
		at.y = 19.0-i*8.0
		batch("garden_island",at,Vector3(1.25,.9,1.25),.5+i,3)
		batch("cloud_1",at-Vector3(10,29,5),Vector3(2.2,1.5,1.8),i,3)
		batch("observatory_palace" if i==0 else "pavilion",at+Vector3.UP*.40,Vector3.ONE*(.72 if i==0 else 2.2),.7+i,3)
		for j in 4:
			batch("tree_cypress",at+Vector3(sin(j*1.7)*16,.44,cos(j*1.7)*13),Vector3.ONE*1.3,j,3)
		_waterfall(at+Vector3(8,0,15),.9)
	for i in (4 if profile.decorations<=12 else 7):
		var at := island_site(.08+i*.127,145 if i%2 else -150,28,"distant%d"%i)-Vector3.UP*8
		batch("garden_island",at,Vector3(1.5,.9,1.5),i,i%7)
		if i%3==1:
			batch("observatory_palace",at+Vector3.UP*.6,Vector3.ONE*.65,i,i%7)
		else:
			batch("pavilion",at+Vector3.UP*.40,Vector3.ONE*(1.4+i%2*.4),i,i%7)
			batch("pavilion",at+Vector3(12,.44,7),Vector3.ONE*.8,i+.7,i%7)
		if i%2==1: _waterfall(at+Vector3(8,0,22),1.0)
		for j in 3: batch("tree_sage",at+Vector3(sin(j*2.4)*17,.44,cos(j*2.4)*15),Vector3.ONE*1.5,j,i%7)

func _waterfall(at: Vector3, scale_: float) -> void:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.orientation=PlaneMesh.FACE_Z
	plane.size=Vector2(5*scale_,29*scale_)
	plane.subdivide_width=4
	plane.subdivide_depth=12
	node.mesh=plane
	node.position=at-Vector3.UP*14.5*scale_
	var material_ := ShaderMaterial.new()
	material_.shader=load("res://assets/shaders/waterfall.gdshader")
	node.material_override=material_
	water_materials.append(material_)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	batch("cloud_1",at-Vector3.UP*29*scale_,Vector3(.25,.12,.20)*scale_,0,3)

func _process(delta: float) -> void:
	clock+=delta
	for rotor in rotors: rotor.rotate_object_local(Vector3.FORWARD,delta*.30)
	if airship:
		airship.position=ship_origin+Vector3(sin(clock*.045)*20,sin(clock*.21)*.8,cos(clock*.045)*8)
	for material_ in banners: material_.set_shader_parameter("elapsed",clock)
	for material_ in water_materials: material_.set_shader_parameter("elapsed",clock)
