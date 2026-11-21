class_name ChaseCamera
extends Camera3D

var target: Node3D
var obstruction_radius := 0.35
var probe := SphereShape3D.new()
var previous_target := Vector3.ZERO
var has_previous_target := false
var follow_distance := 7.0
var focus_height := 0.8
const LOOK_AHEAD := 4.5
const PITCH_DEGREES := 16.0

func configure(config: VehicleDefinition) -> void:
	follow_distance = config.camera_distance
	focus_height = config.camera_focus_height
	has_previous_target = false

func desired_offset() -> Vector3:
	return target.global_basis.z * follow_distance + Vector3.UP * (focus_height + (follow_distance + LOOK_AHEAD) * tan(deg_to_rad(PITCH_DEGREES)))

func _ready() -> void:
	current = true
	fov = 56.0
	keep_aspect = Camera3D.KEEP_HEIGHT
	near = 0.1
	far = 650.0
	probe.radius = obstruction_radius

func safe_position(pivot: Vector3, wanted: Vector3) -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, pivot)
	query.motion = wanted - pivot
	query.collision_mask = 1
	query.margin = 0.05
	if target is CollisionObject3D:
		query.exclude = [target.get_rid()]
	var result := get_world_3d().direct_space_state.cast_motion(query)
	if result.size() == 2:
		# A clear sweep must preserve the entire arm. Shortening clear sweeps
		# compounds with follow smoothing and pulls the moving camera inward.
		if result[0] >= 1.0:
			return wanted
		return pivot + query.motion * maxf(0, result[0] - 0.05 / maxf(query.motion.length(), 0.001))
	return pivot

func snap() -> void:
	if is_instance_valid(target):
		_update_camera(1.0)

func _update_camera(blend: float) -> void:
	# Follow translation immediately; smooth orbit only, avoiding a speed-dependent zoom-out.
	if has_previous_target:
		global_position += target.global_position - previous_target
	previous_target = target.global_position
	has_previous_target = true
	var pivot := target.global_position + Vector3.UP * 0.9
	var desired := target.global_position + desired_offset()
	var candidate := global_position.lerp(desired, blend)
	# Constrain after smoothing, so a fast turn cannot interpolate through a rail.
	global_position = safe_position(pivot, candidate)
	look_at(target.global_position + Vector3.UP * focus_height - target.global_basis.z * LOOK_AHEAD)

func _physics_process(delta: float) -> void:
	if is_instance_valid(target):
		_update_camera(1 - exp(-6.0 * delta))
