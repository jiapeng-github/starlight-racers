extends Node

var maps: Array[MapDefinition] = []
var vehicles: Array[VehicleDefinition] = []
var errors := PackedStringArray()

func vehicle_by_id(id: String) -> VehicleDefinition:
	for vehicle in vehicles:
		if vehicle.id == id: return vehicle
	return null

func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/catalog.json"))
	if not parsed is Dictionary:
		errors.append("Invalid content catalog")
		return
	var ids: Dictionary = {}
	for path in parsed.get("maps", []):
		var entry := load(str(path)) as MapDefinition
		if entry == null:
			errors.append("Invalid map resource: " + str(path))
			continue
		errors.append_array(entry.validation_errors())
		if ids.has(entry.id):
			errors.append("Duplicate map id: " + entry.id)
		ids[entry.id] = true
		maps.append(entry)
	ids.clear()
	for path in parsed.get("vehicles", []):
		var entry := load(str(path)) as VehicleDefinition
		if entry == null:
			errors.append("Invalid vehicle resource: " + str(path))
			continue
		errors.append_array(entry.validation_errors())
		if ids.has(entry.id):
			errors.append("Duplicate vehicle id: " + entry.id)
		ids[entry.id] = true
		vehicles.append(entry)
	if maps.is_empty() or vehicles.is_empty():
		errors.append("At least one map and vehicle required")
	for error in errors:
		push_error(error)

