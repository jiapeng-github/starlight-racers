class_name WorkshopPreview
extends GaragePreview
## Production hybrid garage; the P3 scene is a thin review wrapper.
var review_mode := false
var populate_default_vehicle := true
const PLATES := [Vector2i(1600,1200), Vector2i(1600,900), Vector2i(1600,720)]
const ART := "res://assets/garage_v2/workshop/"
const CONCEPT_BACKDROP := "res://assets/garage_v3/workshop-background.png"
const REFLECTION := ART + "workshop-reflection.exr"
const PLATFORM := ART + "platform-p3.glb"
const DISPLAY_COMET := "res://assets/garage_v2/comet-p1.glb"
var background_image: TextureRect
var environment_settings: Environment
var platform: Node3D
var plate_size := Vector2i.ZERO
var plate_cache: Dictionary = {}
var caption: Label
var review_lights: Array[DirectionalLight3D] = []
var composition_center := -1.0
var composition_scale := 1.0
var hero_rect := Rect2()
var hero_bounds := Rect2()
var _hero_fit_points := PackedVector3Array()

static func entry_resources(vehicle: VehicleDefinition) -> PackedStringArray:
	var paths := PackedStringArray([REFLECTION, PLATFORM])
	if ResourceLoader.exists(CONCEPT_BACKDROP):
		paths.append(CONCEPT_BACKDROP)
	if vehicle != null:
		paths.append(vehicle.visual_scene_path)
		if vehicle.id == Content.vehicles[0].id:
			paths.append(DISPLAY_COMET)
	return paths

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	automatic = false
	var container := SubViewportContainer.new()
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	add_child(container)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	container.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	pivot = Node3D.new()
	world.add_child(pivot)
	camera = Camera3D.new()
	world.add_child(camera)
	var environment := WorldEnvironment.new()
	environment_settings = Environment.new()
	environment_settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment = environment_settings
	world.add_child(environment)
	resized.connect(_fit_camera)
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	environment_settings.background_mode = Environment.BG_COLOR
	environment_settings.background_color = Color(0,0,0,0)
	environment_settings.tonemap_exposure = 1.0
	environment_settings.ambient_light_color = Color("fff2db")
	environment_settings.ambient_light_energy = 0.54
	environment_settings.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var sky := Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = load(REFLECTION)
	sky.sky_material = panorama
	environment_settings.sky = sky
	environment_settings.background_energy_multiplier = 0.55
	_add_light(world, Vector3(-3,6,2), Color(1,.90,.76), 0.52, true)
	_add_light(world, Vector3(4,4,-4), Color(.75,.89,1), 0.30, false)
	_add_light(world, Vector3(-3,3,-5), Color(1,.96,.88), 0.18, false)
	key_light = review_lights[0]
	platform = load(PLATFORM).instantiate()
	world.add_child(platform)
	_calibrate_materials(platform)
	_add_platform_fascia(world)
	_contact(world, Vector2(6.5,6.5), -0.687, 0.38, 0.78)
	background_image = TextureRect.new()
	background_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(background_image)
	move_child(background_image, 0)
	camera.position = Vector3(5.2,2.9,-8.0)
	camera.look_at(Vector3(0,.32,0))
	_fit_camera()
	if populate_default_vehicle:
		select_vehicle(Content.vehicles[0])
	if not review_mode: return
	caption = Label.new()
	caption.position = Vector2(24,20)
	caption.add_theme_color_override("font_color",Color("173c53"))
	caption.add_theme_font_size_override("font_size",20)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	_update_caption()

func _add_light(world: Node3D, at: Vector3, tint: Color, energy: float, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	world.add_child(light)
	light.position = at
	light.look_at(Vector3(0,.3,0))
	light.light_color = tint
	light.light_energy = energy
	light.shadow_enabled = shadow
	light.directional_shadow_max_distance = 20
	light.light_specular = .22
	light.shadow_opacity = .14
	light.shadow_bias = .15
	light.shadow_normal_bias = 1.5
	review_lights.append(light)

func _contact(parent: Node3D, dimensions: Vector2, y: float, opacity: float, inner: float) -> void:
	var node := MeshInstance3D.new()
	node.name = "ContactShadow"
	var mesh := PlaneMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.position.y = y
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/workshop_contact.gdshader")
	material.set_shader_parameter("opacity",opacity)
	material.set_shader_parameter("inner_radius",inner)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func _add_platform_fascia(world: Node3D) -> void:
	# Real curved porcelain and luminous inserts match the concept's presentation stage.
	var fascia := MeshInstance3D.new()
	fascia.name = "PorcelainFascia"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 2.815
	cylinder.bottom_radius = 2.815
	cylinder.height = .16
	cylinder.radial_segments = 128
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	fascia.mesh = cylinder
	fascia.position.y = -.475
	var porcelain := StandardMaterial3D.new()
	porcelain.albedo_color = Color("f4e1bd")
	porcelain.metallic = .12
	porcelain.roughness = .3
	fascia.material_override = porcelain
	world.add_child(fascia)
	var diffuser := StandardMaterial3D.new()
	diffuser.albedo_color = Color("fff0af")
	diffuser.emission_enabled = true
	diffuser.emission = Color("ffe18c")
	diffuser.emission_energy_multiplier = 1.4
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("edbc58")
	brass.metallic = .6
	brass.roughness = .24
	var box := BoxMesh.new()
	box.size = Vector3(.31,.10,.035)
	box.material = brass
	var lens := BoxMesh.new()
	lens.size = Vector3(.27,.065,.012)
	lens.material = diffuser
	var housing_instances := MultiMesh.new()
	housing_instances.transform_format = MultiMesh.TRANSFORM_3D
	housing_instances.mesh = box
	housing_instances.instance_count = 12
	var lens_instances := MultiMesh.new()
	lens_instances.transform_format = MultiMesh.TRANSFORM_3D
	lens_instances.mesh = lens
	lens_instances.instance_count = 12
	for i in 12:
		var angle := TAU*i/12
		var placement := Transform3D(Basis(Vector3.UP,PI*.5-angle),Vector3(cos(angle)*2.827,-.475,sin(angle)*2.827))
		housing_instances.set_instance_transform(i,placement)
		lens_instances.set_instance_transform(i,placement.translated_local(Vector3(0,0,.024)))
	for batch in [housing_instances,lens_instances]:
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		world.add_child(node)

func _fit_camera() -> void:
	if camera == null or background_image == null or size.y < 1: return
	var aspect := size.x / size.y
	if ResourceLoader.exists(CONCEPT_BACKDROP):
		if background_image.texture == null or background_image.texture.resource_path != CONCEPT_BACKDROP:
			background_image.texture = load(CONCEPT_BACKDROP)
		plate_size = background_image.texture.get_size()
	else:
		_load_legacy_plate(aspect)
	if hero_rect.has_area() and is_instance_valid(car):
		_fit_hero()
		return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.frustum_offset = Vector2.ZERO
	camera.v_offset = 0
	# The legacy experiment keeps its original proportional framing.
	var chosen := plate_size
	var cover_scale := maxf(size.x/chosen.x, size.y/chosen.y)
	camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(43.0)/2)*size.y/(chosen.y*cover_scale)))
	camera.h_offset = 2*8.36*tan(deg_to_rad(43.0)/2)*float(chosen.x)/chosen.y*.145
	if composition_center >= 0:
		camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(camera.fov)/2)/composition_scale))
		camera.h_offset = 2*8.36*tan(deg_to_rad(camera.fov)/2)*aspect*(.5-composition_center)

func _load_legacy_plate(aspect: float) -> void:
	var chosen: Vector2i = PLATES[0]
	for dimensions in PLATES:
		if absf(float(dimensions.x)/dimensions.y-aspect) < absf(float(chosen.x)/chosen.y-aspect): chosen = dimensions
	if chosen != plate_size:
		plate_size = chosen
		if not plate_cache.has(chosen):
			plate_cache.clear()
			plate_cache[chosen] = load(ART + "%dx%d-background.png" % [chosen.x,chosen.y])
		background_image.texture = plate_cache[chosen]

## Pixel-space frame for the real podium and vehicle; the background stays edge-to-edge.
func set_hero_rect(rect: Rect2) -> void:
	hero_rect = rect
	_fit_camera()

func _fit_hero() -> void:
	camera.fov = 43
	camera.h_offset = 0
	camera.v_offset = 0
	camera.set_frustum(2*camera.near*tan(deg_to_rad(camera.fov)/2),Vector2.ZERO,camera.near,camera.far)
	if _hero_fit_points.is_empty(): _cache_hero_envelope()
	var points := _hero_fit_points
	var bounds := _projected_bounds(points)
	if not bounds.has_area(): return
	# Shift the lens, not the camera body: the car's viewing angle remains identical.
	for pass_index in 6:
		bounds = _projected_bounds(points)
		var fit := minf(hero_rect.size.x / bounds.size.x, hero_rect.size.y / bounds.size.y)
		camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(camera.fov)/2)/maxf(.1,fit)))
		camera.size = 2*camera.near*tan(deg_to_rad(camera.fov)/2)
		bounds = _projected_bounds(points)
		var error := bounds.get_center()-hero_rect.get_center()
		var units_per_pixel := camera.size/size.y
		camera.frustum_offset += Vector2(error.x,-error.y)*units_per_pixel
	hero_bounds = _projected_bounds(points)

func _cache_hero_envelope() -> void:
	# Fit every viewing angle once per car. Resizing while the child is rotating
	# must not alter zoom or leave another side outside the available stage.
	var candidates := PackedVector3Array()
	for ring_height in [-.70, -.34]:
		for step in 64:
			var angle := TAU*step/64.0
			candidates.append(Vector3(cos(angle)*2.85,ring_height,sin(angle)*2.85))
	var car_points := PackedVector3Array()
	_collect_bounds(car.visual,car_points)
	var inverse_pivot := pivot.global_transform.affine_inverse()
	for point in car_points:
		var local := inverse_pivot*point
		# Circumscribed samples also contain the angles between sample positions.
		var radius := Vector2(local.x,local.z).length()/cos(PI/64.0)
		for step in 64:
			var angle := TAU*step/64.0
			candidates.append(pivot.global_position+Vector3(cos(angle)*radius,local.y,sin(angle)*radius))
	# Perspective zoom and lens shifts preserve extrema with our fixed camera
	# pose. Retain only four support points, keeping subsequent layout cheap.
	var extremes: Array[Vector3] = [candidates[0],candidates[0],candidates[0],candidates[0]]
	var first := camera.unproject_position(candidates[0])
	var limits := Vector4(first.x,first.y,first.x,first.y)
	for point in candidates:
		var screen := camera.unproject_position(point)
		if screen.x < limits.x: limits.x = screen.x; extremes[0] = point
		if screen.y < limits.y: limits.y = screen.y; extremes[1] = point
		if screen.x > limits.z: limits.z = screen.x; extremes[2] = point
		if screen.y > limits.w: limits.w = screen.y; extremes[3] = point
	_hero_fit_points = PackedVector3Array(extremes)

func _collect_bounds(node: Node, points: PackedVector3Array) -> void:
	if node is MeshInstance3D and node.mesh and node.is_visible_in_tree():
		var bounds: AABB = node.get_aabb()
		for corner in 8:
			var at := bounds.position+bounds.size*Vector3(corner&1,(corner>>1)&1,(corner>>2)&1)
			points.append(node.global_transform*at)
	for child in node.get_children(): _collect_bounds(child,points)

func _projected_bounds(points: PackedVector3Array) -> Rect2:
	var bounds := Rect2()
	var first := true
	var logical_scale := size/Vector2(viewport.size)
	for point in points:
		var screen := camera.unproject_position(point)*logical_scale
		if first:
			bounds = Rect2(screen,Vector2.ZERO)
			first = false
		else: bounds = bounds.expand(screen)
	return bounds

func set_composition(center_fraction: float, stage_scale: float) -> void:
	hero_rect = Rect2()
	composition_center = center_fraction
	composition_scale = stage_scale
	_fit_camera()

func select_vehicle(config: VehicleDefinition) -> void:
	_hero_fit_points.clear()
	super.select_vehicle(config)
	# Remove the old contact plane; place the new one exactly above the podium surface.
	for child in car.get_children():
		if child is MeshInstance3D:
			car.remove_child(child)
			child.queue_free()
	if config.id == Content.vehicles[0].id:
		car.remove_child(car.visual)
		car.visual.queue_free()
		var candidate: Node3D = load(DISPLAY_COMET).instantiate()
		candidate.name = "CometP1"
		car.add_child(candidate)
		car.visual = candidate
		for exhaust in ["ExhaustLeft","ExhaustRight"]: candidate.get_node(exhaust).hide()
		_hero_layers(candidate)
		_preview_glass(candidate)
		_calibrate_materials(candidate)
		car.position.y = .174
	else:
		_preview_glass(car.visual)
		_calibrate_materials(car.visual)
		car.scale = Vector3.ONE * .96
		car.position.y = -.36 + .445 * .96
	_contact(car,Vector2(2.5,3.7),(-.347-car.position.y)/car.scale.y,.48,.25)
	var wheel_root: Node3D = car.get_node("CometP1") if car.has_node("CometP1") else car.visual.get_node("Model")
	if wheel_root:
		for wheel_name in ["FrontLeft","FrontRight","RearLeft","RearRight"]:
			var wheel: Node3D = wheel_root.get_node(wheel_name)
			_contact(car,Vector2(.65,.88),(-.342-car.position.y)/car.scale.y,.48,.30)
			var patch: Node3D = car.get_child(car.get_child_count()-1)
			var center := car.to_local(wheel.global_position)
			patch.position.x = center.x
			patch.position.z = center.z
	_update_caption()
	_fit_camera()

func _preview_glass(node: Node) -> void:
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			var source: Material = node.get_active_material(i)
			if node.name == "Glazing" and source is StandardMaterial3D and "Tinted glazing" in source.resource_name:
				var glass := ShaderMaterial.new()
				glass.shader = load("res://assets/shaders/workshop_glass.gdshader")
				glass.set_shader_parameter("workshop_environment",load(REFLECTION))
				node.set_surface_override_material(i,glass)
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children(): _preview_glass(child)

func set_quality(_id: String = "high") -> void:
	var profile := QualityProfile.apply(viewport)
	key_light.shadow_enabled = profile.shadows

func _update_caption() -> void:
	if caption == null: return
	caption.text = "P3 工坊 · Godot 实际画面\n拖动旋转 / 空格自动展示 / R 复位 / 1 彗星 / 2 探险家"

func _unhandled_key_input(event: InputEvent) -> void:
	if not review_mode: return
	if not event.is_pressed() or event.is_echo(): return
	if event.is_action_pressed("ui_accept"): automatic = not automatic
	if event is InputEventKey:
		if event.keycode == KEY_R: reset_view()
		if event.keycode == KEY_1: select_vehicle(Content.vehicles[0])
		if event.keycode == KEY_2: select_vehicle(Content.vehicles[1])

func settle() -> void:
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw

func _calibrate_materials(node: Node) -> void:
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			var original: Material = node.get_active_material(i)
			if not original is StandardMaterial3D: continue
			if original.resource_name == "P2 marble floor":
				var stone := ShaderMaterial.new()
				stone.shader = load("res://assets/shaders/workshop_podium.gdshader")
				stone.set_shader_parameter("workshop_environment",load(REFLECTION))
				node.set_surface_override_material(i,stone)
				continue
			if "paint UV" in original.resource_name or "Turquoise enamel" in original.resource_name or "Deep cobalt" in original.resource_name or "Rover A orange enamel" in original.resource_name or "Rover A deep teal enamel" in original.resource_name:
				var paint := ShaderMaterial.new()
				paint.shader = load("res://assets/shaders/workshop_paint.gdshader")
				if original.albedo_texture != null:
					paint.set_shader_parameter("paint",original.albedo_texture)
				else:
					paint.set_shader_parameter("use_texture",false)
					paint.set_shader_parameter("base_tint",original.albedo_color)
				paint.set_shader_parameter("workshop_environment",load(REFLECTION))
				node.set_surface_override_material(i,paint)
				continue
			var material: StandardMaterial3D = original.duplicate()
			material.roughness = maxf(material.roughness,.32)
			material.metallic *= .65
			material.clearcoat_enabled = true
			material.clearcoat = .25
			material.clearcoat_roughness = .25
			if original.resource_name == "P2 satin brass":
				material.albedo_color = Color("e5b95d")
				material.metallic = .58
				material.roughness = .23
			elif original.resource_name == "P2 deep teal enamel":
				material.albedo_color = Color("248c96")
				material.metallic = .3
				material.roughness = .25
			elif original.resource_name == "P2 porcelain trim":
				material.albedo_color = Color("fff1d5")
				material.metallic = .08
				material.roughness = .28
			elif original.resource_name == "P2 warm strip diffuser":
				material.albedo_color = Color("fff1af")
				material.emission_enabled = true
				material.emission = Color("ffe697")
				material.emission_energy_multiplier = 1.1
			if "marble floor" in original.resource_name:
				material.albedo_color = Color(.62,.64,.67)
				material.metallic = 0.0
				material.roughness = .75
				material.clearcoat_enabled = false
				material.metallic_specular = .15
			if material.emission_enabled and original.resource_name != "P2 warm strip diffuser":
				material.emission_energy_multiplier = .65
			node.set_surface_override_material(i,material)
	for child in node.get_children(): _calibrate_materials(child)
