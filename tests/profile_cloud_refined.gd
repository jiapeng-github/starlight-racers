extends Node
const OUT := "res://docs/previews/cloud-refined/desktop-profile.json"
func _ready() -> void: call_deferred("run")
func run() -> void:
	get_window().always_on_top=true
	get_window().content_scale_size=Vector2i.ZERO
	get_window().size=Vector2i(1280,720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var rows: Array[Dictionary]=[]
	for quality in ["high"]:
		var race:=RaceSession.new()
		add_child(race)
		race.setup(Content.maps[0],Content.vehicles[0],QualityProfile.apply(get_viewport(),quality),true,false,true)
		Engine.max_fps=0
		race.set_physics_process(false)
		race.camera.set_physics_process(false)
		race.car.set_physics_process(false)
		for opponent in race.opponents: opponent.set_physics_process(false)
		RaceAudio.set_volume(0)
		var canvas:=CanvasLayer.new()
		add_child(canvas)
		var hud:=RaceHUD.new()
		hud.session=race
		canvas.add_child(hud)
		for fraction in [.42,.48,.55]:
			race.car.reset_to(race.route.pose(race.route.length*fraction))
			race.camera.snap()
			for opponent in race.opponents: opponent.transform=race.route.pose(race.route.length*fraction+25,opponent.lane)
			for i in 90: await get_tree().process_frame
			var times: Array[float]=[]
			var last:=Time.get_ticks_usec()
			for i in 180:
				await get_tree().process_frame
				var now:=Time.get_ticks_usec()
				times.append((now-last)/1000.0)
				last=now
			times.sort()
			var row:Dictionary={"quality":quality,"fraction":fraction,"frame_ms_median":times[90],"frame_ms_p95":times[171],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"texture_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)}
			rows.append(row)
			print("PROFILE ",JSON.stringify(row))
		canvas.queue_free()
		race.queue_free()
		for i in 5: await get_tree().process_frame
		OS.delay_msec(100)
	FileAccess.open(OUT,FileAccess.WRITE).store_string(JSON.stringify({"engine":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),"resolution":[1280,720],"samples":180,"warmup":90,"vsync":false,"fps_cap":0,"scope":"Desktop stationary rendered scene including HUD. Wall-clock process-frame intervals, NOT isolated GPU timings or mobile benchmark. No pre-polish frame-time baseline.","profiles":QualityProfile.PROFILES,"rows":rows},"\t"))
	print("CLOUD PROFILE COMPLETE")
	get_tree().quit()
