extends Node
var checks := 0
var failures := 0
func _ready() -> void: call_deferred("run")
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
func run() -> void:
	var reports: Array[Dictionary] = []
	for map in Content.maps:
		for config in Content.vehicles:
			var race := RaceSession.new()
			add_child(race)
			check(race.setup(map,config,QualityProfile.PROFILES.high,true,false,true) == OK,"Full race loads "+config.id)
			RaceAudio.set_volume(0)
			while race.phase == RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
			var prior_distances := race.opponents.map(func(r): return r.distance)
			var continuous := true
			var within_bounds := true
			var feedback_events: Array[Dictionary] = []
			var observed_serial := 0
			var trace: Array[Dictionary] = []
			for tick in 12000:
				if race.phase == RaceSession.Phase.FINISHED: break
				# Real vehicle physics with deterministic steering; never set player position/progress.
				var index := race.track.nearest_sample(race.car.global_position)
				var direction := race.track.points[(index+3)%race.track.points.size()]-race.car.global_position
				direction.y = 0
				var turn := clampf(-(-race.car.global_basis.z).signed_angle_to(direction.normalized(),Vector3.UP)*2,-1,1)
				Input.action_release("steer_left")
				Input.action_release("steer_right")
				Input.action_press("steer_right" if turn>0 else "steer_left",absf(turn))
				if tick%600 == 240 and "--boost" in OS.get_cmdline_user_args(): DriveInput.key_boost = true
				await get_tree().physics_frame
				for i in race.opponents.size():
					var opponent := race.opponents[i]
					var step: float = opponent.distance-prior_distances[i]
					continuous = continuous and step >= -0.034 and step < 1.0
					within_bounds = within_bounds and opponent.pace_multiplier >= .989 and opponent.pace_multiplier <= 1.011
					prior_distances[i] = opponent.distance
				if race.feedback_serial != observed_serial:
					observed_serial = race.feedback_serial
					feedback_events.append({"time":race.elapsed,"kind":race.feedback_kind,"place":race.placement()})
				if tick%600 == 0:
					trace.append({"time":race.elapsed,"player":race.route.player_distance(race.progress,race.car.global_position),"partners":prior_distances.duplicate(),"place":race.placement()})
			DriveInput.clear()
			check(race.phase == RaceSession.Phase.FINISHED and race.progress.completed_laps == 2,"Both laps finish with real physics "+config.id)
			check(race.rescues == 0,"No rescue needed for full friendly race "+config.id)
			check(continuous,"Partners move continuously without distance jumps "+config.id)
			check(within_bounds,"Pacing remains bounded throughout whole race "+config.id)
			check(race.final_place >= 1 and race.final_place <= 6,"Final position is valid "+config.id)
			if "--boost" in OS.get_cmdline_user_args():
				# The faster Comet can still win; the handling-focused Rover fights
				# for a podium instead of requiring every scripted run to win.
				check(race.final_place == 1 if config.id == "comet" else race.final_place <= 3,"Nitro keeps a win or podium reachable on "+map.id+" with "+config.id)
			else:
				var close_contest := race.opponents.any(func(r): return r.finish_time >= 0 or race.route.length*map.laps-r.distance < 60.0)
				check(close_contest,"Plain driving has a rival ahead or within sixty metres of the line on "+map.id+" with "+config.id)
			var expected_place := 1
			for opponent in race.opponents:
				if opponent.finish_time >= 0 and opponent.finish_time < race.elapsed - .000001: expected_place += 1
			check(race.final_place == expected_place,"Final rank matches who actually finished first "+config.id)
			var last_lap_events := 0
			for event in feedback_events:
				if event.kind == "last_lap": last_lap_events += 1
			check(last_lap_events == 1,"One final-lap message per complete race "+config.id)
			var partner_results: Array[Dictionary] = []
			for opponent in race.opponents:
				partner_results.append({"name":opponent.racer_name,"vehicle":opponent.vehicle_id,"distance":opponent.distance,"finish_time":opponent.finish_time,"cruise_speed":opponent.cruise_speed,"acceleration":opponent.acceleration_rate,"boosts":opponent.boost_count})
			reports.append({"map":map.id,"vehicle":config.id,"seconds":race.elapsed,"place":race.final_place,"rescues":race.rescues,"feedback":feedback_events,"partners":partner_results,"trace":trace})
			print("FULL FRIENDLY %s %s: %.2fs place=%d rescues=%d"%[map.id,config.id,race.elapsed,race.final_place,race.rescues])
			race.queue_free()
			for i in 3: await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("res://builds/six-challenge")
	var report_name := "full-races-boost.json" if "--boost" in OS.get_cmdline_user_args() else "full-races.json"
	FileAccess.open("res://builds/six-challenge/"+report_name,FileAccess.WRITE).store_string(JSON.stringify(reports,"\t"))
	print("FRIENDLY FULL RACE: %d checks, %d failures"%[checks,failures])
	OS.delay_msec(100)
	get_tree().quit(0 if failures == 0 else 1)
