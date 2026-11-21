extends Node
const FRAMES := "/tmp/starlight-cloud-refined-drive-frames"
const REPORT := "res://docs/previews/cloud-refined/driving-capture.json"
func _ready() -> void: call_deferred("run")
func run() -> void:
	get_window().always_on_top=true
	get_window().content_scale_size=Vector2i.ZERO
	get_window().size=Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(FRAMES)
	var race:=RaceSession.new()
	add_child(race)
	race.setup(Content.maps[0],Content.vehicles[0],QualityProfile.apply(get_viewport(),"high"),true,false,true)
	RaceAudio.set_volume(0)
	var layer:=CanvasLayer.new()
	add_child(layer)
	var hud:=RaceHUD.new()
	hud.session=race
	layer.add_child(hud)
	while race.phase==RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
	var report: Array[Dictionary]=[]
	for tick in 6000:
		var index:=race.track.nearest_sample(race.car.global_position)
		var direction:=race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
		direction.y=0
		var turn:=clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
		Input.action_release("steer_left")
		Input.action_release("steer_right")
		Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
		await get_tree().physics_frame
		if tick%5==0:
			RenderingServer.force_draw()
			var file:="%s/%04d.jpg"%[FRAMES,report.size()]
			get_viewport().get_texture().get_image().save_jpg(file,.93)
			report.append({"file":file,"tick":tick,"elapsed":race.elapsed,"fraction":float(index)/race.track.points.size(),"position":[race.car.position.x,race.car.position.y,race.car.position.z]})
		if race.progress.completed_laps>=1: break
	DriveInput.clear()
	var result:Dictionary={"engine":Engine.get_version_info().string,"resolution":[960,540],"fps":12,"physics_fps":60,"source":"Unmodified Godot viewport captured during actual ArcadeVehicle physics. Deterministic test steering; no compositing. Silent video.","laps":race.progress.completed_laps,"rescues":race.rescues,"elapsed":race.elapsed,"frames":report}
	FileAccess.open(REPORT,FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("CLOUD DRIVE CAPTURE: frames=%d laps=%d rescues=%d elapsed=%.2f"%[report.size(),race.progress.completed_laps,race.rescues,race.elapsed])
	var success:=race.progress.completed_laps>=1 and race.rescues==0
	layer.queue_free()
	await get_tree().process_frame
	race.queue_free()
	for i in 3: await get_tree().process_frame
	OS.delay_msec(100)
	get_tree().quit(0 if success else 1)
