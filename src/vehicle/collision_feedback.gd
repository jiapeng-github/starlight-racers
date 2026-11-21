class_name CollisionFeedback
extends Node3D

# A fixed pool: no nodes, materials or particle systems allocated per impact.
const CAPACITY := 24
var batch: MultiMeshInstance3D
var particles: Array[Dictionary] = []
var cursor := 0
var scrape_clock := 0.0
var kick := Vector3.ZERO
var random := RandomNumberGenerator.new()

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	random.seed = 818
	batch = MultiMeshInstance3D.new()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	var mesh := SphereMesh.new()
	mesh.radius = .5
	mesh.height = 1.0
	mesh.radial_segments = 4
	mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = false
	mesh.material = material
	instances.mesh = mesh
	instances.instance_count = CAPACITY
	batch.multimesh = instances
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	for i in CAPACITY:
		particles.append({"life": 0.0})
		instances.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * .001), Vector3.ZERO))
		instances.set_instance_color(i, Color(1, 1, 1, 0))
	set_physics_process(true)

func burst(point: Vector3, normal: Vector3, strength: float, local_normal: Vector3) -> void:
	if not is_instance_valid(batch) or strength < 1.5: return
	var severity := clampf(strength / 16.0, 0, 1)
	kick = Vector3(local_normal.z * .065, 0, -local_normal.x * .09) * severity
	for i in 5 + int(severity * 7):
		_emit(point, normal, i % 3 == 0, severity)

func scrape(point: Vector3, normal: Vector3, delta: float, speed: float) -> void:
	scrape_clock += delta
	if speed > 3 and scrape_clock >= .10:
		scrape_clock = 0
		_emit(point, normal, false, .25)

func _emit(point: Vector3, normal: Vector3, dust: bool, severity: float) -> void:
	var spread := Vector3(random.randf_range(-1,1), random.randf_range(.3,1.3), random.randf_range(-1,1))
	particles[cursor] = {"life": .38 if not dust else .55, "duration": .38 if not dust else .55,
		"at": point + normal * .08, "velocity": (normal * .8 + spread) * (1.0 + severity),
		"size": .08 if not dust else .20, "dust": dust}
	cursor = (cursor + 1) % CAPACITY

func _physics_process(delta: float) -> void:
	kick = kick.move_toward(Vector3.ZERO, delta * .35)
	for i in CAPACITY:
		var p: Dictionary = particles[i]
		if p.life <= 0: continue
		p.life = maxf(0, p.life - delta)
		p.at += p.velocity * delta
		p.velocity.y -= delta * (1.0 if p.dust else 4.5)
		var fade: float = p.life / p.duration
		var scale_size: float = p.size * (1.0 + (1.0 - fade) * (2.0 if p.dust else .2))
		var tint := Color("f2dec0") if p.dust else Color("ffe489")
		tint.a = fade * (.38 if p.dust else .95)
		batch.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_size), p.at))
		batch.multimesh.set_instance_color(i, tint)

func clear() -> void:
	kick = Vector3.ZERO
	for i in particles.size():
		particles[i].life = 0.0
		batch.multimesh.set_instance_color(i, Color(1,1,1,0))
