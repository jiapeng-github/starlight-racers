extends Node
func _ready() -> void: call_deferred("run")
func run() -> void:
	get_window().always_on_top=true
	get_window().content_scale_size=Vector2i.ZERO
	var phone := "--phone" in OS.get_cmdline_user_args()
	var output := "res://docs/previews/nitro/phone" if phone else "res://docs/previews/nitro"
	DirAccess.make_dir_recursive_absolute(output)
	get_window().size=Vector2i(844,390) if phone else Vector2i(1280,720)
	var reports: Array[Dictionary]=[]
	for config in Content.vehicles:
		var path:="/tmp/starlight-nitro-"+config.id+("-phone" if phone else "")
		DirAccess.make_dir_recursive_absolute(path)
		var race:=RaceSession.new()
		add_child(race)
		race.setup(Content.maps[0],config,QualityProfile.apply(get_viewport()),true,false,false)
		RaceAudio.set_volume(0)
		var canvas:=CanvasLayer.new()
		add_child(canvas)
		var hud:=RaceHUD.new()
		hud.session=race
		hud.safe_override=Rect2(36,0,784,390) if phone else Rect2()
		canvas.add_child(hud)
		while race.phase==RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
		var frames: Array[String]=[]
		for tick in 480:
			var index:=race.track.nearest_sample(race.car.global_position)
			var direction:=race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
			direction.y=0
			var turn:=clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
			Input.action_release("steer_left")
			Input.action_release("steer_right")
			Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
			if tick==150: DriveInput.key_boost=true
			await get_tree().physics_frame
			if tick%3==0:
				RenderingServer.force_draw()
				var file:="%s/%04d.jpg"%[path,frames.size()]
				get_viewport().get_texture().get_image().save_jpg(file,.94)
				frames.append(file)
			if tick in [144,165,210,276,312]:
				RenderingServer.force_draw()
				get_viewport().get_texture().get_image().save_png(output+"/%s-%03d.png"%[config.id,tick])
		reports.append({"vehicle":config.id,"fps":20,"seconds":8,"boost_start":2.5,"quality":"high","rescues":race.rescues,"frames":frames})
		canvas.queue_free()
		await get_tree().process_frame
		race.queue_free()
		for i in 3: await get_tree().process_frame
	DriveInput.clear()
	FileAccess.open(output+"/capture.json",FileAccess.WRITE).store_string(JSON.stringify(reports,"\t"))
	print("NITRO CAPTURE COMPLETE")
	OS.delay_msec(100)
	get_tree().quit()
