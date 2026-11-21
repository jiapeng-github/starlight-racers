extends Node
## Captures the normal app entry and real map-picker selection in an isolated save.
const OUT := "res://docs/previews/aurora-run/"
var output_folder := OUT
var failures := 0

func _ready() -> void: call_deferred("run")

func shot(file: String) -> void:
	for unused in 12: await get_tree().process_frame
	RenderingServer.force_draw()
	if get_viewport().get_texture().get_image().save_png(output_folder.path_join(file)) != OK:
		failures += 1
		push_error("Unable to save "+file)

func hover_review(control: Control, file: String) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = control.get_global_rect().get_center()
	get_viewport().push_input(motion,true)
	# Review the settled UI after the normal tooltip delay, not only on entry.
	var delay := float(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec",0.5))
	await get_tree().create_timer(maxf(1.2,delay+.25)).timeout
	await shot(file)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): output_folder = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(output_folder)
	SaveStore.storage_path = "res://.godot/capture_aurora_garage.json"
	SaveStore.data = SaveStore.defaults()
	get_window().size = Vector2i(1280,720)
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	app.garage_preview.automatic = false
	app._show_map_picker()
	await shot("garage-map-picker.png")
	var review_hover := "--hover-review" in OS.get_cmdline_user_args()
	if review_hover: await hover_review(app.map_dialog.cards[1],"garage-map-hover.png")
	app.map_dialog._select(1)
	await shot("garage-selected-aurora.png")
	if review_hover:
		for index in app.garage_picker.get_child_count():
			app._select_garage_vehicle(index)
			await hover_review(app.garage_picker.get_child(index),"garage-car-hover-%d.png"%index)
	if app.selected_map != 1 or Content.maps[app.selected_map].id != "aurora_run":
		failures += 1
		push_error("Aurora map selection did not reach the app")
	print("AURORA GARAGE CAPTURE: %d images, %d failures"%[5 if review_hover else 2,failures])
	get_tree().quit(0 if failures == 0 else 1)
