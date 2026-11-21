class_name ArcadeVehicle
extends CharacterBody3D

var definition: VehicleDefinition
var track: TrackWorld
var active := false
var assist_enabled := true
var speed := 0.0
var steering := 0.0
var boost_remaining := 0.0
var cooldown_remaining := 0.0
var stuck_seconds := 0.0
var rescue_requested := false
var visual: Node3D
var impact_strength := 0.0
var last_impact_strength := 0.0
var wall_clear_time := 0.0
var scrape_latched := false
var impact_serial := 0
var scrape_intensity := 0.0
var recovery_remaining := 0.0
var recovery_retention := 1.0
var rebound_remaining := 0.0
var contact_push := Vector3.ZERO
var contact_clock := 0.0
var pair_times: Dictionary = {}
var wall_normal := Vector3.ZERO
var feedback: CollisionFeedback
const SCRAPE_RELEASE_TIME := .25
const MAX_GRAZE_APPROACH := .45

func configure(config: VehicleDefinition, world: TrackWorld) -> Error:
	definition = config
	track = world
	collision_layer = 2
	collision_mask = 3
	add_to_group("race_vehicles")
	platform_floor_layers = 1
	platform_wall_layers = 0
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	floor_snap_length = 1.2
	floor_constant_speed = true
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = config.collision_size
	collision.shape = shape
	add_child(collision)
	if not config.visual_scene_path.is_empty():
		var scene := load(config.visual_scene_path) as PackedScene
		if scene == null:
			return ERR_INVALID_DATA
		var instance := scene.instantiate()
		if not instance is Node3D:
			instance.free()
			return ERR_INVALID_DATA
		visual = instance as Node3D
	else:
		visual = Node3D.new()
		_box(visual, Vector3.ZERO, Vector3(1.8, 0.65, 3.2), config.body_color)
		_box(visual, Vector3(0, 0.5, -0.1), Vector3(1.3, 0.6, 1.4), Color("91d7ed"))
		_box(visual, Vector3(0, 0.6, 1.2), Vector3(2.1, 0.16, 0.35), config.accent_color)
		for x in [-1.0, 1.0]:
			for z in [-0.95, 0.95]:
				_box(visual, Vector3(x, -0.15, z), Vector3(0.45, 0.7, 0.7), Color("172633"))
	add_child(visual)
	feedback = CollisionFeedback.new()
	add_child(feedback)
	return OK

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh.mesh = box
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.25
	material.roughness = 0.35
	mesh.material_override = material
	parent.add_child(mesh)

func _physics_process(delta: float) -> void:
	if not active:
		if is_instance_valid(visual) and visual.has_method("update_motion"):
			visual.update_motion(0, 0, false, 0)
		return
	contact_clock += delta
	impact_strength = 0
	scrape_intensity = 0.0
	recovery_remaining = maxf(0, recovery_remaining - delta)
	rebound_remaining = maxf(0, rebound_remaining - delta)
	contact_push = contact_push.move_toward(Vector3.ZERO, delta * 7.0)
	var burning_time := minf(delta, boost_remaining)
	boost_remaining = maxf(0, boost_remaining - delta)
	cooldown_remaining = maxf(0, cooldown_remaining - (delta-burning_time))
	if DriveInput.consume_boost() and cooldown_remaining <= 0 and boost_remaining <= 0:
		boost_remaining = definition.boost_duration
		cooldown_remaining = definition.boost_cooldown
	var raw := DriveInput.steering()
	var guide := track.guidance(global_position, -global_basis.z)
	if assist_enabled:
		raw = clampf(raw + guide * 0.65, -1.0, 1.0)
	# At a head-on stop the steering still works. Assistance gently points away
	# from the rail; player input always remains available.
	if assist_enabled and scrape_latched and wall_normal.length_squared() > .5 and speed < 5:
		var nearest := track.nearest_sample(global_position)
		var escape := track.points[(nearest + 3) % track.points.size()] - global_position
		escape.y = 0
		escape = escape.slide(wall_normal)
		if escape.length_squared() < .04:
			escape = wall_normal.cross(Vector3.UP) * (-1.0 if raw > 0 else 1.0)
		escape = (escape.normalized() + wall_normal * .3).normalized()
		var escape_turn := -(-global_basis.z).signed_angle_to(escape, Vector3.UP)
		raw = clampf(raw + escape_turn, -1, 1)
	steering = move_toward(steering, raw, delta * 4.0)
	var top_speed := definition.max_speed
	if assist_enabled:
		top_speed *= 1.0 - minf(absf(guide) * 0.25, 0.3)
	if boost_remaining > 0:
		top_speed *= definition.boost_multiplier
	var recovering := recovery_remaining / definition.contact_recovery_duration()
	top_speed *= lerpf(1.0, recovery_retention, clampf(recovering, 0, 1))
	if rebound_remaining <= 0:
		speed = move_toward(speed, top_speed, definition.acceleration * delta)
	var steer_floor := .35 if scrape_latched else 0.0
	rotate_y(-steering * definition.steering_rate * clampf(speed / 16.0, steer_floor, 1.0) * delta)
	var desired := -global_basis.z * speed
	if is_on_floor():
		desired = desired.slide(get_floor_normal()).normalized() * speed + contact_push.slide(get_floor_normal())
		velocity = desired - Vector3.UP * 0.5
	else:
		desired += contact_push
		velocity.x = desired.x
		velocity.z = desired.z
		velocity.y -= 24.0 * delta
	var was_grounded := is_on_floor()
	var previous := global_position
	move_and_slide()
	var approach := 0.0
	var wall_closing := 0.0
	var touched_wall := false
	var blocked_by_car := false
	var touched_car := false
	var point := global_position
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var normal := hit.get_normal()
		if hit.get_collider().has_method("contact_velocity"):
			touched_car = true
			RacerContact.resolve(self, hit.get_collider(), normal, hit.get_position())
			blocked_by_car = blocked_by_car or (-global_basis.z).dot(normal) < -.55
		elif absf(normal.y) < 0.5:
			touched_wall = true
			var closing := maxf(0, -desired.dot(normal))
			if closing >= wall_closing:
				wall_closing = closing
				wall_normal = Vector3(normal.x, 0, normal.z).normalized()
				point = hit.get_position()
			approach = maxf(approach, maxf(0, -desired.normalized().dot(normal)))
	# Rising velocity disables Godot's automatic floor snap. On authored continuous
	# snow roads, keep a previously grounded car attached across tiny convex seams.
	# Only a nearby static floor qualifies; collisions and deliberate air time remain free.
	if was_grounded and not is_on_floor() and track.definition.follow_continuous_slopes and not touched_wall and not touched_car:
		var bottom := global_position-Vector3.UP*definition.collision_size.y*.5
		var ray := PhysicsRayQueryParameters3D.create(bottom+Vector3.UP*.15,bottom-Vector3.UP*.35,3)
		ray.exclude = [get_rid()]
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not floor_hit.is_empty() and floor_hit.normal.y > .85 and not floor_hit.collider.has_method("contact_velocity"):
			apply_floor_snap()
	var travelled := (global_position - previous).length() / maxf(delta, 0.001)
	if blocked_by_car:
		speed = minf(speed, maxf(0, (global_position - previous).dot(-global_basis.z) / delta))
	if touched_wall:
		impact_strength = maxf(impact_strength, wall_closing)
		wall_clear_time = 0
		var first_touch := not scrape_latched
		if approach <= MAX_GRAZE_APPROACH:
			if first_touch: speed *= 1.0 - definition.graze_speed_loss
			# Hold a friction speed limit, rather than multiplying speed each tick.
			_start_recovery(1.0 - definition.graze_speed_loss)
			scrape_intensity = clampf(speed / definition.max_speed, 0, 1)
			feedback.scrape(point, wall_normal, delta, speed)
		else:
			speed = 0.0 if approach > .8 else minf(speed, maxf(travelled, 0))
			_start_recovery(.55)
			if wall_closing > 6: boost_remaining = 0
			if first_touch:
				rebound_remaining = .22
				contact_push = wall_normal * minf(1.8, wall_closing * .12)
		if first_touch: _impact(point, wall_normal, wall_closing)
		scrape_latched = true
	else:
		wall_clear_time += delta
		if wall_clear_time >= SCRAPE_RELEASE_TIME: scrape_latched = false
	stuck_seconds = stuck_seconds + delta if travelled < 2.0 else 0.0
	if global_position.y < -8 or stuck_seconds > 1.8:
		rescue_requested = true
	if visual.has_method("update_motion"):
		visual.update_motion(speed, steering, boost_remaining > 0, delta)
	var local_up := global_basis.inverse() * get_floor_normal() if is_on_floor() else Vector3.UP
	# Offset the visual to compensate for the upright box touching a slope at a corner.
	var suspension_offset := -minf(0.3, absf(local_up.z) * definition.collision_size.z / 2 + absf(local_up.x) * definition.collision_size.x / 2)
	visual.position.y = lerpf(visual.position.y, suspension_offset, 1 - exp(-10.0 * delta))
	var local_forward := Vector3.FORWARD.slide(local_up).normalized()
	var surface_basis := Basis.looking_at(local_forward, local_up)
	var lean := Basis.from_euler(feedback.kick) * Basis(Vector3.FORWARD, steering * 0.07)
	visual.quaternion = visual.quaternion.slerp((surface_basis * lean).get_rotation_quaternion(), 1 - exp(-10.0 * delta))

func contact_velocity() -> Vector3:
	return -global_basis.z * speed + contact_push

func receive_contact(other_id: int, normal: Vector3, closing: float, point: Vector3) -> void:
	if not active: return
	var since := contact_clock - float(pair_times.get(other_id, -100.0))
	pair_times[other_id] = contact_clock
	if since < .45: return
	var loss := RacerContact.loss(definition, -global_basis.z, normal, closing)
	speed *= 1.0 - loss
	if loss > 0: _start_recovery(1.0 - loss)
	# This bounded nudge is swept against world geometry on the next physics tick.
	contact_push = (contact_push + normal * clampf(closing * .12, .25, 1.6)).limit_length(2.0)
	if closing > 8 and loss > .15: boost_remaining = 0
	_impact(point, normal, closing)

func _start_recovery(retention: float) -> void:
	if recovery_remaining <= 0: recovery_retention = retention
	else: recovery_retention = minf(recovery_retention, retention)
	recovery_remaining = definition.contact_recovery_duration()

func _impact(point: Vector3, normal: Vector3, strength: float) -> void:
	if strength < 1.5: return
	impact_strength = strength
	last_impact_strength = strength
	impact_serial += 1
	feedback.burst(point, normal, strength, global_basis.inverse() * normal)

func reset_to(spawn: Transform3D) -> void:
	var forward := -spawn.basis.z
	forward.y = 0
	global_transform = Transform3D(Basis.looking_at(forward.normalized(), Vector3.UP), spawn.origin)
	force_update_transform()
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	speed = 0
	steering = 0
	stuck_seconds = 0
	boost_remaining = 0
	rescue_requested = false
	impact_strength = 0
	last_impact_strength = 0
	wall_clear_time = 0
	scrape_latched = false
	scrape_intensity = 0
	recovery_remaining = 0
	recovery_retention = 1
	rebound_remaining = 0
	contact_push = Vector3.ZERO
	wall_normal = Vector3.ZERO
	pair_times.clear()
	feedback.clear()
	visual.quaternion = Quaternion.IDENTITY
	visual.position.y = 0
	if visual.has_method("update_motion"):
		visual.update_motion(0, 0, false, 0)
