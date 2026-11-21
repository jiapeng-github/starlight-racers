extends Node

const OUT := "res://builds/collision-review"
var manifest: Array[Dictionary] = []

func _ready() -> void: call_deferred("run")

func run() -> void:
	if not "--test-mode" in OS.get_cmdline_user_args():
		push_error("Collision capture requires an isolated test profile")
		get_tree().quit(1)
		return
	get_window().size = Vector2i(1280,720)
	get_window().content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(OUT)
	for config in Content.vehicles:
		for scenario in ["wall", "rear"]:
			var folder: String = OUT + "/" + config.id + "-" + scenario
			DirAccess.make_dir_recursive_absolute(folder)
			var race := RaceSession.new()
			add_child(race)
			race.setup(Content.maps[0], config, QualityProfile.apply(get_viewport(), "high"), false, false, scenario == "rear")
			RaceAudio.set_volume(0)
			var canvas := CanvasLayer.new()
			add_child(canvas)
			var hud := RaceHUD.new()
			hud.session = race
			canvas.add_child(hud)
			var start_distance := 100.0
			var lane := race.map.road_width*.5 - config.collision_size.x*.5 - 2.5 if scenario == "wall" else 0.0
			var spawn := race.route.pose(start_distance, lane)
			if scenario == "wall": spawn.basis *= Basis(Vector3.UP, -deg_to_rad(18))
			race.car.reset_to(spawn)
			if scenario == "rear":
				for i in 2:
					var buddy := race.opponents[i]
					buddy.distance = start_distance + 7 + i*35
					buddy.lane = 0 if i == 0 else -3.5
					buddy.home_lane = buddy.lane
					buddy.speed = 8
					buddy.cruise_speed = 8
					buddy.transform = race.route.pose(buddy.distance, buddy.lane)
					buddy.force_update_transform()
			for i in 5: await get_tree().physics_frame
			race.camera.snap()
			race.countdown = 0
			race.phase = RaceSession.Phase.RACING
			race.car.active = true
			race.car.speed = 28 if scenario == "rear" else 24
			if scenario == "rear":
				race.car.boost_remaining = config.boost_duration
				race.car.cooldown_remaining = config.boost_cooldown
			var first_impact := -1
			var frame := 0
			for tick in 180:
				await get_tree().physics_frame
				if race.car.impact_serial > 0 and first_impact < 0: first_impact = tick
				if tick % 3 == 0:
					RenderingServer.force_draw()
					get_viewport().get_texture().get_image().save_jpg(folder + "/%04d.jpg" % frame, .93)
					frame += 1
				if first_impact >= 0 and tick == first_impact + 4:
					RenderingServer.force_draw()
					get_viewport().get_texture().get_image().save_png(OUT + "/" + config.id + "-" + scenario + ".png")
			manifest.append({"vehicle":config.id,"scenario":scenario,"impact_tick":first_impact,"frames":frame,"fps":20,"quality":"high","camera_distance":race.camera.follow_distance,"folder":folder})
			canvas.queue_free()
			race.queue_free()
			for i in 3: await get_tree().process_frame
	DriveInput.clear()
	FileAccess.open(OUT + "/capture.json", FileAccess.WRITE).store_string(JSON.stringify({"source":"Godot high-quality viewport, scripted collision setup followed by actual physics; no image retouching. Silent clips.","captures":manifest}, "\t"))
	print("COLLISION CAPTURE: ", JSON.stringify(manifest))
	get_tree().quit()
