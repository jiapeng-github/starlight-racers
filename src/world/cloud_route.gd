class_name CloudRoute
extends RefCounted

# Authored loop, uniformly resampled by distance for road, AI and checkpoints.
static func sample(anchors: PackedVector3Array, count: int) -> PackedVector3Array:
	var dense := PackedVector3Array()
	for i in anchors.size():
		for step in 64:
			var t := step / 64.0
			dense.append(anchors[i].cubic_interpolate(anchors[(i + 1) % anchors.size()], anchors[(i - 1 + anchors.size()) % anchors.size()], anchors[(i + 2) % anchors.size()], t))
	dense.append(dense[0])
	var lengths: Array[float] = [0.0]
	for i in range(1, dense.size()):
		lengths.append(lengths[-1] + dense[i].distance_to(dense[i - 1]))
	var result := PackedVector3Array()
	var cursor := 0
	for i in count:
		var target := lengths[-1] * i / count
		while lengths[cursor + 1] < target:
			cursor += 1
		result.append(dense[cursor].lerp(dense[cursor + 1], (target - lengths[cursor]) / (lengths[cursor + 1] - lengths[cursor])))
	return result
