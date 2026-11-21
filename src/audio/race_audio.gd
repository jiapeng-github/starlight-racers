class_name RaceAudio
extends Node

var car: ArcadeVehicle
var engine: AudioStreamPlayer
var boost: AudioStreamPlayer
var nitro_start: AudioStreamPlayer
var was_recharging := false
var bump: AudioStreamPlayer
var scrape: AudioStreamPlayer
var last_impact_serial := 0
var was_boosting := false
var impact_cooldown := 0.0
var ambience: Array[AudioStreamPlayer] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
	set_volume(float(SaveStore.data.settings.sfx_volume))
	var loop := preload("res://assets/audio/engine.wav").duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	engine = _player(loop, -21.0)
	var nitro := preload("res://assets/audio/events/nitro_loop.wav").duplicate() as AudioStreamWAV
	nitro.loop_mode = AudioStreamWAV.LOOP_FORWARD
	nitro.loop_end = int(nitro.get_length()*nitro.mix_rate)
	boost = _player(nitro, -24.0)
	nitro_start = _player(preload("res://assets/audio/events/nitro_start.wav"), -17.0)
	bump = _player(preload("res://assets/audio/events/bump.wav"), -15.0)
	scrape = _player(_scrape_stream(), -60.0)
	if car.track != null and car.track.definition != null and car.track.definition.id == "cloud_carnival":
		for sound in ["wind", "waterfall", "garden"]:
			var ambient_loop := load("res://assets/audio/cloud/"+sound+".wav").duplicate() as AudioStreamWAV
			ambient_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
			ambient_loop.loop_begin = 0
			ambient_loop.loop_end = int(ambient_loop.get_length()*ambient_loop.mix_rate)
			ambience.append(_player(ambient_loop,-35.0))

func _player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "SFX"
	player.volume_db = volume
	player.max_polyphony = 1
	add_child(player)
	return player

static func set_volume(value: float) -> void:
	var index := AudioServer.get_bus_index("SFX")
	if index >= 0:
		AudioServer.set_bus_mute(index, value <= 0.001)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(car) or not car.active:
		engine.stop()
		boost.stop()
		nitro_start.stop()
		bump.stop()
		scrape.stop()
		last_impact_serial = car.impact_serial if is_instance_valid(car) else 0
		for player in ambience: player.stop()
		was_boosting = false
		was_recharging = car.cooldown_remaining > 0 if is_instance_valid(car) else false
		return
	if not ambience.is_empty():
		var sector: String = car.track.sector_name(car.global_position)
		var levels := [-20.0, -19.0 if sector in ["星穹爬坡","云海回旋"] else -60.0, -16.0 if sector=="花园连弯" else -60.0]
		for i in ambience.size():
			if not ambience[i].playing: ambience[i].play()
			ambience[i].volume_db = lerpf(ambience[i].volume_db,levels[i],1.0-exp(-delta*2.0))
	if not engine.playing:
		engine.play()
	var ratio := clampf(car.speed / car.definition.max_speed, 0, 1.5)
	engine.pitch_scale = lerpf(engine.pitch_scale, (0.75 if car.definition.id == "comet" else 0.63) + ratio * 0.85, 1 - exp(-5 * delta))
	engine.volume_db = -25.0 + ratio * 5.0
	var boosting := car.boost_remaining > 0
	if boosting and not was_boosting:
		boost.play()
		nitro_start.play()
	if not boosting and was_boosting: boost.stop()
	was_boosting = boosting
	var recharging := car.cooldown_remaining > 0
	if was_recharging and not recharging and not boosting: GameAudio.play_sfx("nitro_ready")
	was_recharging = recharging
	impact_cooldown = maxf(0, impact_cooldown - delta)
	if car.impact_serial != last_impact_serial:
		last_impact_serial = car.impact_serial
		if car.last_impact_strength > 1.5 and impact_cooldown <= 0:
			var severity := clampf(car.last_impact_strength / 16.0, 0, 1)
			bump.volume_db = lerpf(-25.0, -14.0, severity)
			bump.pitch_scale = lerpf(1.3, .85, severity)
			bump.play()
			impact_cooldown = .18
	var scrape_volume := lerpf(-36.0, -25.0, car.scrape_intensity) if car.scrape_intensity > .05 else -60.0
	scrape.volume_db = lerpf(scrape.volume_db, scrape_volume, 1.0 - exp(-delta * 12.0))
	if scrape.volume_db > -55:
		if not scrape.playing: scrape.play()
	elif scrape.playing: scrape.stop()

# Deterministic, soft filtered noise. A single loop is reused for the whole race.
func _scrape_stream() -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(22050 * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 417
	var filtered := 0.0
	for i in 22050:
		filtered = lerpf(filtered, random.randf_range(-1, 1), .18)
		var edge := minf(1, minf(i / 220.0, (22049 - i) / 220.0))
		bytes.encode_s16(i * 2, int(filtered * edge * 20000))
	sample.data = bytes
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_end = 22050
	return sample

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		for child in get_children():
			if child is AudioStreamPlayer:
				child.stream_paused = what == NOTIFICATION_PAUSED

func _exit_tree() -> void:
	# Release active playback before removing the session, including while paused.
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
