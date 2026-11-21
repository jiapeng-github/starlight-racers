class_name FriendlyRacer
extends CharacterBody3D

# Pace changes only the speed target; distance is always integrated, never relocated.
const MAX_CATCH_UP := 0.01
const MAX_WAIT := 0.01
const CRUISE_FACTOR := 1.0
const BRAKING := 18.0
const CORRECTION_RATE := 0.025
const FINISH_FADE_DISTANCE := 260.0
const FINISH_NEUTRAL_DISTANCE := 80.0

const RACER_NAMES := ["小橘", "小绿", "小紫", "小红", "小金"]
const RACER_COLORS := [Color("f58a29"), Color("31bd79"), Color("9671d9"), Color("eb5864"), Color("e4b337")]
# Driver decisions differ; the model's acceleration, resistance and nitro charge
# stay unchanged. Profiles are independent of the player's vehicle or placement.
const DRIVER_PROFILES := [
	{"style":"直道冲刺", "pace":1.0, "corner":.90, "nitro_wait":1.5, "nitro_curve":.007, "lane_speed":3.1},
	{"style":"弯道能手", "pace":.97, "corner":1.06, "nitro_wait":3.5, "nitro_curve":.011, "lane_speed":3.2},
	{"style":"稳健巡航", "pace":.95, "corner":1.02, "nitro_wait":5.0, "nitro_curve":.008, "lane_speed":2.2},
	{"style":"蓄力冲刺", "pace":.98, "corner":.82, "nitro_wait":2.5, "nitro_curve":.006, "lane_speed":2.8},
	{"style":"成长车手", "pace":.89, "corner":.87, "nitro_wait":10.0, "nitro_curve":.006, "lane_speed":1.9},
]
static var paint_cache: Dictionary = {}
var driver_index := 0
var driver_profile: Dictionary = {}
var racer_color := Color.WHITE
var nitro_ready_time := 5.0
var racecraft_enabled := true

var route: RaceRoute
var definition: VehicleDefinition
var acceleration_rate := 12.0
var distance := 0.0
var lane := 0.0
var speed := 0.0
var cruise_speed := 22.0
var finish_time := -1.0
var finish_coast := 0.0
var racer_name := ""
var visual: Node3D
var vehicle_id := ""
var nameplate_height := 1.9
# Observable targets for replay / pacing validation, independent of rendering.
var curve_speed_factor := 1.0
var pace_multiplier := 1.0
var target_speed := 0.0
var boost_remaining := 0.0
var cooldown_remaining := 0.0
var boost_count := 0
var home_lane := 0.0
var body_shape: CollisionShape3D
var feedback: CollisionFeedback
var contact_push := Vector3.ZERO
var contact_clock := 0.0
var pair_times: Dictionary = {}
var recovery_remaining := 0.0
var recovery_retention := 1.0
var avoidance_speed := INF
var impact_count := 0
var passing_peer: Node3D
var passing_lane := 0.0
var blocked_by: Node3D
var stalled_seconds := 0.0
var reverse_remaining := 0.0
var yield_cooldown := 0.0
var yield_count := 0

func setup(path: RaceRoute, config: VehicleDefinition, index: int) -> void:
	# World clearance is enforced by the route corridor; car contacts use swept
	# movement. Keeping floor colliders out avoids snagging at bridge seams.
	collision_layer = 2
	collision_mask = 2
	add_to_group("race_vehicles")
	if not is_instance_valid(body_shape):
		body_shape = CollisionShape3D.new()
		add_child(body_shape)
	var box := BoxShape3D.new()
	box.size = config.collision_size
	body_shape.shape = box
	if not is_instance_valid(feedback):
		feedback = CollisionFeedback.new()
		add_child(feedback)
	feedback.clear()
	contact_push = Vector3.ZERO
	pair_times.clear()
	recovery_remaining = 0
	recovery_retention = 1
	impact_count = 0
	passing_peer = null
	blocked_by = null
	stalled_seconds = 0
	reverse_remaining = 0
	yield_cooldown = 0
	yield_count = 0
	route = path
	definition = config
	distance = 12.0
	speed = 0.0
	finish_time = -1.0
	finish_coast = 0
	if is_instance_valid(visual): visual.visible = true
	curve_speed_factor = 1.0
	pace_multiplier = 1.0
	target_speed = 0.0
	boost_remaining = 0
	cooldown_remaining = 0
	boost_count = 0
	driver_index = posmod(index, RACER_NAMES.size())
	driver_profile = DRIVER_PROFILES[driver_index]
	racer_color = RACER_COLORS[driver_index]
	nitro_ready_time = 4.5 + float(driver_profile.nitro_wait)
	lane = -2.8 if index % 2 == 0 else 2.8
	home_lane = lane
	# Each partner keeps its own car's strengths, independent of the player's choice.
	cruise_speed = config.max_speed * CRUISE_FACTOR
	acceleration_rate = config.acceleration
	racer_name = RACER_NAMES[driver_index]
	vehicle_id = config.id
	nameplate_height = 2.8 if config.id == "rover" else 1.9
	if is_instance_valid(visual):
		remove_child(visual)
		visual.queue_free()
	visual = load(config.visual_scene_path).instantiate()
	add_child(visual)
	if index != 0:
		_tint(visual)
	transform = route.pose(distance, lane)
	force_update_transform()

func _tint(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		for surface in node.mesh.get_surface_count():
			var material := node.get_active_material(surface) as StandardMaterial3D
			if not material:
				continue
			var material_name := material.resource_name.to_lower()
			if "paint" in material_name or "turquoise" in material_name:
				var local := material.duplicate() as StandardMaterial3D
				if "atlas" in material_name:
					# Recolor paint pixels only; retain the UV stripes and dark roof.
					local.albedo_texture = _paint_texture(material.albedo_texture)
				else:
					local.albedo_color = racer_color.lightened(.35) if "turquoise" in material_name else racer_color
					local.albedo_texture = null
				node.set_surface_override_material(surface, local)
	for child in node.get_children():
		_tint(child)

func _paint_texture(texture: Texture2D) -> Texture2D:
	if texture == null: return null
	var cache_key := texture.resource_path + racer_color.to_html()
	if paint_cache.has(cache_key): return paint_cache[cache_key]
	var pixels := texture.get_image()
	if pixels.is_compressed(): pixels.decompress()
	# One small local texture per painted rover, generated once at setup.
	pixels.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	for y in pixels.get_height():
		for x in pixels.get_width():
			var color := pixels.get_pixel(x, y)
			if color.r > color.g * 1.35 and color.g > color.b * 1.2:
				var replacement := racer_color * maxf(.45, color.r)
				replacement.a = color.a
				pixels.set_pixel(x, y, replacement)
	pixels.generate_mipmaps()
	var result := ImageTexture.create_from_image(pixels)
	paint_cache[cache_key] = result
	return result

func advance(delta: float, race_time: float, total_laps: int, player_distance: float = -1.0) -> void:
	if delta <= 0: return
	if finish_time >= 0:
		# Clear the finish area without changing the already committed race result.
		finish_coast = minf(1.25, finish_coast + delta)
		transform = route.pose(distance + finish_coast * 14, lane)
		visual.visible = finish_coast < 1.25
		if visual.has_method("update_motion"): visual.update_motion(14, 0, false, delta)
		return
	contact_clock += delta
	recovery_remaining = maxf(0, recovery_remaining - delta)
	contact_push = contact_push.move_toward(Vector3.ZERO, 7.0 * delta)
	yield_cooldown = maxf(0, yield_cooldown - delta)
	if reverse_remaining > 0:
		_reverse_to_yield(delta)
		return
	_avoid_traffic(delta)
	var here := route.pose(distance, lane)
	var ahead := route.pose(distance + 14.0, lane)
	var signed_turn := -_flat_forward(here).signed_angle_to(_flat_forward(ahead), Vector3.UP)
	# Look ahead over several samples so S-bends cannot cancel each other out.
	var lookahead := clampf(speed * 1.35, 20.0, 42.0)
	var curvature := 0.0
	var sharpest := 0.0
	var previous := _flat_forward(here)
	for sample in range(1, 4):
		var direction := _flat_forward(route.pose(distance + lookahead * sample / 3.0, lane))
		var section_curve := absf(previous.signed_angle_to(direction, Vector3.UP)) * 3.0 / lookahead
		curvature += section_curve / 3.0
		sharpest = maxf(sharpest, section_curve)
		previous = direction
	curvature = maxf(curvature, sharpest * .78)
	# Read the sharpest upcoming section too, so an S-bend cannot average out.
	var corner_speed := sqrt(13.0 * definition.steering_rate/1.55 * float(driver_profile.corner) / maxf(curvature, 0.0001))
	var corner_factor := clampf(corner_speed / cruise_speed, 0.70, 1.0)
	curve_speed_factor = lerpf(curve_speed_factor, corner_factor, 1.0 - exp(-4.0 * delta))
	var pace_target := 1.0
	var finish_distance := route.length * total_laps
	var burning_time := minf(delta,boost_remaining)
	boost_remaining = maxf(0,boost_remaining-delta)
	cooldown_remaining = maxf(0,cooldown_remaining-(delta-burning_time))
	if player_distance >= 0.0 and is_finite(player_distance):
		var player_progress := clampf(player_distance, 0.0, finish_distance)
		var gap := player_progress - distance
		# A lead inside this dead zone is earned; do not immediately reel it in.
		var correction := 0.0
		if gap > 24.0:
			correction = MAX_CATCH_UP * smoothstep(24.0, 110.0, gap)
		elif gap < -36.0:
			correction = -MAX_WAIT * smoothstep(36.0, 150.0, -gap)
		# Once either racer enters the finish approach, release the correction.
		var remaining := finish_distance - maxf(distance, player_progress)
		var finish_weight := smoothstep(FINISH_NEUTRAL_DISTANCE, FINISH_FADE_DISTANCE, remaining)
		pace_target += correction * finish_weight
	pace_multiplier = move_toward(pace_multiplier, pace_target, CORRECTION_RATE * delta)
	target_speed = minf(definition.max_speed, cruise_speed * float(driver_profile.pace) * curve_speed_factor * pace_multiplier)
	# Every driver attacks clear straights, including when leading or sprinting
	# for the line. Never waste a charge into traffic or a sharp upcoming bend.
	var straight_clear := curvature < float(driver_profile.nitro_curve) and avoidance_speed > target_speed * 1.18
	# In the final straight drivers spend a ready charge instead of holding it
	# past the line. Charge duration/cooldown and traffic safety still apply.
	var sprint_ready := finish_distance - distance < 160.0
	if racecraft_enabled and (race_time >= nitro_ready_time or sprint_ready) and straight_clear and speed > definition.max_speed * .65 and boost_remaining <= 0 and cooldown_remaining <= 0:
		boost_remaining = definition.boost_duration
		cooldown_remaining = definition.boost_cooldown
		# A charged bottle is not always spent immediately: each driver waits for
		# its next opportunity, leaving readable windows for the player to pass.
		nitro_ready_time = race_time + definition.boost_duration + definition.boost_cooldown + float(driver_profile.nitro_wait)
		boost_count += 1
	if boost_remaining > 0:
		target_speed = minf(target_speed * definition.boost_multiplier, corner_speed * 1.06)
		if avoidance_speed < speed * .7: boost_remaining = 0
	target_speed *= lerpf(1.0, recovery_retention, recovery_remaining / definition.contact_recovery_duration())
	target_speed = minf(target_speed, avoidance_speed)
	speed = move_toward(speed, target_speed, (BRAKING if speed > target_speed else acceleration_rate) * delta)
	var remaining := finish_distance - distance
	var finish_step_time := clampf(maxf(remaining, 0) / maxf(speed, .001), 0, delta)
	var planned := minf(speed * delta, maxf(remaining, 0))
	var next := route.pose(distance + planned, lane)
	var center := route.pose(distance + planned)
	next.origin += contact_push * delta
	var corridor := maxf(0, route.road_width * .5 - definition.collision_size.x * .5 - .8)
	var lateral := (next.origin - center.origin).dot(center.basis.x)
	next.origin += center.basis.x * (clampf(lateral, -corridor, corridor) - lateral)
	var start := global_position
	var motion := next.origin - start
	var hit := move_and_collide(motion)
	var travelled := planned
	if hit:
		RacerContact.resolve(self, hit.get_collider(), hit.get_normal(), hit.get_position())
		var slide := hit.get_remainder().slide(hit.get_normal())
		var second := move_and_collide(slide)
		if second: RacerContact.resolve(self, second.get_collider(), second.get_normal(), second.get_position())
		var forward := _flat_forward(here)
		var fraction := clampf((global_position - start).dot(forward) / maxf(motion.dot(forward), .001), 0, 1)
		travelled *= fraction
		speed = minf(speed, maxf(0, (global_position - start).dot(forward) / delta))
	distance += travelled
	stalled_seconds = stalled_seconds + delta if travelled < .005 and (global_position-start).length() < .02 else 0.0
	if stalled_seconds > 1.25 and yield_cooldown <= 0 and blocked_by is FriendlyRacer and _rear_clear():
		# The following car yields a little ground to untangle side-by-side traffic.
		# This is an actual swept reverse, not a relocation or awarded progress.
		reverse_remaining = 1.25
		yield_cooldown = 5.0
		yield_count += 1
		boost_remaining = 0
		stalled_seconds = 0
	global_basis = route.pose(distance).basis
	lane = clampf((global_position - route.pose(distance).origin).dot(global_basis.x), -corridor, corridor)
	if distance >= finish_distance - .00001:
		finish_time = race_time - delta + finish_step_time
		distance = finish_distance
		speed = 0.0
		boost_remaining = 0
		collision_layer = 0
	if visual.has_method("update_motion"):
		visual.update_motion(speed, clampf(signed_turn * 2.0, -1, 1), boost_remaining > 0, delta)

	visual.rotation = feedback.kick

func _avoid_traffic(delta: float) -> void:
	avoidance_speed = INF
	var desired_lane := home_lane
	var pose := route.pose(distance)
	var peers := get_tree().get_nodes_in_group("race_vehicles")
	if is_instance_valid(passing_peer):
		var ahead := (passing_peer.global_position - global_position).dot(-pose.basis.z)
		if ahead > -10 and ahead < 45: desired_lane = passing_lane
		else: passing_peer = null
	var half_width := route.road_width * .5 - definition.collision_size.x * .5 - .8
	var nearest: Node3D
	var nearest_gap := INF
	for other in peers:
		if other == self or not other is CollisionObject3D or other.collision_layer == 0: continue
		var offset: Vector3 = pose.basis.inverse() * (other.global_position - global_position)
		var ahead := -offset.z
		# Parallel neighbors must not brake each other into a permanent deadlock.
		if absf(offset.y) > 2.5 or ahead <= .2 or ahead > maxf(20, speed * 1.1): continue
		var clearance: float = (definition.collision_size.x + other.definition.collision_size.x) * .5 + .55
		if absf(offset.x) >= clearance: continue
		var safe_gap: float = (definition.collision_size.z + other.definition.collision_size.z) * .5 + 1.7 + speed*.05
		avoidance_speed = minf(avoidance_speed, maxf(0, other.speed + (ahead - safe_gap) * 2.0))
		if ahead < nearest_gap:
			nearest = other
			nearest_gap = ahead
	blocked_by = nearest
	if is_instance_valid(nearest):
		var clearance: float = (definition.collision_size.x + nearest.definition.collision_size.x) * .5 + .9
		var other_lane: float = (nearest.global_position - pose.origin).dot(pose.basis.x)
		var candidates := [other_lane - clearance, other_lane + clearance]
		if lane > other_lane: candidates.reverse()
		for candidate in candidates:
			if absf(candidate) > half_width: continue
			if _lane_clear(candidate, pose, peers, nearest):
				desired_lane = candidate
				passing_peer = nearest
				passing_lane = candidate
				break
	# Check the merge corridor too; returning home must not cut across a neighbor.
	if not _lane_clear(desired_lane, pose, peers): desired_lane = lane
	lane = move_toward(lane, clampf(desired_lane, -half_width, half_width), delta * float(driver_profile.lane_speed))

func _lane_clear(candidate: float, pose: Transform3D, peers: Array[Node], ignored: Node3D = null) -> bool:
	for neighbor in peers:
		if neighbor == self or neighbor == ignored or neighbor.collision_layer == 0: continue
		var nearby: Vector3 = pose.basis.inverse() * (neighbor.global_position - global_position)
		var merge_gap: float = (definition.collision_size.z + neighbor.definition.collision_size.z)*.5 + 1.2 + clampf(absf(speed-neighbor.speed)*.25, 0, 4)
		if absf(nearby.y) > 2.5 or absf(nearby.z) > merge_gap: continue
		var neighbor_lane: float = (neighbor.global_position - pose.origin).dot(pose.basis.x)
		var clearance: float = (definition.collision_size.x + neighbor.definition.collision_size.x)*.5 + .4
		# Reject both an occupied destination and a lane change through a neighbor.
		var crosses := neighbor_lane > minf(lane,candidate) and neighbor_lane < maxf(lane,candidate)
		if absf(neighbor_lane-candidate) < clearance or (crosses and absf(nearby.z) < 5): return false
		if neighbor is FriendlyRacer and is_instance_valid(neighbor.passing_peer) and absf(nearby.z) < 8:
			# When two drivers want the same gap, the car ahead has priority.
			if nearby.z < -.2 and absf(neighbor.passing_lane-candidate) < clearance: return false
	return true

func _rear_clear() -> bool:
	for other in get_tree().get_nodes_in_group("race_vehicles"):
		if other == self or other.collision_layer == 0: continue
		var local: Vector3 = global_basis.inverse() * (other.global_position-global_position)
		if local.z > 0 and local.z < 7 and absf(local.y) < 2.5 and absf(local.x) < (definition.collision_size.x+other.definition.collision_size.x)*.5+.3: return false
	return true

func _reverse_to_yield(delta: float) -> void:
	var back := minf(delta, reverse_remaining)*2.0
	reverse_remaining = maxf(0, reverse_remaining-delta)
	cooldown_remaining = maxf(0, cooldown_remaining-delta)
	var desired := route.pose(distance-back,lane)
	var motion := desired.origin-global_position
	var previous := global_position
	move_and_collide(motion)
	var fraction := clampf((global_position-previous).dot(motion)/maxf(motion.length_squared(),.000001),0,1)
	distance -= back*fraction
	global_basis = route.pose(distance).basis
	speed = 0
	if visual.has_method("update_motion"): visual.update_motion(-2*fraction,0,false,delta)

func contact_velocity() -> Vector3:
	return global_basis.z * 2.0 if reverse_remaining > 0 else -global_basis.z * speed + contact_push

func receive_contact(other_id: int, normal: Vector3, closing: float, point: Vector3) -> void:
	if finish_time >= 0: return
	var since := contact_clock - float(pair_times.get(other_id, -100.0))
	pair_times[other_id] = contact_clock
	if since < .45: return
	var loss := RacerContact.loss(definition, -global_basis.z, normal, closing)
	speed *= 1.0 - loss
	if loss > 0:
		recovery_retention = minf(recovery_retention, 1.0 - loss) if recovery_remaining > 0 else 1.0 - loss
		recovery_remaining = definition.contact_recovery_duration()
	contact_push = (contact_push + normal * clampf(closing * .12, .25, 1.6)).limit_length(2.0)
	if closing > 8 and loss > .15: boost_remaining = 0
	if closing >= 1.5:
		impact_count += 1
		feedback.burst(point, normal, closing, global_basis.inverse() * normal)

func _flat_forward(pose: Transform3D) -> Vector3:
	return Vector3(-pose.basis.z.x, 0.0, -pose.basis.z.z).normalized()
