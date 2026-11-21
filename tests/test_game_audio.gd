extends Node
var checks := 0
var failures := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1; push_error(label)
func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func playing_music() -> int:
	var count := 0
	for player in GameAudio.music_players:
		if player.playing: count += 1
	return count
func run() -> void:
	var store = load("res://src/core/save_store.gd")
	check(store.sanitize({"version":1,"settings":{"sfx_volume":0}}).settings.audio_muted,"Old mute remains all-sound mute")
	var migrated: Dictionary = store.sanitize({"version":1,"settings":{"sfx_volume":.35},"records":{"kept":40}})
	check(migrated.settings.music_volume == .5 and not migrated.settings.audio_muted and migrated.records.kept == 40,"Old profile gets music without losing settings or records")
	check(store.sanitize({"version":1,"settings":{"music_volume":NAN}}).settings.music_volume == .5,"Nonfinite music rejected")
	check(store.sanitize({"version":1,"settings":{"music_volume":4}}).settings.music_volume == 1,"Music level clamped")
	SaveStore.data = store.defaults()
	GameAudio.set_suspended(false)
	GameAudio.set_muted(false)
	for key in GameAudio.MUSIC:
		GameAudio.play_music(key)
		await frames(85)
		check(GameAudio.current_music == key and playing_music() == 1,"One stable soundtrack: "+key)
		var index: int = GameAudio.music_keys.find(key)
		var player: AudioStreamPlayer = GameAudio.music_players[index]
		check(player.stream is AudioStreamOggVorbis and player.stream.loop,"Ogg streams loop: "+key)
		check(player.stream.get_length() > 50 and player.stream.get_length() < 66,"Full-length score: "+key)
		var before := player.get_playback_position()
		GameAudio.play_music(key)
		check(player.get_playback_position() >= before,"Same scene does not restart music")
	for key in ["garage","cloud_carnival","aurora_run","garage"]:
		GameAudio.play_music(key)
		check(playing_music() <= 2,"Rapid changes bounded at two music voices")
	await frames(85)
	check(playing_music() == 1,"Crossfade retires previous track")
	SaveStore.data.settings.music_volume = 0
	GameAudio.apply_settings()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),"Music mute independent of effects")
	SaveStore.data.settings.music_volume = .45
	SaveStore.data.settings.sfx_volume = .6
	GameAudio.apply_settings()
	GameAudio.set_muted(true)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("GameMix")),"Global mute covers all three buses")
	GameAudio.set_muted(false)
	check(is_equal_approx(SaveStore.data.settings.music_volume,.45) and is_equal_approx(SaveStore.data.settings.sfx_volume,.6),"Mute restores independent volume settings")
	GameAudio.set_suspended(true)
	check(GameAudio.music_players[GameAudio.music_keys.find("garage")].stream_paused,"Background pauses music playback")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("GameMix")),"Background silences full mix")
	GameAudio.set_suspended(false)
	GameAudio.stop_events()
	var old_children := GameAudio.get_child_count()
	for i in 30: GameAudio.play_sfx("rescue")
	check(GameAudio.get_child_count() == old_children,"Event burst allocates no additional audio nodes")
	GameAudio.stop_events()
	for key in GameAudio.EVENTS:
		check(GameAudio.streams[key].get_length() > .05,"Nonempty event sample: "+key)
		GameAudio.play_sfx(key)
		check(int(GameAudio.event_counts.get(key,0)) > 0,"Event playback: "+key)
		GameAudio.stop_events()
	var app = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await frames(5)
	check(GameAudio.current_music == "garage","App garage starts its score")
	app.music_slider.value = .3
	app.sound_slider.value = .55
	app._toggle_garage_sound()
	check(SaveStore.data.settings.audio_muted,"Header icon mutes all audio")
	app._toggle_garage_sound()
	check(is_equal_approx(SaveStore.data.settings.music_volume,.3) and is_equal_approx(SaveStore.data.settings.sfx_volume,.55),"Header toggle retains both slider positions")
	for map_index in 2:
		app.map_choice.select(map_index)
		app.vehicle_choice.select(map_index)
		await app.start_race()
		GameAudio.set_suspended(false)
		var race: RaceSession = app.session
		var initial: int = GameAudio.event_counts.get("countdown",0)
		var go_before: int = GameAudio.event_counts.get("go",0)
		check(GameAudio.current_music == Content.maps[map_index].id,"Departure selects map soundtrack")
		await frames(190)
		check(int(GameAudio.event_counts.get("countdown",0))-initial == 3,"Three countdown ticks exactly once")
		check(race.phase == RaceSession.Phase.RACING and int(GameAudio.event_counts.get("go",0)) == go_before+1,"Race start cue")
		DriveInput.key_boost = true
		await frames(5)
		check(race.audio.boost.playing,"Nitro sustain starts with car boost")
		app.pause_race()
		await frames(35)
		check(GameAudio.duck < .3 and race.audio.boost.stream_paused,"Pause ducks music and freezes driving SFX")
		get_tree().paused = false
		await frames(170)
		check(not race.audio.boost.playing,"Nitro sustain ends with boost")
		var ready_before: int = GameAudio.event_counts.get("nitro_ready",0)
		race.car.cooldown_remaining = .08
		await frames(8)
		check(int(GameAudio.event_counts.get("nitro_ready",0)) == ready_before+1,"Recharge ready chime exactly once")
		var rescue_before: int = GameAudio.event_counts.get("rescue",0)
		race.rescue(true)
		check(int(GameAudio.event_counts.get("rescue",0)) == rescue_before+1,"Rescue feedback")
		var lap_before: int = GameAudio.event_counts.get("lap",0)
		race.progress.completed_laps = race.map.laps-1
		race._update_race_feedback(.016)
		check(int(GameAudio.event_counts.get("lap",0)) == lap_before+1,"Last lap chime")
		race.phase = RaceSession.Phase.FINISHED
		race.car.active = false
		var record_before: int = GameAudio.event_counts.get("record",0)
		app._on_completed(60.0,"audio-test-%d"%map_index)
		check(GameAudio.current_music == "garage" and int(GameAudio.event_counts.get("record",0)) == record_before+1,"Results switch to warm score with record fanfare")
		await app.retry_race()
		await frames(3)
		check(GameAudio.current_music == Content.maps[map_index].id and GameAudio.music_players.size() == 2,"Retry restarts race audio without extra music players")
		await app.show_menu()
		await frames(4)
		check(app.session == null and GameAudio.current_music == "garage","Return frees driving audio and restores garage score")
	app.queue_free()
	get_tree().paused = false
	await frames(4)
	GameAudio.shutdown()
	# Allow the audio mixing thread to retire queued playback before test-process exit.
	OS.delay_msec(100)
	await frames(3)
	print("GAME AUDIO: %d checks, %d failures"%[checks,failures])
	get_tree().quit(0 if failures == 0 else 1)
