class_name MapDefinition
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var laps: int = 2
@export var road_width: float = 16.0
## Continuous mountain ribbons may retain floor contact across convex slope seams.
## Defaults off so existing maps retain their established driving behaviour.
@export var follow_continuous_slopes: bool = false
## Backdrop clipping only; does not change chase-camera framing or handling.
@export_range(200.0, 2000.0, 50.0) var backdrop_view_distance: float = 650.0
@export var radius_x: float = 70.0
@export var radius_z: float = 100.0
@export var road_color: Color = Color("ead8ba")
@export var accent_color: Color = Color("edaa61")
@export var sky_color: Color = Color("8dcde4")
## Keep catalog lightweight: load the selected scene only. Root must extend TrackWorld.
@export_file("*.tscn") var world_scene_path: String = ""
## Selected map only; names are preserved by ResourceLoader in exported builds.
@export var preload_directories := PackedStringArray()
@export var content_revision: int = 1
@export var route_anchors := PackedVector3Array()

func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if id.is_empty() or display_name.is_empty():
		errors.append("Map id/name must not be empty")
	if laps < 1 or road_width < 8.0 or radius_x < 30.0 or radius_z < 30.0:
		errors.append("Invalid map geometry or lap count: " + id)
	if not world_scene_path.is_empty() and not ResourceLoader.exists(world_scene_path):
		errors.append("Missing map scene: " + world_scene_path)
	if not route_anchors.is_empty():
		if route_anchors.size() < 4:
			errors.append("Route needs at least four anchors: " + id)
		for i in route_anchors.size():
			if not route_anchors[i].is_finite() or route_anchors[i].distance_to(route_anchors[(i + 1) % route_anchors.size()]) < 1.0:
				errors.append("Invalid route anchor: " + id)
	return errors
