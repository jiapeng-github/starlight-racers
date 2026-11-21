class_name GaragePreview
extends Control

var viewport: SubViewport
var pivot: Node3D
var car: ArcadeVehicle
var camera: Camera3D
var dragging := false
var finger := -1
var automatic := true
var idle_seconds := 0.0
var selected_id := ""
var key_light: DirectionalLight3D
var reflection: ReflectionProbe

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var container := SubViewportContainer.new()
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.stretch_shrink = 1
	add_child(container)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_SKY
	settings.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	settings.tonemap_exposure = 0.9
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("77b6df")
	sky_material.sky_horizon_color = Color("e5f1ed")
	sky_material.ground_horizon_color = Color("e5f1ed")
	sky_material.ground_bottom_color = Color("b7cbd8")
	sky.sky_material = sky_material
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("fff0d9")
	settings.ambient_light_energy = 0.20
	environment.environment = settings
	world.add_child(environment)
	var studio := Node3D.new()
	studio.rotation.y = -0.588
	world.add_child(studio)
	var interior: Node3D = load("res://assets/models/garage/workshop_v1.glb").instantiate()
	studio.add_child(interior)
	for rotation in [Vector3(-38, -145, 0), Vector3(-25, -30, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = rotation
		light.light_color = Color("fff0d5") if rotation.y < -100 else Color("d3eeff")
		light.light_energy = 0.32 if rotation.y < -100 else 0.16
		light.shadow_enabled = rotation.y < -100
		light.directional_shadow_max_distance = 45
		world.add_child(light)
		if rotation.y < -100: key_light = light
	var landmark: Node3D = load("res://assets/models/cloud_carnival/observatory_v04.glb").instantiate()
	landmark.position = Vector3(0, -4, 38)
	landmark.scale = Vector3.ONE * 0.35
	studio.add_child(landmark)
	for i in 9:
		var cloud: Node3D = load("res://assets/models/cloud_carnival/cloud_v04.glb").instantiate()
		cloud.position = Vector3(-36 + i * 9, -3 - (i % 3), 28 + (i % 2) * 15)
		cloud.scale = Vector3(0.7, 0.28, 0.5)
		studio.add_child(cloud)
	reflection = ReflectionProbe.new()
	reflection.position = Vector3(0, 2, 0)
	reflection.size = Vector3(28, 14, 28)
	reflection.intensity = 0.25
	reflection.cull_mask = 1
	reflection.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	world.add_child(reflection)
	var hero_light := OmniLight3D.new()
	hero_light.position = Vector3(2.5, 3.5, -4)
	hero_light.omni_range = 10
	hero_light.light_energy = 1.3
	hero_light.light_color = Color("fff5e7")
	hero_light.light_cull_mask = 2
	world.add_child(hero_light)
	pivot = Node3D.new()
	world.add_child(pivot)
	camera = Camera3D.new()
	camera.position = Vector3(4.0, 2.35, -6.5)
	camera.fov = 35
	world.add_child(camera)
	camera.look_at(Vector3(0, 0.05, 0))
	resized.connect(_fit_camera)
	_fit_camera()
	reset_view()

func set_quality(_id: String = "high") -> void:
	var profile := QualityProfile.apply(viewport)
	key_light.shadow_enabled = profile.shadows
	reflection.visible = true

func _fit_camera() -> void:
	if size.x < 1 or size.y < 1:
		return
	var aspect := size.x / size.y
	camera.fov = rad_to_deg(2 * atan(tan(deg_to_rad(40.0) / 2) * maxf(1.0, 1.70 / aspect)))
	var visible_width := 2.0 * 7.8 * tan(deg_to_rad(camera.fov) / 2) * aspect
	camera.h_offset = visible_width * 0.18

func select_vehicle(config: VehicleDefinition) -> void:
	cancel_drag()
	if is_instance_valid(car):
		pivot.remove_child(car)
		car.queue_free()
	car = ArcadeVehicle.new()
	pivot.add_child(car)
	car.configure(config, null)
	car.scale = Vector3.ONE * 1.16
	car.position.y = 0.06
	_hero_layers(car.visual)
	car.set_physics_process(false)
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.8, 4.0)
	shadow.mesh = plane
	shadow.position.y = -0.35
	var contact := ShaderMaterial.new()
	contact.shader = load("res://assets/shaders/garage_contact.gdshader")
	shadow.material_override = contact
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(shadow)
	selected_id = config.id
	reset_view()

func _hero_layers(node: Node) -> void:
	if node is MeshInstance3D: node.layers = 2
	for child in node.get_children(): _hero_layers(child)

func reset_view() -> void:
	cancel_drag()
	pivot.rotation.y = 0
	idle_seconds = 4.0

func rotate_by(amount: float) -> void:
	pivot.rotation.y = wrapf(pivot.rotation.y + amount, -PI, PI)
	idle_seconds = 4.0

func cancel_drag() -> void:
	dragging = false
	finger = -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and finger == -1:
			finger = event.index
			dragging = true
		elif event.index == finger:
			cancel_drag()
		accept_event()
	elif event is InputEventScreenDrag and event.index == finger:
		rotate_by(event.relative.x * 0.01)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and finger == -1:
		dragging = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and dragging and finger == -1:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			rotate_by(event.relative.x * 0.01)
		else:
			cancel_drag()
		accept_event()

func _input(event: InputEvent) -> void:
	# Release outside the preview must also end the gesture.
	if event is InputEventScreenTouch and not event.pressed and event.index == finger:
		cancel_drag()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and finger == -1:
		dragging = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		cancel_drag()

func _process(delta: float) -> void:
	idle_seconds = maxf(0, idle_seconds - delta)
	if automatic and not dragging and idle_seconds <= 0 and is_visible_in_tree():
		pivot.rotation.y = wrapf(pivot.rotation.y + delta * 0.22, -PI, PI)
