class_name SceneBuildQueue
extends RefCounted
## Scene tree mutations stay on the main thread, with a bounded task batch per frame.
var tasks: Array[Dictionary] = []
var cursor := 0
var error: Error = OK
var timings: Array[Dictionary] = []

func add(label: String, work: Callable) -> void:
	tasks.append({"label": label, "work": work})

func finished() -> bool:
	return cursor >= tasks.size() or error != OK

func step() -> void:
	if finished(): return
	var task := tasks[cursor]
	var started := Time.get_ticks_usec()
	var result: Variant = task.work.call()
	if result is int and result != OK: error = result as Error
	timings.append({"stage":task.label,"ms":(Time.get_ticks_usec()-started)/1000.0})
	# Release closures as soon as they have run; they can retain construction buffers.
	tasks[cursor].work = Callable()
	cursor += 1

func run() -> Error:
	while not finished(): step()
	return error
