class_name AuroraIceCave
extends Node3D
## A continuous glacier bored through a snowy ridge, rather than repeated arches.
## All geometry is decorative. The protected 24 m x 11 m corridor stays empty;
## the original 14 m road, its collision and the driving camera remain untouched.

const START_SAMPLE := 128
const END_SAMPLE := 142
const LENGTH_SEGMENTS := 48
const PROFILE_SEGMENTS := 48
const PORTAL_LAYERS := 8
const PROTECTED_HALF_WIDTH := 12.0
const PROTECTED_HEIGHT := 11.0
const INNER_PROFILE := [
	Vector2(-14.0,-5.0), Vector2(-14.0,3.0), Vector2(-14.5,8.0),
	Vector2(-13.6,12.0), Vector2(-11.4,15.7), Vector2(-8.5,18.2),
	Vector2(-5.3,20.2), Vector2(-1.5,21.1), Vector2(2.7,20.6),
	Vector2(6.8,19.5), Vector2(10.0,17.0), Vector2(12.5,13.2),
	Vector2(14.1,8.7), Vector2(14.6,3.0), Vector2(14.6,-5.0)]

var track: AuroraWorld
var start_distance := 0.0
var end_distance := 0.0
var triangle_count := 0
var clearance_samples: Array[Dictionary] = []
var geometry_summary: Dictionary = {}
var ice_material: ShaderMaterial
var _profile: PackedVector2Array
var _profile_lengths := PackedFloat32Array()
var _outer_cache: Dictionary = {}
var _pose_cache: Dictionary = {}

func build(world: AuroraWorld) -> void:
	var queue := SceneBuildQueue.new()
	queue_build(queue, world)
	queue.run()

func queue_build(queue: SceneBuildQueue, world: AuroraWorld) -> void:
	queue.add("雕琢水晶冰洞", _prepare.bind(world))
	_queue_glacier(queue)
	queue.add("雕琢冰洞入口", _entrance_and_exit)
	queue.add("铺上柔软积雪", _snow_cap)
	queue.add("点亮蓝色冰晶", _embedded_crystals)
	queue.add("点亮洞内暖灯", _wayfinding_lights)
	queue.add("完成冰洞", _finish_geometry)

func _prepare(world: AuroraWorld) -> void:
	track = world
	start_distance = track.route.distances[START_SAMPLE]
	end_distance = track.route.distances[END_SAMPLE]
	ice_material = ShaderMaterial.new()
	ice_material.shader = load("res://assets/shaders/aurora/ice.gdshader")
	_make_profile()

func _finish_geometry() -> void:
	var outer_width := 0.0
	var outer_peak := 0.0
	for section: Vector2 in _outer_cache.values():
		outer_width = maxf(outer_width,absf(section.x))
		outer_peak = maxf(outer_peak,section.y)
	geometry_summary = {
		"start_distance":start_distance,"end_distance":end_distance,
		"length_m":end_distance-start_distance,"triangles":triangle_count,
		"protected_half_width_m":PROTECTED_HALF_WIDTH,
		"protected_height_m":PROTECTED_HEIGHT,"profile_rings":LENGTH_SEGMENTS+1,
		"continuous_shell":true,"transparent_materials":0,"shadowed_lights":0,
		"local_lights":2,"clearance_samples":clearance_samples.size(),
		"outer_max_half_width_m":outer_width,"outer_peak_above_road_m":outer_peak,
		"outer_base_below_terrain_m":2.3}
	set_meta("geometry_summary",geometry_summary)

func _make_profile() -> void:
	# Catmull-Rom rounds the authored glacier cross-section before equal-distance
	# sampling. Merely increasing a linear profile's segments kept its corners.
	var curve := PackedVector2Array()
	for k in INNER_PROFILE.size()-1:
		for step in 10:
			curve.append(INNER_PROFILE[k].cubic_interpolate(INNER_PROFILE[k+1],INNER_PROFILE[maxi(k-1,0)],INNER_PROFILE[mini(k+2,INNER_PROFILE.size()-1)],float(step)/10.0))
	curve.append(INNER_PROFILE[-1])
	var lengths: Array[float] = [0.0]
	for i in curve.size()-1:
		lengths.append(lengths[-1]+curve[i].distance_to(curve[i+1]))
	for i in PROFILE_SEGMENTS+1:
		var distance := lengths[-1]*float(i)/PROFILE_SEGMENTS
		for k in lengths.size()-1:
			if distance <= lengths[k+1]+0.001:
				_profile.append(curve[k].lerp(curve[k+1],clampf((distance-lengths[k])/(lengths[k+1]-lengths[k]),0,1)))
				_profile_lengths.append(distance)
				break

func _pose(fraction: float) -> Transform3D:
	if _pose_cache.has(fraction): return _pose_cache[fraction]
	var pose := track.route.pose(lerpf(start_distance,end_distance,fraction))
	pose.origin.y -= 0.52
	# Keep cross-sections upright on the rising/falling road; banking the walls
	# would reduce the camera clearance on the inside of the bend.
	pose.basis = Basis(Vector3.UP,pose.basis.get_euler().y)
	_pose_cache[fraction] = pose
	return pose

func _inner(fraction: float, k: int) -> Vector2:
	var p := _profile[k]
	var u := float(k)/PROFILE_SEGMENTS
	var shape := sin(fraction*8.7+u*4.1)*0.34+sin(fraction*19.3-u*8.2)*0.21
	var middle := sin(PI*fraction)
	# Long glacial folds replace the alternating per-ring dents. Small crystal
	# ridges remain in the silhouette without a triangulated saw-tooth surface.
	var crystalline := sin(u*29.0+sin(fraction*5.0)*.7)*.88+sin(u*51.0-fraction*5.0)*.23
	# Only move low walls outwards. Roof variation stays well above the corridor.
	p.x += signf(p.x)*(0.64+shape*0.36+middle*0.7+crystalline*0.7)
	if p.y>0:
		p.y *= lerpf(0.86,0.94,middle)
	p.y += sin(PI*u)*(shape+middle*1.4+crystalline*1.15)
	return p

func _outer(fraction: float, k: int) -> Vector2:
	var key := Vector2(fraction,k)
	if _outer_cache.has(key):
		return _outer_cache[key]
	var u := float(k)/PROFILE_SEGMENTS
	# The cave is cut into a whole ridge. Its footprint spreads into the terrain
	# instead of repeating the near-vertical tunnel profile on the outside.
	# The summit sits beyond the midpoint, with unequal windward/leeward slopes.
	var mountain := exp(-pow((fraction-.61)/.29,2.0))
	var width := 35.0+mountain*14.0+sin(fraction*7.4)*2.3
	var crest := maxf(0.0,sin(PI*u))
	var x := -cos(PI*u)*width+crest*(5.5+mountain*4.0)
	x += sin(fraction*12.0+u*8.0)*crest*.8
	var pose := _pose(fraction)
	var at := pose.origin+pose.basis.x*x
	var ground: float = track.terrain_sample(Vector2(at.x,at.z)).at.y-pose.origin.y-2.3
	var summit := 29.5+mountain*24.0+sin(fraction*10.2)*2.0
	var height := lerpf(ground,summit,pow(crest,1.45))
	height += sin(u*13.0+fraction*7.3)*crest*1.6
	# Unequal rounded shoulders break the silhouette of a perfect tunnel dome.
	var right_ridge := (u-.65)/.14
	var left_shoulder := (u-.29)/.15
	height += crest*(exp(-right_ridge*right_ridge)*7.0+exp(-left_shoulder*left_shoulder)*3.0)
	var p := Vector2(x,height)
	_outer_cache[key] = p
	return p

func _position(fraction: float, cross_section: Vector2, advance: float = 0.0) -> Vector3:
	var pose := _pose(fraction)
	return pose.origin+pose.basis.x*cross_section.x+Vector3.UP*cross_section.y-pose.basis.z*advance

func _surface(smooth: bool = false) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0 if smooth else -1)
	return surface

func _vertex(st: SurfaceTool, point: Vector3, uv: Vector2, tint: Color) -> void:
	st.set_uv(uv)
	st.set_color(tint)
	st.add_vertex(point)

func _quad(st: SurfaceTool, a: Vector3,b: Vector3,c: Vector3,d: Vector3,uv_a: Vector2,uv_b: Vector2,uv_c: Vector2,uv_d: Vector2,tint: Color = Color(0.5,0.0,0.0)) -> void:
	_vertex(st,a,uv_a,tint)
	_vertex(st,b,uv_b,tint)
	_vertex(st,c,uv_c,tint)
	_vertex(st,b,uv_b,tint)
	_vertex(st,d,uv_d,tint)
	_vertex(st,c,uv_c,tint)
	triangle_count += 2

func _finish(st: SurfaceTool, label: String, material: Material, smooth: bool = true, authored_normals: bool = false) -> MeshInstance3D:
	if smooth:
		st.index()
	if not authored_normals: st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = st.commit()
	if authored_normals:
		# Joined snow cornices and circular crystal seams share positions but can
		# carry different UVs. Weld only their normals, preserving those UV seams.
		var arrays: Array = node.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var sums: Dictionary = {}
		var keys: Array[Vector3i] = []
		for i in vertices.size():
			var p := vertices[i]
			var key := Vector3i(roundi(p.x*10000.0),roundi(p.y*10000.0),roundi(p.z*10000.0))
			keys.append(key)
			sums[key] = sums.get(key,Vector3.ZERO)+normals[i]
		for i in vertices.size(): normals[i] = (sums[keys[i]] as Vector3).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
		var welded := ArrayMesh.new()
		welded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		node.mesh = welded
	node.material_override = material
	add_child(node)
	return node

func _grid(st: SurfaceTool, positions: PackedVector3Array, uvs: PackedVector2Array, colors: PackedColorArray, rows: int, columns: int, normal_sign: float = 1.0, closed_columns: bool = false) -> void:
	# Normals are calculated from neighbouring positions, not disconnected UV /
	# colour corners. This stays smooth even where material attributes differ.
	var normals := PackedVector3Array()
	for row in rows:
		for column in columns:
			var along := positions[mini(row+1,rows-1)*columns+column]-positions[maxi(row-1,0)*columns+column]
			var before := maxi(column-1,0)
			var after := mini(column+1,columns-1)
			if closed_columns and column in [0,columns-1]:
				before = columns-2
				after = 1
			var across := positions[row*columns+after]-positions[row*columns+before]
			normals.append(along.cross(across).normalized()*normal_sign)
	for row in rows-1:
		for column in columns-1:
			var a := row*columns+column
			var b := a+1
			var c := a+columns
			var d := c+1
			var indices := [a,b,c,b,d,c] if normal_sign>0 else [a,c,b,b,c,d]
			for index: int in indices:
				st.set_normal(normals[index])
				_vertex(st,positions[index],uvs[index],colors[index])
			triangle_count += 2

func _continuous_glacier() -> void:
	var queue := SceneBuildQueue.new()
	_queue_glacier(queue)
	queue.run()

func _queue_glacier(queue: SceneBuildQueue) -> void:
	var buffers := {"inside":PackedVector3Array(),"outside":PackedVector3Array(),"uvs":PackedVector2Array(),"colors":PackedColorArray(),"outer_colors":PackedColorArray()}
	for begin in range(0, LENGTH_SEGMENTS + 1, 7):
		queue.add("塑造通透冰层", _glacier_rows.bind(buffers, begin, mini(begin + 7, LENGTH_SEGMENTS + 1)))
	queue.add("完成冰洞内壁", _glacier_finish.bind(buffers, false))
	queue.add("完成冰川山体", _glacier_finish.bind(buffers, true))

func _glacier_rows(buffers: Dictionary, begin: int, end: int) -> void:
	var inside: PackedVector3Array = buffers.inside
	var outside: PackedVector3Array = buffers.outside
	var uvs: PackedVector2Array = buffers.uvs
	var colors: PackedColorArray = buffers.colors
	var outer_colors: PackedColorArray = buffers.outer_colors
	for i in range(begin, end):
		var fraction := float(i)/LENGTH_SEGMENTS
		for k in PROFILE_SEGMENTS+1:
			var u := float(k)/PROFILE_SEGMENTS
			var p := _inner(fraction,k)
			inside.append(_position(fraction,p))
			outside.append(_position(fraction,_outer(fraction,k)))
			uvs.append(Vector2(fraction*(end_distance-start_distance),_profile_lengths[k]))
			# Continuous colour attributes avoid hard square patches at mesh cells.
			colors.append(Color(.35+.12*sin(fraction*7.1+u*8.0),.12*(1.0-smoothstep(0.0,5.0,p.y)),clampf(p.y/21,0,1)))
			outer_colors.append(Color(.38,.08,clampf(p.y/24,0,1)))
			clearance_samples.append({"fraction":fraction,"lateral":p.x,"height":p.y,"world":_position(fraction,p),"kind":"inner_shell"})
	buffers.inside = inside
	buffers.outside = outside
	buffers.uvs = uvs
	buffers.colors = colors
	buffers.outer_colors = outer_colors

func _glacier_finish(buffers: Dictionary, outside: bool) -> void:
	var surface := _surface(true)
	_grid(surface, buffers.outside if outside else buffers.inside, buffers.uvs, buffers.outer_colors if outside else buffers.colors, LENGTH_SEGMENTS+1, PROFILE_SEGMENTS+1, -1.0 if outside else 1.0)
	_finish(surface, "GlacierOuterMass" if outside else "ContinuousIceCave", ice_material, true, true)

func _entrance_and_exit() -> void:
	var portal := _surface(true)
	for end: float in [0.0,1.0]:
		var direction := -1.0 if end<0.5 else 1.0
		var positions := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		for ring in PORTAL_LAYERS+1:
			var r := float(ring)/PORTAL_LAYERS
			for k in PROFILE_SEGMENTS+1:
				var u := float(k)/PROFILE_SEGMENTS
				var p := _inner(end,k).lerp(_outer(end,k),r)
				# Recess gently between the inner and outer shell. Both boundaries
				# meet exactly; the previous per-quad depth offsets left small gaps.
				var depth := direction*sin(PI*r)*(1.6+.40*sin(u*13.0+end*3.0))
				positions.append(_position(end,p,depth))
				uvs.append(Vector2(p.x,p.y))
				colors.append(Color(.48+.13*sin(u*9.0+r*3.0),.04+.12*r,clampf(p.y/24,0,1)))
		_grid(portal,positions,uvs,colors,PORTAL_LAYERS+1,PROFILE_SEGMENTS+1,direction)
	_finish(portal,"SculptedGlacierPortals",ice_material,true,true)

func _snow_cross(fraction: float, k: int) -> Vector2:
	var p := _outer(fraction,k)
	var u := float(k)/PROFILE_SEGMENTS
	var drift := .5+.5*sin(fraction*11.0+u*7.0)
	p.x += signf(p.x)*(.38+.28*sin(fraction*8.0+u*13.0))
	p.y += .85+1.8*pow(sin(PI*u),2.0)+.80*drift
	p.y += pow(sin(PI*u),2.0)*(.60+.60*sin(u*17.0+fraction*6.0))
	return p

func _snow_cap() -> void:
	var snow := _surface(true)
	var positions := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for i in LENGTH_SEGMENTS+1:
		var f := float(i)/LENGTH_SEGMENTS
		for k in range(3,PROFILE_SEGMENTS-2):
			positions.append(_position(f,_snow_cross(f,k)))
			uvs.append(Vector2(f*(end_distance-start_distance),_profile_lengths[k]))
			# Steep outer faces shed snow; the roof shader exposes the underlying
			# ice there. The rolled cornice below remains fully snow-covered.
			colors.append(Color(0,0,0))
	_grid(snow,positions,uvs,colors,LENGTH_SEGMENTS+1,PROFILE_SEGMENTS-5,-1.0)
	# Thick, rounded cornices roll from an embedded underside over a scalloped
	# lower edge into the wind-loaded roof. They are real volume, not thin fins.
	const LIP_STEPS := 10
	const FIRST_SNOW := 6
	const LAST_SNOW := PROFILE_SEGMENTS-6
	for end: float in [0.0,1.0]:
		var direction := -1.0 if end<.5 else 1.0
		positions = PackedVector3Array()
		uvs = PackedVector2Array()
		colors = PackedColorArray()
		for row in LIP_STEPS+1:
			var t := float(row)/LIP_STEPS
			for k in range(FIRST_SNOW,LAST_SNOW+1):
				var u := float(k)/PROFILE_SEGMENTS
				var upper := _snow_cross(end,k)
				# A two-to-three-metre cornice follows the roof edge. Measuring its
				# thickness locally avoids an enormous white front-face arch.
				var thickness := 1.3+1.1*pow(.5+.5*sin(u*23.0+end*4.0),2.0)
				var lower := upper-Vector2(signf(upper.x)*.35,thickness)
				# Roll the underside round before rising into the thick snow mass.
				var spread := smoothstep(.18,1.0,t)
				var p := lower.lerp(upper,spread)
				p.y += .65*(1.0-smoothstep(0.0,.18,t))+.90*sin(PI*spread)
				if absf(p.x)<PROTECTED_HALF_WIDTH: p.y = maxf(p.y,PROTECTED_HEIGHT+1.0)
				var depth := direction*(sin(PI*t)*2.15+.16*(1.0-t))*sin(PI*(u-.10)/.80)
				positions.append(_position(end,p,depth))
				uvs.append(Vector2(p.x,p.y))
				colors.append(Color.WHITE)
		_grid(snow,positions,uvs,colors,LIP_STEPS+1,LAST_SNOW-FIRST_SNOW+1,direction)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/aurora/sculpted_snow.gdshader")
	_finish(snow,"WindLoadedGlacierSnow",mat,true,true)

func _crystal(st: SurfaceTool, fraction: float, lane: float, height: float, radius: float, base_height: float, tilt: float) -> void:
	var pose := _pose(fraction)
	var base := pose.origin+pose.basis.x*lane+Vector3.UP*base_height
	var positions := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	const SIDES := 10
	var ring_heights := [0.0,.12,.60,.84,1.0]
	var ring_widths := [.86,1.0,.91,.56,.025]
	for ring in ring_heights.size():
		var t: float = ring_heights[ring]
		for side in SIDES+1:
			var angle := TAU*float(side)/SIDES
			var width: float = radius*ring_widths[ring]
			positions.append(base+Vector3.UP*height*t+pose.basis.x*(cos(angle)*width+tilt*t)-pose.basis.z*(sin(angle)*width+.35*t))
			uvs.append(Vector2(angle*radius,height*t))
			colors.append(Color(.74,.025,t*.65))
	_grid(st,positions,uvs,colors,ring_heights.size(),SIDES+1,-1.0,true)
	clearance_samples.append({"fraction":fraction,"lateral":signf(lane)*(absf(lane)-radius-absf(tilt)),"height":base_height,"world":base,"kind":"crystal"})

func _embedded_crystals() -> void:
	var crystal := _surface(true)
	# Broad vertical prisms at both portals give the glacier a recognisable ice
	# silhouette. They are embedded in the walls, outside the camera corridor.
	for end in [0.0,1.0]:
		for side in [-1.0,1.0]:
			for column in 3:
				var fraction: float = .016+column*.018 if end<.5 else .984-column*.018
				var lane: float = side*(14.7+column*.32)
				_crystal(crystal,fraction,lane,11.8-column*1.7+side*.7,1.35,-.8,side*.36)
	# Small crystals emerge from the outer wall; nothing hangs in the racing view.
	for i in 18:
		var f := 0.025+float(i)/18.0*0.95
		var side := -1.0 if i%2==0 else 1.0
		_crystal(crystal,f,side*(14.3+0.4*sin(i*1.4)),2.8+float(i%4)*0.8,0.62,-0.8,side*.28)
		if i%3==0:
			_crystal(crystal,f+0.009,side*14.8,2.2,0.46,-.65,side*.18)
	_finish(crystal,"WallEmbeddedIceCrystals",ice_material,true,true)

func _wayfinding_lights() -> void:
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color("21445b")
	frame.metallic = .35
	frame.roughness = .5
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("ffd27b")
	glow.emission_enabled = true
	glow.emission = Color("ffb139")
	glow.emission_energy_multiplier = 1.25
	var palette := MeshPalette.new()
	for f in [.06,.40,.75,.96]:
		var pose := _pose(f)
		for side in [-1.0,1.0]:
			var base: Vector3 = pose.origin+pose.basis.x*side*12.8
			palette.batch("cylinder",base+Vector3.UP*.85,Vector3(.21,1.7,.21),frame)
			palette.batch("box",base+Vector3.UP*1.9,Vector3(.47,.57,.47),glow)
			palette.batch("cone",base+Vector3.UP*2.3,Vector3(.73,.32,.73),frame)
			clearance_samples.append({"fraction":f,"lateral":side*12.435,"height":0.0,"world":base,"kind":"lantern"})
	palette.flush(self)
	# Include the instanced lantern geometry in the audit budget as well.
	for child in get_children():
		if child is MultiMeshInstance3D:
			var mesh: Mesh = child.multimesh.mesh
			for surface in mesh.get_surface_count():
				var arrays: Array = mesh.surface_get_arrays(surface)
				var vertices: int = arrays[Mesh.ARRAY_VERTEX].size()
				if arrays[Mesh.ARRAY_INDEX] != null and not arrays[Mesh.ARRAY_INDEX].is_empty():
					vertices = arrays[Mesh.ARRAY_INDEX].size()
				triangle_count += int(vertices/3)*child.multimesh.instance_count
	var cool := OmniLight3D.new()
	cool.name = "SoftBlueIceBounce"
	cool.position = _pose(.34).origin+Vector3.UP*9.0
	cool.light_color = Color("43bdff")
	cool.light_energy = .82
	cool.omni_range = 30.0
	cool.omni_attenuation = 1.8
	cool.shadow_enabled = false
	add_child(cool)
	var warm := OmniLight3D.new()
	warm.name = "WarmExitBounce"
	warm.position = _pose(.89).origin+Vector3.UP*5.0
	warm.light_color = Color("ffbd68")
	warm.light_energy = 1.12
	warm.omni_range = 22.0
	warm.omni_attenuation = 1.8
	warm.shadow_enabled = false
	add_child(warm)
