extends Node
var folder := "res://docs/previews/driving-camera-high"
func _ready() -> void: call_deferred("run")
func run() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	get_window().always_on_top=true
	get_window().content_scale_size=Vector2i.ZERO
	var rows: Array[Dictionary]=[]
	for config in Content.vehicles:
		var race:=RaceSession.new()
		add_child(race)
		race.setup(Content.maps[0],config,QualityProfile.apply(get_viewport(),"high"),true,false,true)
		RaceAudio.set_volume(0)
		var layer:=CanvasLayer.new()
		add_child(layer)
		var hud:=RaceHUD.new()
		hud.session=race
		layer.add_child(hud)
		for size in [Vector2i(1280,720),Vector2i(1280,960),Vector2i(844,390)]:
			get_window().size=size
			hud.safe_override=Rect2(Vector2(36,0),Vector2(size.x-60,size.y)) if size.y<400 else Rect2()
			for i in 4: await get_tree().process_frame
			hud.relayout()
			for fraction in [0.0,0.42,0.66,0.79]:
				race.car.reset_to(race.route.pose(race.route.length*fraction))
				race.camera.snap()
				race.phase=RaceSession.Phase.RACING
				race.car.active=true
				for tick in 156:
					var index:=race.track.nearest_sample(race.car.global_position)
					var direction:=race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
					direction.y=0
					var turn:=clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
					Input.action_release("steer_left")
					Input.action_release("steer_right")
					Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
					await get_tree().physics_frame
				RenderingServer.force_draw()
				var file:="%s-%dx%d-%02d.png"%[config.id,size.x,size.y,int(fraction*100)]
				get_viewport().get_texture().get_image().save_png(folder+"/"+file)
				rows.append({"file":file,"vehicle":config.id,"size":[size.x,size.y],"start_fraction":fraction,"speed_kmh":race.car.speed*3.6,"camera_distance":race.camera.global_position.distance_to(race.car.global_position),"scenery_script":race.track.get_node("CloudScenery").get_script().resource_path,"rescues":race.rescues})
		layer.queue_free()
		await get_tree().process_frame
		race.queue_free()
		for i in 3: await get_tree().process_frame
	DriveInput.clear()
	FileAccess.open(folder+"/capture.json",FileAccess.WRITE).store_string(JSON.stringify({"quality":"high","physics_hz":60,"ticks_per_sample":156,"source":"Actual physics driving with test steering; not frozen camera. Each segment starts from a reset, then drives for 2.6 seconds.","rows":rows},"\t"))
	print("DRIVING CAMERA CAPTURE COMPLETE ",folder)
	get_tree().quit()
