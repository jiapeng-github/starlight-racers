extends Node

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	var race := RaceSession.new()
	add_child(race)
	var error := race.setup(Content.maps[0], Content.vehicles[0], QualityProfile.apply(get_viewport(), "high"), false)
	if error != OK:
		get_tree().quit(1)
		return
	RaceAudio.set_volume(0)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var hud := RaceHUD.new()
	hud.session = race
	canvas.add_child(hud)
	race.phase = RaceSession.Phase.RACING
	race.car.active = true
	race.car.assist_enabled = false
	var captured: Array[int] = []
	for tick in 650:
		var index := race.track.nearest_sample(race.car.global_position)
		var direction := race.track.points[(index + 3) % race.track.points.size()] - race.car.global_position
		direction.y = 0
		var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(), Vector3.UP) * 2, -1, 1)
		Input.action_release("steer_left")
		Input.action_release("steer_right")
		Input.action_press("steer_right" if turn > 0 else "steer_left", absf(turn))
		await get_tree().physics_frame
		for station in [12, 22, 33]:
			if index >= station and not captured.has(station):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://docs/previews/hill-%d-v03.png" % station)
				captured.append(station)
	DriveInput.clear()
	race.queue_free()
	await get_tree().process_frame
	OS.delay_msec(100)
	await get_tree().process_frame
	print("HILL PREVIEW: %d positions captured" % captured.size())
	get_tree().quit(0 if captured.size() == 3 else 1)
