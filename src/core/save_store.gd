extends Node

const SAVE_PATH := "user://profile_v1.json"
var storage_path := SAVE_PATH
var data: Dictionary = defaults()
var last_error: Error = OK

static func defaults() -> Dictionary:
	return {
		"version": 1,
		"settings": {"quality": "high", "control_scale": 1.0, "sfx_volume": 0.7, "music_volume": 0.5, "audio_muted": false, "assist": true, "tutorial_status": "new"},
		"garage": {"map_id": "cloud_carnival", "vehicle_id": "comet", "mode": "friendly"},
		"records": {},
	}

static func sanitize(raw: Variant) -> Dictionary:
	var clean := defaults()
	if not raw is Dictionary or raw.get("version") != 1:
		return clean
	var settings: Variant = raw.get("settings", {})
	if settings is Dictionary:
		# Retired quality settings migrate to high without changing other preferences.
		clean.settings.quality = "high"
		var scale: Variant = settings.get("control_scale", 1.0)
		if (scale is float or scale is int) and is_finite(float(scale)):
			clean.settings.control_scale = clampf(float(scale), 0.85, 1.3)
		var volume: Variant = settings.get("sfx_volume", 0.7)
		if (volume is float or volume is int) and is_finite(float(volume)):
			clean.settings.sfx_volume = clampf(float(volume), 0.0, 1.0)
		var music: Variant = settings.get("music_volume", 0.5)
		if (music is float or music is int) and is_finite(float(music)):
			clean.settings.music_volume = clampf(float(music), 0.0, 1.0)
		# Existing all-sound mute remains silent when music is introduced.
		clean.settings.audio_muted = settings.get("audio_muted", clean.settings.sfx_volume <= 0.001) == true
		if settings.get("assist") is bool:
			clean.settings.assist = settings.assist
		if settings.get("tutorial_status") in ["new", "skipped", "completed"]:
			clean.settings.tutorial_status = settings.tutorial_status
	var garage: Variant = raw.get("garage")
	if garage is Dictionary:
		for field in ["map_id", "vehicle_id"]:
			if garage.get(field) is String and not garage[field].is_empty():
				clean.garage[field] = garage[field]
		if garage.get("mode") in ["friendly", "practice"]:
			clean.garage.mode = garage.mode
	var records: Variant = raw.get("records", {})
	if records is Dictionary:
		for key in records:
			var value: Variant = records[key]
			if (value is float or value is int) and is_finite(float(value)) and value > 0:
				clean.records[str(key)] = float(value)
	return clean

func _ready() -> void:
	if "--test-mode" in OS.get_cmdline_user_args():
		storage_path = "res://.godot/test_profile_v1.json"
		return
	if FileAccess.file_exists(storage_path):
		data = sanitize(JSON.parse_string(FileAccess.get_file_as_string(storage_path)))

func flush() -> Error:
	var temporary := storage_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		last_error = FileAccess.get_open_error()
		return last_error
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	last_error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(storage_path))
	return last_error

func save_record(key: String, seconds: float) -> bool:
	if not is_finite(seconds) or seconds <= 0:
		return false
	var previous: float = float(data.records.get(key, INF))
	if seconds >= previous:
		return false
	data.records[key] = seconds
	flush()
	return true
