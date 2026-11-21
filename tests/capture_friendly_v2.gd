extends Node
const OUT := "res://docs/previews/friendly-v2"
func _ready() -> void: call_deferred("run")
func shot(file: String) -> void:
	RenderingServer.force_draw()
	get_viewport().get_texture().get_image().save_png(OUT+"/"+file+".png")
func run() -> void:
	get_window().always_on_top = true
	get_window().content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(OUT)
	for dimensions in [Vector2i(1280,720),Vector2i(844,390),Vector2i(1280,960)]:
		get_window().size = dimensions
		for config in Content.vehicles:
			var race := RaceSession.new()
			add_child(race)
			race.setup(Content.maps[0],config,QualityProfile.apply(get_viewport()),true,false,true)
			RaceAudio.set_volume(0)
			var layer := CanvasLayer.new()
			add_child(layer)
			var hud := RaceHUD.new()
			hud.session = race
			hud.safe_override = Rect2(36,0,784,390) if dimensions.y == 390 else Rect2()
			layer.add_child(hud)
			while race.phase == RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
			var captured_pass := false
			for tick in 720:
				var index := race.track.nearest_sample(race.car.global_position)
				var direction := race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
				direction.y = 0
				var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
				Input.action_release("steer_left")
				Input.action_release("steer_right")
				Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
				if tick == 240: DriveInput.key_boost = true
				await get_tree().physics_frame
				if tick in [90,210]:
					shot("%s-%dx%d-%d"%[config.id,dimensions.x,dimensions.y,tick])
				if not captured_pass and race.feedback_kind == "overtake" and race.feedback_remaining < 2.4 and race.feedback_remaining > 1:
					shot("%s-%dx%d-pass"%[config.id,dimensions.x,dimensions.y])
					captured_pass = true
			DriveInput.clear()
			layer.queue_free()
			race.queue_free()
			for i in 4: await get_tree().process_frame
	print("FRIENDLY V2 CAPTURE COMPLETE")
	OS.delay_msec(100)
	get_tree().quit()
