class_name RaceRoute
extends RefCounted

var points: PackedVector3Array
var distances: Array[float] = [0.0]
var length := 0.0
var road_width := 14.0
var gate_distances: Array[float] = []

func _init(track: TrackWorld) -> void:
	points = track.points
	if track.definition != null: road_width = track.definition.road_width
	for i in points.size():
		length += points[i].distance_to(points[(i + 1) % points.size()])
		distances.append(length)
	for gate in track.gates:
		gate_distances.append(distances[track.nearest_sample(gate.origin)])

func pose(distance: float, lane: float = 0.0) -> Transform3D:
	var wrapped := fposmod(distance, length)
	for i in points.size():
		if wrapped <= distances[i + 1]:
			var fraction := (wrapped - distances[i]) / (distances[i + 1] - distances[i])
			var tangent_a := (points[(i + 1) % points.size()] - points[(i - 1 + points.size()) % points.size()]).normalized()
			var tangent_b := (points[(i + 2) % points.size()] - points[i]).normalized()
			var forward := tangent_a.lerp(tangent_b, fraction).normalized()
			var basis := Basis.looking_at(forward, Vector3.UP)
			var at := points[i].lerp(points[(i + 1) % points.size()], fraction)
			return Transform3D(basis, at + basis.x * lane + basis.y * 0.52)
	return Transform3D.IDENTITY

# Only project onto the checkpoint-validated leg; taking shortcuts never awards laps.
func player_distance(progress: RaceProgress, at: Vector3) -> float:
	if progress.finished:
		return length * progress.total_laps
	var start := gate_distances[progress.last_gate]
	var end := gate_distances[progress.next_gate] if progress.next_gate != 0 else length
	var closest := INF
	var result := start
	for i in points.size():
		if distances[i] < start or distances[i] >= end:
			continue
		var segment := points[(i + 1) % points.size()] - points[i]
		var fraction := clampf((at - points[i]).dot(segment) / segment.length_squared(), 0, 1)
		var distance := at.distance_squared_to(points[i] + segment * fraction)
		if distance < closest:
			closest = distance
			result = distances[i] + fraction * segment.length()
	return progress.completed_laps * length + result
