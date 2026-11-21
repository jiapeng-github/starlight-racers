extends Node

var checks := 0
var failures := 0

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func frames(count: int) -> void:
	for i in count: await get_tree().process_frame

func run() -> void:
	var densities: Array[int] = []
	for quality in ["high"]:
		var race := RaceSession.new()
		add_child(race)
		check(race.setup(Content.maps[0],Content.vehicles[0],QualityProfile.PROFILES[quality],true)==OK,"Cloud setup "+quality)
		race.set_physics_process(false)
		race.car.set_physics_process(false)
		race.camera.set_physics_process(false)
		var scenery: CloudScenery = race.track.get_node("CloudScenery")
		check(scenery.get_script().resource_path == "res://src/world/cloud_scenery.gd", "Runtime uses production scenery, never an archived class")
		check(scenery.sectors.size()==7,"Seven sectors at every quality")
		check(not scenery.roadside_clearances.is_empty() and scenery.roadside_clearances.min()>.4,"New flower meshes leave a margin outside every drivable segment")
		for placement in scenery.placements:
			check(placement.clearance>race.map.road_width*.5+2,"Island footprint stays outside all road segments: "+placement.id)
		var density := 0
		for sector in scenery.sectors:
			check(sector.get_child_count()>0,"Every sector has scenery")
			for item in sector.get_children():
				if item is MultiMeshInstance3D: density+=item.multimesh.instance_count
		densities.append(density)
		check(absf(race.route.length-1588.5)<.2 and race.track.points.size()==192,"Art pass preserves driving route")
		check(race.audio.ambience.size()==3,"Three bounded environmental voices")
		race.car.active=true
		await frames(8)
		for player in race.audio.ambience:
			check(player.playing and player.bus=="SFX" and player.max_polyphony==1,"Environment plays through existing SFX bus")
		var old_clock := scenery.clock
		var old_ship := scenery.airship.position
		var old_rotor := scenery.rotors[0].transform
		await frames(8)
		check(scenery.clock>old_clock and scenery.airship.position!=old_ship and scenery.rotors[0].transform!=old_rotor,"Animations advance normally")
		get_tree().paused=true
		old_clock=scenery.clock
		old_ship=scenery.airship.position
		old_rotor=scenery.rotors[0].transform
		await frames(8)
		check(scenery.clock==old_clock and scenery.airship.position==old_ship and scenery.rotors[0].transform==old_rotor,"Pause freezes all scene animation")
		for material_ in scenery.water_materials+scenery.banners:
			check(is_equal_approx(material_.get_shader_parameter("elapsed"),old_clock),"Water and cloth use paused scene clock")
		for player in race.audio.ambience: check(player.stream_paused,"Pause freezes ambience playback")
		RaceAudio.set_volume(0)
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),"Mute includes environment")
		get_tree().paused=false
		RaceAudio.set_volume(.5)
		await frames(8)
		check(scenery.clock>old_clock and not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),"Scene resumes and sound unmutes")
		for player in race.audio.ambience: check(not player.stream_paused,"Environment resumes")
		race.car.active=false
		await frames(8)
		for player in race.audio.ambience: check(not player.playing,"Inactive race stops ambient playback")
		race.queue_free()
		await frames(3)
		OS.delay_msec(100)
	check(densities[0]>0,"High quality retains populated scenery")
	# Other maps must not inherit cloud-only environmental voices.
	var other := RaceSession.new()
	add_child(other)
	other.setup(Content.maps[1],Content.vehicles[0],QualityProfile.PROFILES.high,true)
	check(other.audio.ambience.is_empty(),"Cloud audio does not leak to other maps")
	other.queue_free()
	await frames(3)
	OS.delay_msec(100)
	print("CLOUD POLISH: %d checks, %d failures"%[checks,failures])
	get_tree().quit(1 if failures else 0)
