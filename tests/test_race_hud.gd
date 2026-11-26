extends Node
const OUT := "res://docs/previews/race-hud-v2"
var failures := 0
var checks := 0
var pause_count := 0
var rescue_count := 0
var capture := false
func _ready() -> void: call_deferred("run")
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
func settle() -> void:
	for i in 6: await get_tree().process_frame
	if capture: RenderingServer.force_draw()
func shot(name_: String) -> void:
	if capture: get_viewport().get_texture().get_image().save_png(OUT+"/"+name_+".png")
func finger(index: int, at: Vector2, down: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
func click_at(at: Vector2) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event)
		await get_tree().process_frame
func run() -> void:
	capture = OS.get_cmdline_user_args().has("--capture")
	get_window().always_on_top = capture
	get_window().content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(OUT)
	var race := RaceSession.new()
	add_child(race)
	race.setup(Content.maps[0],Content.vehicles[0],QualityProfile.apply(get_viewport(),"high"),true,false,true)
	RaceAudio.set_volume(0)
	race.set_physics_process(false)
	race.car.set_physics_process(false)
	race.camera.set_physics_process(false)
	race.car.reset_to(race.route.pose(race.route.length*.66))
	race.camera.snap()
	race.phase = RaceSession.Phase.RACING
	race.elapsed = 42.8
	race.progress.last_gate = 5
	race.progress.next_gate = 6
	race.car.speed = 86.0/3.6
	for opponent in race.opponents:
		opponent.distance = race.route.length*.66+(18 if opponent.lane<0 else 28)
		opponent.transform = race.route.pose(opponent.distance,opponent.lane)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := RaceHUD.new()
	hud.session = race
	layer.add_child(hud)
	hud.pause_requested.connect(func(): pause_count+=1)
	hud.rescue_requested.connect(func(): rescue_count+=1)
	for dimensions in [Vector2i(1280,720),Vector2i(1280,960),Vector2i(1600,1200),Vector2i(1600,720),Vector2i(844,390),Vector2i(667,375)]:
		get_window().size = dimensions
		hud.safe_override = Rect2(Vector2(36,0),Vector2(dimensions.x-60,dimensions.y)) if dimensions.y<400 else Rect2()
		await settle()
		for scale in [.85,1.0,1.3]:
			hud.control_scale = scale
			hud.relayout()
			await settle()
			var controls := [hud.pads.left,hud.pads.right,hud.pads.boost,hud.pause_button,hud.rescue_button,hud.info,hud.minimap,hud.sector_skin,hud.speed_skin]
			for i in controls.size():
				var bounds: Rect2 = controls[i].get_global_rect()
				check(hud.layout.safe.encloses(bounds),"HUD stays inside safe area %s scale %s"%[dimensions,scale])
				for j in range(i+1,controls.size()):
					check(not bounds.intersects(controls[j].get_global_rect()),"HUD controls stay separated %s scale %s"%[dimensions,scale])
			for action in ["left","right","boost"]:
				check(DriveInput.touch.regions[action]==hud.pads[action].get_global_rect(),"Input region matches visible pad")
			var route_fits := true
			for point in hud.minimap.route:
				route_fits = route_fits and Rect2(Vector2.ZERO,hud.minimap.size).has_point(point)
			check(route_fits,"Minimap reprojects after resize")
			if scale==1.0:
				finger(11,hud.layout.right.get_center(),true)
				await settle()
				check(hud.pads.right.skin=="aqua","Held right control has aqua skin")
				shot("%dx%d"%[dimensions.x,dimensions.y])
				finger(11,hud.layout.right.get_center(),false)
		# Resize must release held input, including pending boost.
		finger(12,hud.layout.left.get_center(),true)
		hud.relayout()
		check(DriveInput.touch.fingers.is_empty() and not DriveInput.touch.boost_pending,"Resize clears input")
	hud.safe_override = Rect2()
	get_window().size = Vector2i(1280,720)
	hud.control_scale = 1.0
	await settle()
	hud.relayout()
	await settle()
	finger(1,hud.layout.left.get_center(),true)
	finger(2,hud.layout.boost.get_center(),true)
	await settle()
	check(DriveInput.steering()<0 and DriveInput.consume_boost(),"Two fingers turn and boost simultaneously")
	check(hud.pads.left.skin=="aqua" and hud.pads.boost.held,"Both pressed states visible")
	finger(1,hud.layout.left.get_center(),false,true)
	finger(2,hud.layout.boost.get_center(),false)
	await settle()
	check(DriveInput.steering()==0 and not DriveInput.touch.is_held("boost"),"Canceled/released touches clear")
	await click_at(hud.pause_button.get_global_rect().get_center())
	await click_at(hud.rescue_button.get_global_rect().get_center())
	check(pause_count==1 and rescue_count==1,"GUI pause and rescue each receive one click")
	check(not DriveInput.touch.boost_pending,"Rescue does not also activate boost")
	race.car.cooldown_remaining = 3.2
	await settle()
	check(hud.pad_labels.boost.text=="4 秒" and hud.pads.boost.skin=="cooldown","Cooldown is readable and changes button state")
	shot("cooldown")
	race.car.cooldown_remaining = 0
	race.tutorial = DriveTutorial.new()
	await settle()
	check(hud.tutorial_label.visible and hud.skip_button.visible,"Teaching is preserved")
	shot("tutorial")
	await click_at(hud.skip_button.get_global_rect().get_center())
	await settle()
	check(race.tutorial.step==DriveTutorial.Step.DONE and not hud.tutorial_label.visible,"Skip teaching remains interactive")
	# On a tablet the steering finger can already own mouse emulation. The
	# second finger must be able to skip through raw touch dispatch alone.
	race.tutorial = DriveTutorial.new()
	race.tutorial_notified = false
	await settle()
	var steering_point := hud.pads.left.get_global_rect().get_center() as Vector2
	var skip_point := hud.skip_button.get_global_rect().get_center()
	finger(0, steering_point, true)
	await settle()
	finger(1, skip_point, true)
	await settle()
	finger(1, skip_point, false, true)
	await settle()
	check(race.tutorial.step != DriveTutorial.Step.DONE, "Canceled touch does not skip the lesson")
	finger(1, skip_point, true)
	await settle()
	finger(1, skip_point, false)
	await settle()
	check(race.tutorial.status == "skipped" and race.tutorial_notified and not hud.skip_button.visible, "A second finger can tap Skip while steering")
	check(DriveInput.steering() < 0, "Skipping does not interrupt the steering finger")
	finger(0, steering_point, false)
	var ranked_info_width := hud.info.size.x
	race.friendly = false
	hud.relayout()
	await settle()
	check(not hud.rank.visible and not hud.rank_total.visible and not hud.medal.visible, "Free drive hides the rank and trophy")
	check(hud.info.size.x < ranked_info_width and hud.info.get_global_rect().encloses(hud.timer.get_global_rect()), "Practice timing fits the compact info panel")
	check(hud.lap.visible and hud.timer.visible, "Free drive still shows laps and time")
	shot("free-drive")
	race.phase = RaceSession.Phase.COUNTDOWN
	race.countdown = 2
	await settle()
	check(hud.message.text=="2","Countdown remains visible")
	shot("countdown")
	get_window().size = Vector2i(667,375)
	hud.safe_override = Rect2(36,0,607,375)
	race.phase = RaceSession.Phase.RACING
	race.tutorial = DriveTutorial.new()
	race.tutorial.step = DriveTutorial.Step.RESCUE
	await settle()
	hud.relayout()
	await settle()
	check(hud.layout.safe.encloses(hud.tutorial_label.get_global_rect()),"Phone teaching stays inside safe area")
	check(hud.tutorial_label.get_visible_line_count()==hud.tutorial_label.get_line_count(),"Phone teaching text is not vertically clipped")
	check(not hud.tutorial_label.get_global_rect().intersects(hud.skip_button.get_global_rect()),"Phone teaching and skip remain separate")
	shot("phone-tutorial")
	DriveInput.clear()
	layer.queue_free()
	race.queue_free()
	await settle()
	print("RACE HUD: %d checks, %d failures"%[checks,failures])
	get_tree().quit(0 if failures==0 else 1)
