class_name ResourceWarmup
extends RefCounted
## A single IO worker retains resources only for this transition.
var paths := PackedStringArray()
var retained: Array[Resource] = []
var _worker: Thread
var _mutex := Mutex.new()
var _done := false
var _cancelled := false
var completed := 0
var error: Error = OK
var failed_path := ""

static func race_paths(map: MapDefinition, vehicle: VehicleDefinition, friendly: bool) -> PackedStringArray:
	var result := PackedStringArray()
	if not map.world_scene_path.is_empty(): result.append(map.world_scene_path)
	result.append(vehicle.visual_scene_path)
	if friendly:
		for car in Content.vehicles:
			if not result.has(car.visual_scene_path): result.append(car.visual_scene_path)
	for directory in map.preload_directories:
		var files := ResourceLoader.list_directory(directory)
		files.sort()
		for file in files:
			if file.get_extension() in ["glb", "png", "gdshader"]:
				var path := directory.path_join(file)
				if not result.has(path): result.append(path)
	return result

func begin(requested: PackedStringArray) -> void:
	paths = requested
	for path in paths:
		if path.is_empty() or not ResourceLoader.exists(path):
			error = ERR_FILE_NOT_FOUND
			failed_path = path
			_done = true
			return
	_worker = Thread.new()
	error = _worker.start(_read_resources)
	if error != OK:
		_worker = null
		_done = true

func _read_resources() -> Dictionary:
	# Only Resource loading runs here. Node instantiation, materials and geometry
	# are always built on the main thread after joining the completed worker.
	var loaded: Array[Resource] = []
	for path in paths:
		_mutex.lock()
		var cancelled := _cancelled
		_mutex.unlock()
		if cancelled: break
		var resource := ResourceLoader.load(path)
		if resource == null:
			return {"resources":loaded,"error":ERR_CANT_OPEN,"path":path}
		loaded.append(resource)
		_mutex.lock()
		completed += 1
		_mutex.unlock()
	return {"resources":loaded,"error":OK,"path":""}

func poll() -> void:
	if _worker == null or _worker.is_alive(): return
	var result: Dictionary = _worker.wait_to_finish()
	_worker = null
	retained.assign(result.resources)
	error = result.error
	failed_path = result.path
	_done = true

func finished() -> bool:
	return _done

func cancel() -> void:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()

func close() -> void:
	# App teardown joins the owned worker even if a coroutine was interrupted.
	cancel()
	if _worker != null:
		_worker.wait_to_finish()
		_worker = null
	retained.clear()
	_done = true

func fraction() -> float:
	_mutex.lock()
	var value := float(completed) / maxi(1, paths.size())
	_mutex.unlock()
	return value
