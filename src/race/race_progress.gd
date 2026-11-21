class_name RaceProgress
extends RefCounted

var gate_count: int
var total_laps: int
var completed_laps := 0
var next_gate := 1
var finished := false
var last_gate := 0

func _init(count: int = 8, laps: int = 2) -> void:
	assert(count >= 3 and laps >= 1)
	gate_count = count
	total_laps = laps

func cross_gate(index: int, forward: bool) -> bool:
	if finished or not forward or index != next_gate:
		return false
	last_gate = index
	if index == 0:
		completed_laps += 1
		finished = completed_laps >= total_laps
	next_gate = (index + 1) % gate_count
	return true

func current_lap() -> int:
	return mini(completed_laps + 1, total_laps)

