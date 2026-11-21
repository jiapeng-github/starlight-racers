extends Node
func _ready() -> void: call_deferred("run")
func run() -> void:
	get_window().always_on_top=true
	get_window().size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute("res://docs/previews/high-only")
	var app: Node=load("res://scenes/app.tscn").instantiate()
	add_child(app)
	app.settings_button.pressed.emit()
	for i in 8: await get_tree().process_frame
	RenderingServer.force_draw()
	get_viewport().get_texture().get_image().save_png("res://docs/previews/high-only/settings.png")
	app.settings_overlay.hide()
	await app.start_race()
	while app.session.phase==RaceSession.Phase.COUNTDOWN: await get_tree().physics_frame
	for i in 90: await get_tree().physics_frame
	RenderingServer.force_draw()
	get_viewport().get_texture().get_image().save_png("res://docs/previews/high-only/race.png")
	assert(app.quality_id=="high" and Engine.max_fps==60 and get_viewport().scaling_3d_scale==1.0 and get_viewport().msaa_3d==Viewport.MSAA_4X)
	print("HIGH ONLY CAPTURE: production app, high, 60 FPS cap, scale 1.0, 4x MSAA")
	get_tree().quit()
