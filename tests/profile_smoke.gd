extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func run() -> void:
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	app.profile_choice.button_pressed = true
	await app.start_race()
	# Run against a real monotonic clock and real rendering; test mode marks this
	# short fixture as ineligible for a device benchmark.
	await get_tree().create_timer(11.0).timeout
	if get_tree().paused:
		get_tree().paused = false
		if app.overlay:
			app.overlay.queue_free()
			app.overlay = null
		await get_tree().create_timer(9.0).timeout
	app.pause_race()
	await get_tree().create_timer(0.5).timeout
	var error: int = app._write_report("desktop_smoke")
	var report: Dictionary = app.frame_report.report(Time.get_ticks_usec())
	var path: String = app.report_path
	var ok: bool = error == OK and report.phases.driving.frames > 0 and report.phases.paused.frames > 0 and report.phases.warmup.sampled_seconds > 4.5
	print("PROFILE SMOKE: valid=%s path=%s" % [ok, path])
	await app.show_menu()
	app.queue_free()
	await get_tree().process_frame
	OS.delay_msec(100)
	await get_tree().process_frame
	get_tree().quit(0 if ok else 1)
