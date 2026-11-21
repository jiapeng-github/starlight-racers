extends Node

const OUT := "res://builds/six-racers"

func _ready() -> void: call_deferred("run")

func run() -> void:
	if not "--test-mode" in OS.get_cmdline_user_args():
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	get_window().content_scale_size = Vector2i.ZERO
	for dimensions in [Vector2i(1280,720), Vector2i(844,390)]:
		get_window().size = dimensions
		var race := RaceSession.new()
		add_child(race)
		race.setup(Content.maps[0], Content.vehicles[0], QualityProfile.apply(get_viewport()), true, false, true)
		RaceAudio.set_volume(0)
		var layer := CanvasLayer.new()
		add_child(layer)
		var hud := RaceHUD.new()
		hud.session = race
		hud.safe_override = Rect2(36,0,772,390) if dimensions.x == 844 else Rect2()
		layer.add_child(hud)
		for i in 12: await get_tree().physics_frame
		RenderingServer.force_draw()
		get_viewport().get_texture().get_image().save_png(OUT+"/grid-%dx%d.png"%[dimensions.x,dimensions.y])
		while race.phase == RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
		for tick in 600:
			var nearest := race.track.nearest_sample(race.car.global_position)
			var direction := race.track.points[(nearest+3)%race.track.points.size()]-race.car.global_position
			direction.y = 0
			var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
			DriveInput.clear()
			Input.action_press("steer_right" if turn > 0 else "steer_left", absf(turn))
			if tick == 260: DriveInput.key_boost = true
			await get_tree().physics_frame
			if tick in [190,300,540]:
				RenderingServer.force_draw()
				get_viewport().get_texture().get_image().save_png(OUT+"/race-%dx%d-%d.png"%[dimensions.x,dimensions.y,tick])
		layer.queue_free()
		race.queue_free()
		for i in 3: await get_tree().process_frame
	print("FRIENDLY FIELD CAPTURE: actual high-quality grid and driving, tablet and phone")
	get_tree().quit()
