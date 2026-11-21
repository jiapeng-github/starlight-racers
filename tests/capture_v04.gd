extends Node

# Fixed stations/camera make visual comparison independent of driving timing.
func _ready() -> void:
	call_deferred("run")

func settle() -> void:
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

func run() -> void:
	get_window().always_on_top = true
	var directory := "res://docs/previews/art-v04/gameplay"
	DirAccess.make_dir_recursive_absolute(directory)
	var manifest := {"source": "desktop Godot render, not mobile", "engine": Engine.get_version_info().string, "frames": []}
	for quality in ["high"]:
		var race := RaceSession.new()
		add_child(race)
		if race.setup(Content.maps[0], Content.vehicles[0], QualityProfile.apply(get_viewport(), quality), true, true) != OK:
			get_tree().quit(1)
			return
		race.set_physics_process(false)
		race.phase = RaceSession.Phase.RACING
		race.car.active = false
		race.camera.set_physics_process(false)
		RaceAudio.set_volume(0)
		var canvas := CanvasLayer.new()
		add_child(canvas)
		var hud := RaceHUD.new()
		hud.session = race
		canvas.add_child(hud)
		for station in [12, 22, 33]:
			var at := race.track.points[station]
			var forward := (race.track.points[station + 1] - race.track.points[station - 1]).normalized()
			race.car.reset_to(Transform3D(Basis.looking_at(forward, Vector3.UP), at + Vector3.UP * 0.75))
			race.camera.snap()
			race.tutorial.step = DriveTutorial.Step.DONE
			await settle()
			var filename := "%s/%s-station-%d.png" % [directory, quality, station]
			get_viewport().get_texture().get_image().save_png(filename)
			manifest.frames.append({"path": filename, "quality": quality, "station": station, "camera_transform": str(race.camera.global_transform), "car_position": str(race.car.global_position)})
		if quality == "high":
			for size in [Vector2i(1280, 720), Vector2i(1280, 960), Vector2i(1280, 800), Vector2i(1600, 720)]:
				get_window().size = size
				race.tutorial.step = DriveTutorial.Step.TURN
				await settle()
				get_viewport().get_texture().get_image().save_png("%s/tutorial-%dx%d.png" % [directory, size.x, size.y])
			get_window().size = Vector2i(1280, 720)
		canvas.queue_free()
		race.queue_free()
		await settle()
	var file := FileAccess.open(directory + "/capture-manifest.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest, "\t"))
	file.close()
	print("V04 CAPTURE: six fixed views and four tutorial layouts")
	get_tree().quit()
