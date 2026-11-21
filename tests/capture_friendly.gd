extends Node
func _ready() -> void:
	call_deferred("run")
func shot(path: String) -> void:
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
func run() -> void:
	get_window().always_on_top = true
	DirAccess.make_dir_recursive_absolute("res://docs/previews/friendly-v04")
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	app.mode_choice.select(0)
	await app.start_race()
	var race: RaceSession = app.session
	race.set_physics_process(false)
	race.car.active = false
	race.camera.snap()
	race.phase = RaceSession.Phase.RACING
	if race.tutorial: race.tutorial.skip()
	RaceAudio.set_volume(0)
	# Fixed staged distances, rendered by the real game; not a mobile performance run.
	for opponent in race.opponents:
		opponent.distance = 23 if opponent.lane < 0 else 29
		opponent.transform = race.route.pose(opponent.distance, opponent.lane)
	for size in [Vector2i(1280,720), Vector2i(1280,960)]:
		get_window().size = size
		await shot("res://docs/previews/friendly-v04/race-%dx%d.png" % [size.x,size.y])
	await app.show_menu()
	get_window().size = Vector2i(1280,720)
	await shot("res://docs/previews/friendly-v04/menu.png")
	print("FRIENDLY CAPTURE: complete")
	get_tree().quit()
