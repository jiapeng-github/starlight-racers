class_name RacerContact
extends RefCounted

# Both movers report contacts, so each recipient debounces the same pair.
# The incoming normal points from the other body into the reporting car.
static func resolve(car: Node3D, other: Object, normal: Vector3, point: Vector3) -> void:
	if not is_instance_valid(other) or not other.has_method("contact_velocity"):
		return
	var flat := Vector3(normal.x, 0, normal.z).normalized()
	if flat.length_squared() < .5: return
	var relative: Vector3 = car.contact_velocity() - other.contact_velocity()
	var closing := maxf(0, -relative.dot(flat))
	car.receive_contact(other.get_instance_id(), flat, closing, point)
	other.receive_contact(car.get_instance_id(), -flat, closing, point)

static func loss(config: VehicleDefinition, forward: Vector3, normal: Vector3, closing: float) -> float:
	if closing < 1.5: return 0.0
	var severity := clampf(closing / 12.0, 0, 1)
	var front := maxf(0, -forward.dot(normal))
	# The struck car is nudged, never granted an artificial speed bonus.
	if front > .55: return minf(.30, .08 + severity * .22)
	if forward.dot(normal) > .55: return 0.0
	return config.graze_speed_loss * .65 * severity
