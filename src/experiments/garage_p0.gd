extends GaragePreview
## Technical spike only: freeze a matching camera background, retain a live car and plinth.
const OUTPUT := "res://docs/previews/garage-v2/p0"
var backdrop: Node3D
var plinth: Node3D
var background_image: TextureRect
var environment_settings: Environment
var frozen := false
var busy := false
var baked_size := Vector2.ZERO

func _ready() -> void:
	super._ready()
	automatic = false
	var world := pivot.get_parent()
	for child in world.get_children():
		if child is WorldEnvironment:
			environment_settings = child.environment
			environment_settings.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		elif child is Node3D and child != pivot and child != camera and child != reflection and not child is Light3D:
			world.remove_child(child)
			child.queue_free()
	reflection.visible = false
	backdrop = Node3D.new()
	world.add_child(backdrop)
	box(backdrop, Vector3(0,-0.8,0), Vector3(30,0.2,30), Color("e4d5ba"))
	box(backdrop, Vector3(0,3,6), Vector3(22,8,0.2), Color("eee3ce"))
	for x in [-6.0,-2.0,2.0,6.0]:
		box(backdrop, Vector3(x,3.0,5.82), Vector3(3.3,4.8,0.10), Color("86bed6"), true)
		box(backdrop, Vector3(x,0.50,5.7), Vector3(3.65,0.15,0.25), Color("d5b778"))
		box(backdrop, Vector3(x,3.0,5.65), Vector3(0.07,4.8,0.12), Color("d5b778"))
	box(backdrop, Vector3(-4.7,0.0,2.5), Vector3(2.3,1.4,1.0), Color("287b87"))
	box(backdrop, Vector3(-4.7,0.76,2.5), Vector3(2.45,0.14,1.1), Color("bd956c"))
	plinth = Node3D.new()
	world.add_child(plinth)
	cylinder(plinth, 2.85, 0.16, -0.62, Color("247b85"))
	cylinder(plinth, 2.73, 0.15, -0.48, Color("f2ddaf"))
	cylinder(plinth, 2.64, 0.04, -0.38, Color("e8e0d0"))
	background_image = TextureRect.new()
	background_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(background_image)
	move_child(background_image, 0)
	var caption := Label.new()
	caption.text = "P0 技术试验 · 非美术成品\n拖动车辆旋转 / 空格自动展示 / R 复位 / B 切换背景合成"
	caption.position = Vector2(24, 20)
	caption.add_theme_color_override("font_color", Color("173c53"))
	caption.add_theme_font_size_override("font_size", 22)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	select_vehicle(Content.vehicles[0])
	camera.position = Vector3(4.0,2.9,-7.0)
	camera.look_at(Vector3(0,0.30,0))
	_fit_camera()
	resized.connect(_schedule_rebake)
	if not "--capture-p0" in OS.get_cmdline_user_args():
		call_deferred("freeze_background")

func _fit_camera() -> void:
	if camera == null or size.y < 1: return
	var aspect := size.x / size.y
	# Fixed 4:3 design camera; wider devices gain space, rather than stretching the car.
	camera.fov = 43.0
	camera.h_offset = 2.0 * 8.36 * tan(deg_to_rad(43.0) / 2.0) * aspect * 0.145

func box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color, unlit := false) -> void:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	mesh.mesh = shape
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	if unlit: material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = material
	parent.add_child(mesh)

func cylinder(parent: Node3D, radius: float, height: float, y: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 96
	mesh.mesh = shape
	mesh.position.y = y
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.5
	mesh.material_override = material
	parent.add_child(mesh)

func settle() -> void:
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw

func live_background() -> void:
	frozen = false
	background_image.hide()
	backdrop.show()
	viewport.transparent_bg = false
	environment_settings.background_mode = Environment.BG_SKY

func freeze_background() -> void:
	if busy: return
	busy = true
	live_background()
	pivot.hide()
	# Bake only the fixed plinth shadow into the floor plate, never the rotating car.
	for mesh in plinth.get_children():
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	await settle()
	var plate := viewport.get_texture().get_image()
	background_image.texture = ImageTexture.create_from_image(plate)
	baked_size = size
	backdrop.hide()
	pivot.show()
	for mesh in plinth.get_children():
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	plinth.show()
	viewport.transparent_bg = true
	environment_settings.background_mode = Environment.BG_COLOR
	environment_settings.background_color = Color(0,0,0,0)
	background_image.show()
	frozen = true
	busy = false
	if baked_size != size: _schedule_rebake()

func _schedule_rebake() -> void:
	if frozen and not busy: call_deferred("freeze_background")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or busy: return
	if event.is_action_pressed("ui_accept"): automatic = not automatic
	if event is InputEventKey and event.keycode == KEY_R: reset_view()
	if event is InputEventKey and event.keycode == KEY_B:
		if frozen: live_background()
		else: await freeze_background()
