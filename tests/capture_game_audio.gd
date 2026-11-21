extends Node
var app: Node
var recording: AudioEffectRecord
var rows: Array[Dictionary] = []
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")
func run() -> void:
	Engine.max_fps = 60
	SaveStore.data = SaveStore.defaults()
	SaveStore.data.settings.tutorial_status = "completed"
	GameAudio.set_suspended(false)
	GameAudio.apply_settings()
	var bus := AudioServer.get_bus_index("GameMix")
	recording = AudioEffectRecord.new()
	recording.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus,recording)
	app = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await get_tree().create_timer(1).timeout
	if "--settings-only" in OS.get_cmdline_user_args():
		GameAudio.set_muted(true)
		for dimensions in [Vector2i(1280,720),Vector2i(844,390)]:
			get_window().size = dimensions
			app._relayout()
			app.settings_button.pressed.emit()
			for i in 12: await get_tree().process_frame
			RenderingServer.force_draw()
			get_viewport().get_texture().get_image().save_png("res://docs/previews/audio/settings-%dx%d.png"%[dimensions.x,dimensions.y])
			app.settings_overlay.hide()
		app.queue_free()
		GameAudio.shutdown()
		await get_tree().create_timer(.2).timeout
		print("AUDIO SETTINGS CAPTURE: 2 images saved")
		get_tree().quit()
		return
	await record("garage",8)
	for index in 2:
		app.map_choice.select(index)
		app.vehicle_choice.select(index)
		await app.start_race()
		await record("cloud" if index == 0 else "aurora",14)
		await app.show_menu()
		await get_tree().create_timer(.5).timeout
	FileAccess.open("res://docs/previews/audio/engine-capture.json",FileAccess.WRITE).store_string(JSON.stringify({"scope":"Real-time Godot audio-bus recording with actual app, race physics, scripted steering and boost; headless Dummy output. No post-mixing or external music overlay.","driver":AudioServer.get_driver_name(),"clips":rows},"\t"))
	app.queue_free()
	GameAudio.shutdown()
	await get_tree().create_timer(.2).timeout
	print("AUDIO CAPTURE: 3 clips saved")
	get_tree().quit()
func record(key: String, duration: float) -> void:
	recording.set_recording_active(true)
	var began := Time.get_ticks_msec()
	var boosted := false
	while (Time.get_ticks_msec()-began)/1000.0 < duration:
		if is_instance_valid(app.session) and app.session.phase == RaceSession.Phase.RACING:
			var race: RaceSession = app.session
			var index := race.track.nearest_sample(race.car.global_position)
			var direction := race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
			direction.y = 0
			var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
			Input.action_release("steer_left")
			Input.action_release("steer_right")
			Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
			if race.elapsed > 2 and not boosted:
				DriveInput.key_boost = true
				boosted = true
		await get_tree().process_frame
	recording.set_recording_active(false)
	var sound := recording.get_recording()
	var path := "res://docs/previews/audio/%s-engine-mix.wav"%key
	var error := sound.save_to_wav(path)
	rows.append({"scene":key,"seconds":sound.get_length(),"bytes":sound.data.size(),"save_error":error,"path":path})
