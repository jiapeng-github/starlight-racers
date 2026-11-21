extends Node
const OUT := "res://docs/previews/friendly-v2"
func _ready() -> void: call_deferred("run")
func run() -> void:
	if "--test-mode" not in OS.get_cmdline_user_args():
		get_tree().quit(1)
		return
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = Vector2i(1280,720)
	get_window().always_on_top = true
	SaveStore.storage_path = "res://.godot/capture_friendly_finish_profile.json"
	SaveStore.data = SaveStore.defaults()
	SaveStore.data.settings.tutorial_status = "completed"
	DirAccess.make_dir_recursive_absolute(OUT)
	for vehicle_index in Content.vehicles.size():
		var app: Node = load("res://scenes/app.tscn").instantiate()
		add_child(app)
		app.vehicle_choice.select(vehicle_index)
		app.mode_choice.select(0)
		await app.start_race()
		RaceAudio.set_volume(0)
		var race: RaceSession = app.session
		while race.phase == RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
		var last_lap_captured := false
		for tick in 12000:
			if race.phase == RaceSession.Phase.FINISHED: break
			var index := race.track.nearest_sample(race.car.global_position)
			var direction := race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
			direction.y = 0
			var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
			Input.action_release("steer_left")
			Input.action_release("steer_right")
			Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
			await get_tree().physics_frame
			if not last_lap_captured and race.feedback_kind == "last_lap" and race.feedback_remaining < 2.3:
				RenderingServer.force_draw()
				get_viewport().get_texture().get_image().save_png(OUT+"/"+race.vehicle_config.id+"-actual-last-lap.png")
				last_lap_captured = true
		DriveInput.clear()
		for i in 6: await get_tree().process_frame
		if race.phase != RaceSession.Phase.FINISHED:
			push_error("Actual finish capture did not finish")
			get_tree().quit(1)
			return
		RenderingServer.force_draw()
		get_viewport().get_texture().get_image().save_png(OUT+"/"+race.vehicle_config.id+"-actual-finish.png")
		print("ACTUAL FINISH: %s %.3fs place=%d rescues=%d"%[race.vehicle_config.id,race.elapsed,race.final_place,race.rescues])
		app.queue_free()
		for i in 8: await get_tree().process_frame
	print("FRIENDLY ACTUAL FINISH CAPTURE COMPLETE")
	OS.delay_msec(100)
	get_tree().quit()
