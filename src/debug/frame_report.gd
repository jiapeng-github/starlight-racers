class_name FrameReport
extends RefCounted

# Fixed-size histogram: 0.25 ms buckets, with an explicit >= 2000 ms overflow.
# Measures process-to-process wall time, not GPU timing or simulated delta.
const BIN_MS := 0.25
const BIN_COUNT := 8001
const PHASES := ["countdown", "warmup", "driving", "paused", "finished"]
var metadata: Dictionary
var buckets: Dictionary = {}
var previous_us := -1
var previous_phase := ""
var transitions := 0
var started_us := 0
var peak_engine_static_bytes := 0

func _init(info: Dictionary = {}, start_us: int = 0) -> void:
	metadata = info.duplicate(true)
	started_us = start_us
	for phase in PHASES:
		var histogram := PackedInt64Array()
		histogram.resize(BIN_COUNT)
		buckets[phase] = {"histogram": histogram, "count": 0, "sum_ms": 0.0, "min_ms": INF, "max_ms": 0.0, "over_33_34_ms": 0, "over_50_ms": 0}

func sample(now_us: int, phase: String) -> void:
	if not buckets.has(phase):
		return
	if previous_us >= 0 and now_us > previous_us:
		if phase == previous_phase:
			var ms := (now_us - previous_us) / 1000.0
			var bucket: Dictionary = buckets[phase]
			var index := mini(int(ceil(ms / BIN_MS)), BIN_COUNT - 1)
			bucket.histogram[index] += 1
			bucket.count += 1
			bucket.sum_ms += ms
			bucket.min_ms = minf(bucket.min_ms, ms)
			bucket.max_ms = maxf(bucket.max_ms, ms)
			bucket.over_33_34_ms += int(ms > 33.34)
			bucket.over_50_ms += int(ms > 50.0)
		else:
			transitions += 1
	previous_us = now_us
	previous_phase = phase

func percentile(bucket: Dictionary, fraction: float) -> Variant:
	if bucket.count == 0:
		return null
	var target := ceili(bucket.count * fraction)
	var total := 0
	for i in BIN_COUNT:
		total += bucket.histogram[i]
		if total >= target:
			# null plus overflow count signals an unrepresentable percentile.
			return null if i == BIN_COUNT - 1 else i * BIN_MS
	return null

func report(now_us: int) -> Dictionary:
	var phases := {}
	for phase in PHASES:
		var b: Dictionary = buckets[phase]
		phases[phase] = {
			"frames": b.count, "sampled_seconds": b.sum_ms / 1000.0,
			"mean_ms": b.sum_ms / b.count if b.count else null,
			"min_ms": b.min_ms if b.count else null, "max_ms": b.max_ms if b.count else null,
			"p50_ms": percentile(b, 0.50), "p95_ms": percentile(b, 0.95), "p99_ms": percentile(b, 0.99),
			"over_33_34_ms": b.over_33_34_ms, "over_50_ms": b.over_50_ms,
			"overflow_frames": b.histogram[BIN_COUNT - 1],
		}
	return {
		"schema": 1, "metadata": metadata, "phases": phases,
		"elapsed_wall_seconds": maxf(0, now_us - started_us) / 1000000.0,
		"transition_intervals_excluded": transitions,
		"measurement": "process interval wall time; includes scheduling; not GPU frame time",
		"percentile_resolution_ms": BIN_MS, "percentile_overflow_at_ms": 2000.0,
		"peak_engine_static_bytes": peak_engine_static_bytes,
		"memory_scope": "Godot static allocations only; not OS resident or GPU memory",
		"temperature": null, "os_resident_bytes": null,
	}

func write_json(path: String, now_us: int) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error != OK:
		return error
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(report(now_us), "\t"))
	file.flush()
	return file.get_error()
