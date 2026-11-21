extends Node
var checks := 0
var failures := 0
func _ready() -> void: call_deferred("run")
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
func frames(count: int = 3) -> void:
	for i in count: await get_tree().process_frame
func run() -> void:
	get_window().content_scale_size = Vector2i.ZERO
	var race := RaceSession.new()
	add_child(race)
	race.setup(Content.maps[0],Content.vehicles[0],QualityProfile.PROFILES.high,true,false,true)
	RaceAudio.set_volume(0)
	race.set_physics_process(false)
	race.car.set_physics_process(false)
	race.camera.set_physics_process(false)
	# Keep the other three racers behind for the isolated two-opponent pass fixture.
	for i in range(2,race.opponents.size()): race.opponents[i].distance = -100
	race.phase = RaceSession.Phase.RACING
	race.car.reset_to(race.route.pose(40))
	race.opponents[0].distance = 50
	race.opponents[1].distance = 90
	race._reset_pass_tracking()
	race.opponents[0].distance = 35
	race._update_race_feedback(.2)
	check(race.feedback_serial == 0,"Brief overlap cannot announce a pass")
	race._update_race_feedback(.2)
	check(race.feedback_kind == "overtake" and race.placement() == 2,"Sustained physical pass announces second place")
	var serial := race.feedback_serial
	for distance in [39.5,40.5,39.8,40.1]:
		race.opponents[0].distance = distance
		race._update_race_feedback(.5)
	check(race.feedback_serial == serial,"Side by side jitter does not spam overtakes")
	race.opponents[0].finish_time = 150
	race.opponents[0].distance = 20
	race._update_race_feedback(.5)
	check(race.feedback_serial == serial and race.placement() == 3,"Finished partner cannot be overtaken in results")
	race.opponents[0].finish_time = -1
	race.rescue(true)
	race._update_race_feedback(.5)
	check(race.feedback_serial == serial and race.feedback_remaining == 0,"Rescue suppresses false overtake messages")
	race.progress.completed_laps = 1
	race._update_race_feedback(.1)
	check(race.feedback_kind == "last_lap","Entering final lap announces it")
	serial = race.feedback_serial
	race._update_race_feedback(.5)
	check(race.feedback_serial == serial,"Final lap is announced only once")
	race._show_feedback("pass","overtake",1)
	check(race.feedback_kind == "last_lap","Last lap message has priority over a pass")
	var remaining := race.feedback_remaining
	race.set_physics_process(true)
	get_tree().paused = true
	await frames()
	check(race.feedback_remaining == remaining,"Pausing freezes feedback duration")
	get_tree().paused = false
	for i in 3: await get_tree().physics_frame
	check(race.feedback_remaining < remaining,"Resuming advances feedback duration")
	race.set_physics_process(false)
	race.progress = RaceProgress.new(race.track.gates.size(),race.map.laps)
	race.car.reset_to(race.track.spawn_at())
	race.camera.snap()
	race.feedback_remaining = 0
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := RaceHUD.new()
	hud.session = race
	layer.add_child(hud)
	for dimensions in [Vector2i(1280,720),Vector2i(1280,960),Vector2i(844,390)]:
		get_window().size = dimensions
		hud.safe_override = Rect2(36,0,784,390) if dimensions.y == 390 else Rect2()
		await frames()
		hud.relayout()
		var font_size := 0
		for distance in [18.0,36.0,62.0]:
			for i in race.opponents.size():
				race.opponents[i].transform = race.route.pose(distance+i*8,race.opponents[i].lane)
			await frames()
			check(hud.partner_tags[0].visible,"Partner name visible at %.0fm / %s"%[distance,dimensions])
			var current := hud.partner_tags[0].get_theme_font_size("font_size")
			if font_size == 0: font_size = current
			check(current == font_size and current <= 21,"Approach never enlarges partner font")
			for tag in hud.partner_tags:
				if tag.visible:
					check(hud.layout.safe.encloses(tag.get_rect()),"Name stays within mobile safe area")
			race.feedback_remaining = 1
			race.feedback_text = "最后一圈，向终点出发！"
			await frames()
			check(hud.feedback.visible and hud.layout.safe.encloses(hud.feedback.get_rect()),"Race feedback fits supported screen")
			race.feedback_remaining = 0
		race.opponents[0].global_position = race.camera.global_position + race.camera.global_basis.z*10
		await frames()
		check(not hud.partner_tags[0].visible,"Name behind camera is hidden")
		race.opponents[0].global_position = race.camera.global_position-race.camera.global_basis.z*130
		await frames()
		check(not hud.partner_tags[0].visible,"Distant labels do not clutter track")
	race.opponents[0].transform = race.route.pose(18,race.opponents[0].lane)
	await frames()
	check(hud.partner_tags[0].visible,"Occlusion fixture begins with visible partner")
	var wall := StaticBody3D.new()
	var anchor := race.opponents[0].global_position+Vector3.UP*race.opponents[0].nameplate_height
	wall.position = race.camera.global_position.lerp(anchor,.65)
	var shape := BoxShape3D.new()
	shape.size = Vector3(8,8,1)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	add_child(wall)
	for i in 3: await get_tree().physics_frame
	await frames()
	check(not hud.partner_tags[0].visible,"Partner label behind track collision is hidden")
	wall.queue_free()
	# Both racers finish within one physics step; compare intersection times, not flags.
	for opponent_time in [100.08,100.01,100.02]:
		race.progress = RaceProgress.new(race.track.gates.size(),race.map.laps)
		race.progress.completed_laps = race.map.laps-1
		race.progress.last_gate = race.track.gates.size()-1
		race.progress.next_gate = 0
		race.phase = RaceSession.Phase.RACING
		race.final_place = 0
		race.elapsed = 100
		var gate := race.track.gates[0]
		var forward := -gate.basis.z
		race.previous_position = gate.origin-forward*.2+gate.basis.y
		race.car.global_position = gate.origin+forward*.8+gate.basis.y
		race.opponents[0].finish_time = opponent_time
		race.opponents[1].finish_time = -1
		race.opponents[1].distance = 50
		race._physics_process(.1)
		check(is_equal_approx(race.elapsed,100.02),"Player finish time interpolates the actual finish plane intersection")
		check(race.final_place == (2 if opponent_time < 100.02 else 1),"Close finish compares actual arrival time; exact ties favor child (player=%.9f partner=%.9f place=%d)"%[race.elapsed,opponent_time,race.final_place])
	layer.queue_free()
	race.queue_free()
	await frames()
	print("FRIENDLY FEEDBACK: %d checks, %d failures"%[checks,failures])
	get_tree().quit(0 if failures == 0 else 1)
