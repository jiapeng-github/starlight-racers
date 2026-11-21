extends Node
var checks:=0
var failures:=0
func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func frames(count: int) -> void:
	for i in count: await get_tree().physics_frame
func run() -> void:
	for config in Content.vehicles:
		var race:=RaceSession.new()
		add_child(race)
		race.setup(Content.maps[0],config,QualityProfile.apply(get_viewport()),true)
		RaceAudio.set_volume(0)
		var layer:=CanvasLayer.new()
		add_child(layer)
		var hud:=RaceHUD.new()
		hud.session=race
		layer.add_child(hud)
		check(race.car.visual.exhausts.size()==2,config.id+" has two bounded jets")
		var jet: NitroJet=race.car.visual.exhausts[0]
		check(not jet.visible and jet.strength==0,config.id+" starts with no flame")
		check(not race.car.visual.get_node("Model/ExhaustLeft").visible,config.id+" old solid flame stays hidden")
		while race.phase==RaceSession.Phase.COUNTDOWN: await frames(1)
		var fov:=race.camera.fov
		var distance:=race.camera.follow_distance
		DriveInput.key_boost=true
		await frames(3)
		check(race.car.boost_remaining>0 and jet.visible and jet.strength>0 and jet.strength<1,config.id+" ignition has gradual attack")
		await get_tree().process_frame
		check(hud.pads.boost.skin=="aqua" and hud.pad_icons.boost.visible and not hud.pad_labels.boost.visible,config.id+" active boost retains lightning instead of cooldown text")
		check(hud.speed_skin.skin=="aqua",config.id+" speed display highlights active boost")
		get_tree().paused=true
		var clock:=jet.elapsed
		var power:=jet.strength
		for i in 8: await get_tree().process_frame
		check(jet.elapsed==clock and jet.strength==power,config.id+" pause freezes plume")
		get_tree().paused=false
		await frames(25)
		check(jet.elapsed>clock and is_equal_approx(jet.strength,1.0),config.id+" resume reaches steady plume")
		check(race.camera.fov==fov and race.camera.follow_distance==distance,config.id+" boost preserves established camera framing")
		race.car.boost_remaining=0
		await frames(5)
		check(jet.strength>0 and jet.strength<1,config.id+" release fades instead of popping off")
		await get_tree().process_frame
		check(hud.pads.boost.skin=="cooldown" and hud.pad_labels.boost.visible and hud.speed_skin.skin=="cream",config.id+" cooldown follows active boost")
		DriveInput.key_boost=true
		await frames(15)
		check(not jet.visible and jet.strength==0 and race.car.boost_remaining==0,config.id+" cooldown rejects boost and plume fully clears")
		race.car.cooldown_remaining=0
		DriveInput.key_boost=true
		await frames(5)
		race.rescue(true)
		check(not jet.visible and jet.strength==0,config.id+" rescue clears flames immediately")
		race.car.cooldown_remaining=0
		DriveInput.key_boost=true
		await frames(5)
		race.car.active=false
		await frames(2)
		check(not jet.visible,config.id+" inactive/finished vehicle clears exhaust")
		var nodes:=race.car.visual.find_children("*","Node",true,false).size()
		for cycle in 20:
			for i in 20: race.car.visual.update_motion(30,0,true,1.0/60)
			for i in 20: race.car.visual.update_motion(30,0,false,1.0/60)
		check(race.car.visual.find_children("*","Node",true,false).size()==nodes and not jet.visible,config.id+" repeated boosts reuse nodes and leave no residual plume")
		layer.queue_free()
		await get_tree().process_frame
		race.queue_free()
		for i in 3: await get_tree().process_frame
	DriveInput.clear()
	OS.delay_msec(100)
	print("NITRO: %d checks, %d failures"%[checks,failures])
	get_tree().quit(1 if failures else 0)
