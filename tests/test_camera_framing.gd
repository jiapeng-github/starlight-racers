extends Node
const Metrics=preload("res://tests/camera_framing_metrics.gd")
var checks:=0
var failures:=0
func _ready() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func run() -> void:
	get_window().size=Vector2i(1280,720)
	var rows: Array[Dictionary]=[]
	for config in Content.vehicles:
		var race:=RaceSession.new()
		add_child(race)
		race.setup(Content.maps[0],config,QualityProfile.apply(get_viewport(),"high"),true,false,true)
		RaceAudio.set_volume(0)
		while race.phase==RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
		var min_top:=1.0
		var max_bottom:=0.0
		var min_height:=1.0
		var max_height:=0.0
		var min_left:=1.0
		var max_right:=0.0
		var samples:=0
		for tick in 6000:
			var index:=race.track.nearest_sample(race.car.global_position)
			var direction:=race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
			direction.y=0
			var turn:=clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
			Input.action_release("steer_left")
			Input.action_release("steer_right")
			Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
			await get_tree().physics_frame
			if tick%15==0:
				var rect:=Metrics.measure(race.car,race.camera)
				min_top=minf(min_top,rect.position.y)
				max_bottom=maxf(max_bottom,rect.end.y)
				min_left=minf(min_left,rect.position.x)
				max_right=maxf(max_right,rect.end.x)
				min_height=minf(min_height,rect.size.y)
				max_height=maxf(max_height,rect.size.y)
				samples+=1
			if race.progress.completed_laps>=1: break
		DriveInput.clear()
		check(race.progress.completed_laps>=1 and race.rescues==0,config.id+" completes actual camera validation lap without rescue")
		check(min_left>.04 and max_right<.96 and min_top>.35 and max_bottom<.96,config.id+" entire visible model stays inside driving frame")
		check(min_height>.18 and max_height<.50,config.id+" conservative model bounds occupy less than half the screen height throughout lap")
		rows.append({"vehicle":config.id,"samples":samples,"top_min":min_top,"bottom_max":max_bottom,"left_min":min_left,"right_max":max_right,"height_min":min_height,"height_max":max_height,"laps":race.progress.completed_laps,"rescues":race.rescues})
		# Clear, translating target must converge to exactly the same framing as snap.
		race.car.active=false
		race.car.global_position=Vector3(0,200,0)
		race.camera.snap()
		var start:=race.camera.global_position-race.car.global_position
		for i in 1200:
			race.car.global_position+=-race.car.global_basis.z*.5
			race.camera._update_camera(1-exp(-6.0/60.0))
		check((race.camera.global_position-race.car.global_position-start).length()<.002,config.id+" moving camera does not creep inward over 20 seconds")
		race.queue_free()
		for i in 3: await get_tree().process_frame
	var output := "res://docs/previews/driving-camera/framing-metrics-high.json"
	var error := DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE) if error == OK else null
	if file == null:
		check(false, "Cannot write camera metrics to " + output)
	else:
		file.store_string(JSON.stringify({"quality":"high","resolution":[1280,720],"source":"Full actual physics lap per car. Visible mesh AABB corners projected every 15 ticks; conservative bounds, not pixel silhouettes.","rows":rows},"\t"))
		file.close()
	print("CAMERA METRICS ",JSON.stringify(rows))
	print("CAMERA FRAMING: %d checks, %d failures"%[checks,failures])
	OS.delay_msec(100)
	get_tree().quit(1 if failures else 0)
