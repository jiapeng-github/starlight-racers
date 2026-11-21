class_name AuroraScenery
extends Node3D
## Original Blender kit, batched by asset and sector. Decoration never changes grip.
const KIT := "res://assets/models/aurora_snowland/"
const REFINED_KIT := "res://assets/models/aurora_refined/"
var track: AuroraWorld
var route: RaceRoute
var profile: Dictionary
var assets: Dictionary = {}
var batches: Dictionary = {}
var sectors: Array[Node3D] = []
var placements: Array[Dictionary] = []
var roadside_clearances: Array[float] = []
var loaded_assets := 0
var shared_atlas: Material
var shared_materials: Dictionary = {}

func build(world: AuroraWorld, quality: Dictionary) -> void:
	var queue := SceneBuildQueue.new()
	queue_build(queue, world, quality)
	queue.run()

func queue_build(queue: SceneBuildQueue, world: AuroraWorld, quality: Dictionary) -> void:
	queue.add("布置极光雪境", _prepare.bind(world, quality))
	for begin in range(0, 256, 12):
		queue.add("装点雪松森林", _forests.bind(begin, mini(begin + 12, 256)))
	queue.add("点亮雪村暖灯", _village)
	queue.add("塑造蓝冰峡谷", _ice_valley)
	var cave := AuroraIceCave.new()
	cave.name = "SculptedIceCave"
	add_child(cave)
	cave.queue_build(queue, world)
	queue.add("布置山脊信标", _landmarks)
	queue.add("铺开远方雪山", _distant_mountains)
	for sector in 8: queue.add("装点雪境风景", _flush_sector.bind(sector))
	queue.add("完成雪境风景", func(): batches.clear())

func _prepare(world: AuroraWorld, quality: Dictionary) -> void:
	track = world
	route = world.route
	profile = quality
	for i in 8:
		var sector := Node3D.new()
		sector.name = "Sector%d"%i
		add_child(sector)
		sectors.append(sector)

func _collect(node: Node3D, transform_: Transform3D, result: Array) -> void:
	var local := transform_*node.transform
	if node is MeshInstance3D:
		# Each GLB embeds the same atlas; share one runtime material and texture set.
		for surface in node.mesh.get_surface_count():
			var mat: Material = node.mesh.surface_get_material(surface)
			if mat and mat.resource_name in ["AuroraSharedAtlas","AuroraMountainAtlas"]:
				if not shared_materials.has(mat.resource_name): shared_materials[mat.resource_name] = mat
				if mat.resource_name == "AuroraMountainAtlas" and mat is BaseMaterial3D:
					mat.vertex_color_use_as_albedo = true
				if mat.resource_name == "AuroraSharedAtlas" and mat is BaseMaterial3D:
					# Keep the atlas' amber lamps golden instead of clipping to white.
					mat.emission_energy_multiplier = .65
				if mat.resource_name == "AuroraSharedAtlas": shared_atlas = shared_materials[mat.resource_name]
				node.mesh.surface_set_material(surface,shared_materials[mat.resource_name])
		result.append({"mesh":node.mesh,"transform":local})
	for child in node.get_children():
		if child is Node3D: _collect(child,local,result)

func _asset(id: String) -> Array:
	if not assets.has(id):
		var path := (REFINED_KIT if id.begins_with("mountain_massif") else KIT)+id+".glb"
		# A1 graybox can be driven before the optional visual kit has been imported.
		if not FileAccess.file_exists(path+".import") or not ResourceLoader.exists(path): return []
		var source: Node3D = load(path).instantiate()
		var result: Array = []
		_collect(source,Transform3D.IDENTITY,result)
		source.free()
		assets[id] = result
		loaded_assets += 1
	return assets[id]

func _batch(id: String, pose: Transform3D, scale_: Vector3 = Vector3.ONE, sector: int = 0, tint: Color = Color.WHITE) -> void:
	var key := id+"_"+str(sector)
	if not batches.has(key): batches[key] = {"id":id,"sector":sector,"poses":[],"colors":[]}
	batches[key].poses.append(pose.scaled_local(scale_))
	batches[key].colors.append(tint)

func _flush() -> void:
	for sector in 8: _flush_sector(sector)
	batches.clear()

func _flush_sector(sector: int) -> void:
	for entry: Dictionary in batches.values():
		if entry.sector != sector: continue
		for part: Dictionary in _asset(entry.id):
			var node := MultiMeshInstance3D.new()
			node.name = entry.id
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.use_colors = entry.id.begins_with("mountain_massif")
			multi.mesh = part.mesh
			multi.instance_count = entry.poses.size()
			for i in multi.instance_count:
				multi.set_instance_transform(i,entry.poses[i]*part.transform)
				if multi.use_colors: multi.set_instance_color(i,entry.colors[i])
			node.multimesh = multi
			if not profile.shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if entry.id.begins_with("snow_pine") or entry.id.begins_with("ice_rock"):
				node.visibility_range_end = 420
				node.visibility_range_end_margin = 45
			sectors[entry.sector].add_child(node)

func nearest_road_distance(at: Vector3) -> float:
	var nearest := INF
	var p := Vector2(at.x,at.z)
	for i in route.points.size():
		var a := route.points[i]
		var b := route.points[(i+1)%route.points.size()]
		nearest = minf(nearest,p.distance_to(Geometry2D.get_closest_point_to_segment(p,Vector2(a.x,a.z),Vector2(b.x,b.z))))
	return nearest

func _site(fraction: float, lane: float, radius: float, id: String, lift: float = 0.0) -> Transform3D:
	var pose := route.pose(route.length*fraction,lane)
	for step in 45:
		pose = route.pose(route.length*fraction,lane+signf(lane)*step*4)
		var clearance := nearest_road_distance(pose.origin)-radius-track.definition.road_width*.5
		if clearance >= 1.5:
			pose.origin.y -= .52
			var d := absf(lane+signf(lane)*step*4)
			if d <= 14: pose.origin.y += lerpf(.4,-.3,clampf((d-9)/5,0,1))
			elif d <= 25: pose.origin.y += lerpf(-.3,-6,(d-14)/11)
			else: pose.origin.y = track.terrain_sample(Vector2(pose.origin.x,pose.origin.z)).at.y
			pose.origin.y += lift
			pose.basis = Basis(Vector3.UP,pose.basis.get_euler().y)
			placements.append({"id":id,"at":pose.origin,"radius":radius,"clearance":clearance})
			roadside_clearances.append(clearance)
			return pose
	push_error("Aurora prop could not clear road: "+id)
	return pose

func _forests(begin: int = 0, end: int = 256) -> void:
	for i in range(begin, mini(end, track.points.size()), 3):
		var variant := int(i/3)
		var f := float(i)/track.points.size()
		var sector := track.sector_index(f)
		for side in [-1.0,1.0]:
			# Dense firs frame the woodland; the ridge deliberately opens up.
			if sector in [3,5] and i%9 != 0: continue
			var scale_ := .74+float(i%5)*.09
			var lane: float = side*(15.5+float(variant%3)*2)
			var pose := _site(f,lane,3.8*scale_,"pine")
			pose.basis = Basis(Vector3.UP,float(i)*2.399+side)
			_batch("snow_pine_%d"%(int(i/3)%3),pose,Vector3.ONE*scale_,sector)
			if sector in [0,1,6,7] and i%6 == 0:
				var grove := _site(f,side*(34+float(i%4)*3),3.8,"grove")
				grove.basis = Basis(Vector3.UP,i*.7)
				_batch("snow_pine_%d"%((variant+1)%3),grove,Vector3.ONE,sector)
		if i%12 == 0:
			for side in [-1.0,1.0]:
				var pose := _site(f,side*9.2,.45,"lantern")
				_batch("snow_lantern",pose,Vector3.ONE,sector)
		if i%9 == 0:
			var pose := _site(f,12.5 if i%2 else -12.5,2.4,"ice_shard")
			pose.basis = Basis(Vector3.UP,i*.81)
			_batch("ice_rock_%d"%(int(i/9)%3),pose,Vector3.ONE*.48,sector)

func _village() -> void:
	for item in [[.015,-25.0],[.04,27.0],[.07,-28.0],[.91,28.0],[.94,-25.0],[.975,30.0]]:
		var f: float = item[0]
		var lane: float = item[1]
		var pose := _site(f,lane,8,"cabin")
		# Village houses sit on broad snow terraces at road level, not in the valley.
		pose.origin.y = route.pose(route.length*f).origin.y-2.0
		pose.basis = Basis(Vector3.UP,pose.basis.get_euler().y+(PI*.5 if lane>0 else -PI*.5))
		_batch("cabin_0" if lane<0 else "cabin_1",pose,Vector3.ONE,track.sector_index(f))
		# Broader snow footing joins the house to the snow shoulder.
		var base := pose
		base.origin.y -= 7.0
		_batch("snowbank_tall",base,Vector3(2.1,3.6,5.0),track.sector_index(f))
		if f < .05:
			var light := OmniLight3D.new()
			light.name = "VillageWindowGlow"
			light.position = pose.origin-pose.basis.z*4.0+Vector3.UP*3.0
			light.light_color = Color("ffbc6b")
			light.light_energy = 1.0
			light.omni_range = 15
			light.omni_attenuation = 1.4
			light.shadow_enabled = false
			add_child(light)
	var gate := route.pose(0)
	gate.origin.y -= .52
	gate.basis = Basis(Vector3.UP,gate.basis.get_euler().y)
	_batch("start_gate",gate,Vector3.ONE,0)
	var marker := Marker3D.new()
	marker.name = "SnowVillage"
	marker.position = gate.origin
	track.add_child(marker)

func _ice_valley() -> void:
	for i in 10:
		var f := .25+float(i)*.022
		for side in [-1.0,1.0]:
			if side<0 and i%3==0: continue
			var scale_ := 1.1+float(i%3)*.25
			var pose := _site(f,side*21,6*scale_,"ice_cliff",-.5)
			pose.basis = Basis(Vector3.UP,i*1.71)
			_batch("ice_rock_%d"%(i%3),pose,Vector3(scale_,scale_*1.4,scale_),track.sector_index(f))
	var marker := Marker3D.new()
	marker.name = "AuroraIceTunnel"
	marker.position = route.pose(route.length*.525).origin
	track.add_child(marker)

func _landmarks() -> void:
	var summit := _site(.67,-42,8,"ridge_beacon")
	_batch("ridge_beacon",summit,Vector3.ONE*1.4,5)
	var base := summit
	base.origin.y -= 4
	_batch("ice_rock_2",base,Vector3(2.4,1.5,2.4),5)
	var marker := Marker3D.new()
	marker.name = "AuroraBeacon"
	marker.position = summit.origin+Vector3.UP*8
	track.add_child(marker)
	# Route-facing signs warn ahead of the most sustained turns.
	for f in [.085,.20,.31,.41,.66,.74,.83]:
		var pose := _site(f,9.4,2.0,"direction_sign")
		var ahead := route.pose(route.length*f+35).origin
		var turn_right := pose.basis.x.dot(ahead-route.pose(route.length*f).origin)>0
		pose.basis = Basis(Vector3.UP,pose.basis.get_euler().y+PI)
		_batch("direction_sign",pose,Vector3(-1 if turn_right else 1,1,1),track.sector_index(f))
	for i in 6:
		var pose := _site(.59+i*.016,23,2.5,"ice_pillar")
		_batch("ice_pillar",pose,Vector3.ONE*(.8+float(i%2)*.25),5)

func _distant_mountains() -> void:
	# Overlapping ranges rather than isolated cones. The distant layer leaves room
	# for the aurora, while the staggered inner ridges give the valley parallax.
	# Every massif stays well outside the drivable loop and has no collision.
	for i in 15:
		var angle := TAU*float(i)/15.0 + .13
		var radius := 680.0+sin(i*1.71)*48.0
		var position_ := Vector3(sin(angle)*radius,-52.0,cos(angle)*radius)
		var pose := Transform3D(Basis(Vector3.UP,angle+.42+sin(i*2.1)*.4),position_)
		var width := 1.35+float(i%3)*.13
		var height := 1.30 if i in [3,9] else .80+float(i%4)*.10
		_batch("mountain_massif_%d"%(i%3),pose,Vector3(width,height,width),i%8,Color(.83,.82,1.0))
	for i in 9:
		var angle := TAU*float(i)/9.0-.16
		var radius := 485.0+sin(i*2.37)*35.0
		var position_ := Vector3(sin(angle)*radius,-44.0,cos(angle)*radius)
		var pose := Transform3D(Basis(Vector3.UP,angle+1.1+float(i%3)*.37),position_)
		var width := .83+float(i%3)*.10
		_batch("mountain_massif_%d"%((i+1)%3),pose,Vector3(width,.74+float(i%4)*.10,width),i%8,Color(.98,.97,1.0))
