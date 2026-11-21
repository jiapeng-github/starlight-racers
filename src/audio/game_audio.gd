extends Node
## Persistent soundtrack and bounded event voices. Driving loops remain session-owned.
const MUSIC := {
	"garage": "res://assets/audio/music/garage.ogg",
	"cloud_carnival": "res://assets/audio/music/cloud.ogg",
	"aurora_run": "res://assets/audio/music/aurora.ogg",
}
const EVENTS := ["click", "countdown", "go", "lap", "finish", "record", "rescue", "nitro_ready", "nitro_start"]
var music_players: Array[AudioStreamPlayer] = []
var voices: Array[AudioStreamPlayer] = []
var streams: Dictionary = {}
var current_music := ""
var gains := [0.0, 0.0]
var targets := [0.0, 0.0]
var music_keys := ["", ""]
var last_event: Dictionary = {}
var event_counts: Dictionary = {}
var suspended := false
var app_paused := false
var focus_lost := false
var duck := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["GameMix", "Music", "SFX", "UI"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
		AudioServer.set_bus_send(AudioServer.get_bus_index(bus),"Master" if bus == "GameMix" else "GameMix")
	AudioServer.add_bus_effect(AudioServer.get_bus_index("GameMix"),AudioEffectLimiter.new())
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		player.volume_db = -80
		add_child(player)
		music_players.append(player)
	for i in 8:
		var player := AudioStreamPlayer.new()
		player.max_polyphony = 1
		add_child(player)
		voices.append(player)
	for key in EVENTS: streams[key] = load("res://assets/audio/events/%s.wav"%key)
	apply_settings()
	get_tree().node_added.connect(_wire_button)

func _wire_button(node: Node) -> void:
	if node is BaseButton and not node.has_meta("audio_wired"):
		node.set_meta("audio_wired",true)
		node.pressed.connect(play_sfx.bind("click"))

func apply_settings() -> void:
	var settings: Dictionary = SaveStore.data.settings
	for entry in [["Music",float(settings.music_volume)],["SFX",float(settings.sfx_volume)],["UI",float(settings.sfx_volume)]]:
		var index := AudioServer.get_bus_index(entry[0])
		AudioServer.set_bus_volume_db(index,linear_to_db(maxf(.001,entry[1])))
		AudioServer.set_bus_mute(index,entry[1] <= .001)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("GameMix"),bool(settings.audio_muted) or suspended)

func set_muted(value: bool) -> void:
	SaveStore.data.settings.audio_muted = value
	apply_settings()

func play_music(key: String) -> void:
	if key == current_music: return
	if not MUSIC.has(key): key = "garage"
	current_music = key
	var index := music_keys.find(key)
	if index < 0:
		index = 0 if gains[0] <= gains[1] else 1
		var stream := load(MUSIC[key]).duplicate() as AudioStreamOggVorbis
		stream.loop = true
		music_players[index].stream = stream
		music_keys[index] = key
		gains[index] = 0.0
		music_players[index].volume_db = -80
		music_players[index].play()
	elif not music_players[index].playing:
		music_players[index].play()
	targets = [0.0,0.0]
	targets[index] = 1.0
	music_players[index].stream_paused = suspended

func play_sfx(key: String) -> void:
	if suspended or not streams.has(key) or bool(SaveStore.data.settings.audio_muted): return
	var now := Time.get_ticks_msec()
	if key == "click" and now-int(last_event.get(key,-1000)) < 55: return
	last_event[key] = now
	var chosen: AudioStreamPlayer
	for player in voices:
		if not player.playing:
			chosen = player
			break
	# Skip disposable taps rather than interrupting a finish fanfare.
	if chosen == null:
		if key == "click": return
		for player in voices:
			if player.get_meta("cue","") == "click": chosen = player; break
	if chosen == null: return
	chosen.stop()
	chosen.stream = streams[key]
	chosen.bus = "UI" if key == "click" else "SFX"
	chosen.volume_db = -15 if key == "click" else -10
	chosen.set_meta("cue",key)
	chosen.play()
	event_counts[key] = int(event_counts.get(key,0))+1

func stop_events() -> void:
	for voice in voices: voice.stop()

func _process(delta: float) -> void:
	if suspended: return
	duck = move_toward(duck,.22 if get_tree().paused else 1.0,delta*2.0)
	for i in 2:
		gains[i] = move_toward(gains[i],targets[i],delta/1.2)
		music_players[i].volume_db = linear_to_db(maxf(.0001,gains[i]*duck)) - 9.0
		if gains[i] <= 0 and targets[i] <= 0: music_players[i].stop()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED: app_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED: app_paused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT: focus_lost = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: focus_lost = false
	else: return
	set_suspended(app_paused or focus_lost)

func set_suspended(value: bool) -> void:
	suspended = value
	for player in music_players: player.stream_paused = value
	if value: stop_events()
	if AudioServer.get_bus_index("GameMix") >= 0: apply_settings()

func shutdown() -> void:
	set_process(false)
	for player in music_players + voices:
		player.stop()
		player.stream = null
	streams.clear()

func _exit_tree() -> void:
	shutdown()
	# Ogg playback retirement runs on the mixer thread, including with the Dummy driver.
	# Give it one short grace period at application shutdown, never during gameplay.
	OS.delay_msec(100)
