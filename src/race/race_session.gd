class_name RaceSession
extends Node3D

signal tutorial_finished(status: String)
signal completed(seconds: float, record_key: String)
enum Phase { COUNTDOWN, RACING, FINISHED }
const FRIENDLY_RACERS := 6
const GRID_ROW_GAP := 8.0
var phase := Phase.COUNTDOWN
var map: MapDefinition
var vehicle_config: VehicleDefinition
var track: TrackWorld
var car: ArcadeVehicle
var camera: ChaseCamera
var audio: RaceAudio
var progress: RaceProgress
var elapsed := 0.0
var countdown := 3.0
var audio_countdown := 4
var previous_position := Vector3.ZERO
var assisted := true
var rescues := 0
var tutorial: DriveTutorial
var tutorial_notified := false
var friendly := false
var opponents: Array[FriendlyRacer] = []
var route: RaceRoute
var final_place := 0
var feedback_text := ""
var feedback_kind := ""
var feedback_remaining := 0.0
var feedback_serial := 0
var _feedback_priority := 0
var _pass_cooldown := 0.0
var _opponent_ahead: Array[bool] = []
var _pass_hold: Array[float] = []
var _last_lap_announced := false

func setup(map_config: MapDefinition, config: VehicleDefinition, quality: Dictionary, use_assist: bool, teach: bool = false, with_friends: bool = false) -> Error:
	var error := prepare_setup(map_config, config, use_assist, teach, with_friends)
	if error != OK: return error
	error = build_queue(quality).run()
	DriveInput.enabled = error == OK
	return error

func prepare_setup(map_config: MapDefinition, config: VehicleDefinition, use_assist: bool, teach: bool = false, with_friends: bool = false) -> Error:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Judge the player's completed physics step and advance partners on the same clock.
	process_physics_priority = 10
	map = map_config
	vehicle_config = config
	assisted = use_assist
	friendly = with_friends
	if teach:
		tutorial = DriveTutorial.new()
	if map.world_scene_path.is_empty():
		track = TrackWorld.new()
	else:
		var scene := load(map.world_scene_path) as PackedScene
		if scene == null:
			return ERR_INVALID_DATA
		var instance := scene.instantiate()
		if not instance is TrackWorld:
			instance.free()
			return ERR_INVALID_DATA
		track = instance as TrackWorld
	add_child(track)
	return OK

func build_queue(quality: Dictionary) -> SceneBuildQueue:
	var queue := SceneBuildQueue.new()
	track.queue_build(queue, map, quality)
	queue.add("赛车就位", _setup_player)
	if friendly:
		for i in FRIENDLY_RACERS - 1: queue.add("伙伴正在集合", _setup_opponent.bind(i))
	queue.add("准备出发", _setup_camera_audio)
	return queue

func _setup_player() -> Error:
	var config := vehicle_config
	if track.gates.size() < 3 or track.points.size() < 4:
		return ERR_INVALID_DATA
	progress = RaceProgress.new(track.gates.size(), map.laps)
	car = ArcadeVehicle.new()
	car.name = "PlayerCar"
	add_child(car)
	if car.configure(config, track) != OK:
		return ERR_INVALID_DATA
	car.assist_enabled = assisted
	car.reset_to(track.spawn_at())
	previous_position = car.global_position
	route = RaceRoute.new(track)
	return OK

func _setup_opponent(i: int) -> Error:
	var opponent := FriendlyRacer.new()
	add_child(opponent)
	var partner_config := Content.vehicle_by_id("rover" if i % 2 == 0 else "comet")
	if partner_config == null: return ERR_INVALID_DATA
	opponent.setup(route, partner_config, i)
	opponent.distance = route.player_distance(progress, car.global_position) + GRID_ROW_GAP * (1 + i / 2)
	opponent.transform = route.pose(opponent.distance, opponent.lane)
	opponent.force_update_transform()
	opponents.append(opponent)
	return OK

func _setup_camera_audio() -> Error:
	var config := vehicle_config
	_reset_pass_tracking()
	camera = ChaseCamera.new()
	add_child(camera)
	camera.target = car
	camera.configure(config)
	camera.far = map.backdrop_view_distance
	camera.snap()
	audio = RaceAudio.new()
	audio.car = car
	add_child(audio)
	DriveInput.clear()
	return OK

func _physics_process(delta: float) -> void:
	if car == null:
		return
	if phase == Phase.COUNTDOWN:
		DriveInput.clear()
		var tick := ceili(countdown)
		if tick > 0 and tick != audio_countdown:
			audio_countdown = tick
			GameAudio.play_sfx("countdown")
		countdown -= delta
		if countdown <= 0:
			GameAudio.play_sfx("go")
			phase = Phase.RACING
			car.active = true
		return
	if phase != Phase.RACING:
		return
	elapsed += delta
	feedback_remaining = maxf(0, feedback_remaining - delta)
	_pass_cooldown = maxf(0, _pass_cooldown - delta)
	var player_distance := route.player_distance(progress, car.global_position)
	for opponent in opponents:
		opponent.advance(delta, elapsed, map.laps, player_distance)
	if tutorial and tutorial.step != DriveTutorial.Step.DONE:
		tutorial.observe(delta, DriveInput.steering(), car.boost_remaining > 0)
	if car.rescue_requested:
		rescue()
	var current := car.global_position
	if track.crossed_gate(previous_position, current, progress.next_gate):
		var crossed_gate := track.gates[progress.next_gate]
		progress.cross_gate(progress.next_gate, true)
		if progress.finished:
			var forward := -crossed_gate.basis.z
			var before := (previous_position-crossed_gate.origin).dot(forward)
			var after := (current-crossed_gate.origin).dot(forward)
			var fraction := clampf(-before/(after-before),0,1)
			elapsed -= delta*(1.0-fraction)
			final_place = placement()
			phase = Phase.FINISHED
			car.active = false
			DriveInput.enabled = false
			DriveInput.clear()
			completed.emit(elapsed, record_key())
	if phase == Phase.RACING:
		_update_race_feedback(delta)
	previous_position = current

func _reset_pass_tracking() -> void:
	_opponent_ahead.clear()
	_pass_hold.clear()
	var player := route.player_distance(progress, car.global_position)
	for opponent in opponents:
		_opponent_ahead.append(opponent.distance > player)
		_pass_hold.append(0.0)

func _show_feedback(value: String, kind: String, priority: int) -> void:
	if feedback_remaining > 0 and priority < _feedback_priority:
		return
	feedback_text = value
	feedback_kind = kind
	_feedback_priority = priority
	feedback_remaining = 2.6
	feedback_serial += 1

func _update_race_feedback(delta: float) -> void:
	if map.laps > 1 and progress.completed_laps == map.laps - 1 and not _last_lap_announced:
		_last_lap_announced = true
		GameAudio.play_sfx("lap")
		_show_feedback("最后一圈，向终点出发！", "last_lap", 2)
	if not friendly:
		return
	var player := route.player_distance(progress, car.global_position)
	var overtook := false
	for i in opponents.size():
		var opponent := opponents[i]
		var gap := player - opponent.distance
		# A two metre dead zone and sustained pass avoid repeated messages side by side.
		if opponent.finish_time >= 0:
			_opponent_ahead[i] = true
			_pass_hold[i] = 0
		elif gap < -2.0:
			_opponent_ahead[i] = true
			_pass_hold[i] = 0
		elif gap > 2.0 and _opponent_ahead[i]:
			_pass_hold[i] += delta
			if _pass_hold[i] >= .35:
				_opponent_ahead[i] = false
				_pass_hold[i] = 0
				overtook = true
		else:
			_pass_hold[i] = 0
	if overtook and _pass_cooldown <= 0:
		_show_feedback("漂亮超车！你领先了" if placement() == 1 else "漂亮超车！继续向前", "overtake", 1)
		_pass_cooldown = 5.0

func rescue(manual: bool = false) -> void:
	if phase != Phase.RACING:
		return
	if manual and tutorial:
		tutorial.manual_rescue()
		_notify_tutorial()
	GameAudio.play_sfx("rescue")
	rescues += 1
	car.reset_to(track.spawn_at(progress.last_gate))
	previous_position = car.global_position
	camera.snap()
	DriveInput.clear()
	_reset_pass_tracking()
	_pass_cooldown = 2.0
	feedback_remaining = 0

func skip_tutorial() -> void:
	if tutorial and tutorial.step != DriveTutorial.Step.DONE:
		tutorial.skip()
		_notify_tutorial()

func _notify_tutorial() -> void:
	if tutorial.step == DriveTutorial.Step.DONE and not tutorial_notified:
		tutorial_notified = true
		tutorial_finished.emit(tutorial.status)

func placement() -> int:
	if final_place > 0:
		return final_place
	var place := 1
	var player := route.player_distance(progress, car.global_position)
	for opponent in opponents:
		if progress.finished:
			# An opponent crossing later in the same physics step must not steal the win.
			if opponent.finish_time >= 0 and opponent.finish_time < elapsed - 0.000001:
				place += 1
		elif opponent.finish_time >= 0 or opponent.distance > player + 0.01:
			place += 1
	return place

func record_key() -> String:
	return "%s@%d|%s@%d|%dlaps|%s|rules2" % [map.id, map.content_revision, vehicle_config.id, vehicle_config.content_revision, map.laps, "assist" if assisted else "manual"] + ("|friendly7-6cars" if friendly else "")

func _exit_tree() -> void:
	DriveInput.enabled = false
	DriveInput.clear()
