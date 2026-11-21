extends Node

const Results = preload("res://src/ui/race_results.gd")
const SIZES := [Vector2i(1280,720), Vector2i(1280,960), Vector2i(1600,1200), Vector2i(1600,720), Vector2i(844,390), Vector2i(667,375), Vector2i(390,844)]
const PROFILE := "res://.godot/test_race_results_profile.json"
var checks := 0
var failures := 0

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func frames() -> void:
	for i in 4: await get_tree().process_frame

func click(control: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await get_tree().process_frame

func finish_fixture(app: Node, seconds: float, place: int = 2, friendly: bool = true, rescues: int = 0) -> Control:
	# Explicit result fixtures exercise the production completion callback and
	# save writer. They do not assert that a simulated race achieved these times.
	app.session.phase = RaceSession.Phase.FINISHED
	app.session.car.active = false
	app.session.friendly = friendly
	app.session.final_place = place
	app.session.rescues = rescues
	DriveInput.enabled = false
	DriveInput.clear()
	app.session.completed.emit(seconds, app.session.record_key())
	await frames()
	return app.overlay

func check_text(label: Label, context: String) -> void:
	var font: Font = label.get_theme_font("font")
	var points := label.get_theme_font_size("font_size")
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		check(text_width <= label.size.x + 1, context + " fits entire text: " + label.text)
	else:
		# Wrapped status copy is deliberate on phones; count all shaped lines
		# instead of incorrectly requiring the whole sentence to fit one line.
		var lines := maxi(1, label.get_line_count())
		var text_height := lines * label.get_line_height() + maxi(0, lines - 1) * label.get_theme_constant("line_spacing")
		check(text_height <= label.size.y + 2, context + " fits all wrapped lines: " + label.text)
		check(label.max_lines_visible < 0 or label.max_lines_visible >= lines, context + " does not hide status lines")
	check(label.get_minimum_size().y <= label.size.y + 1, context + " has sufficient text height: " + label.text)

func check_layout(result: Control, dimensions: Vector2i, label: String) -> void:
	var safe: Rect2 = result.safe_override if result.safe_override.has_area() else Rect2(Vector2.ZERO, dimensions)
	var context := "%s %dx%d" % [label, dimensions.x, dimensions.y]
	var bounds: Rect2 = result.panel.get_global_rect()
	check(safe.grow(1).encloses(bounds), context + " keeps result card within safe area")
	var controls: Array[Control] = [result.context, result.medal, result.heading, result.encouragement, result.record_status, result.retry_button, result.garage_button]
	controls.append_array(result.stat_panels)
	var hero: Control = result.get("hero_art")
	if is_instance_valid(hero) and hero.is_visible_in_tree():
		controls.append(hero)
		check(hero.size.x > 40 and hero.size.y > 40, context + " retains visible vehicle hero")
	for node in controls:
		if not node.is_visible_in_tree(): continue
		check(bounds.grow(1).encloses(node.get_global_rect()), context + " contains control: " + node.name)
	for button: Button in [result.retry_button, result.garage_button]:
		check(button.size.x >= 48 and button.size.y >= 48, context + " retains touch target: " + button.name)
		var text_width := button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		check(text_width <= button.size.x + 1, context + " fits action label: " + button.text)
	check(not result.retry_button.get_global_rect().intersects(result.garage_button.get_global_rect()), context + " separates actions")
	var data_controls: Array[Control] = [result.record_status, result.retry_button, result.garage_button]
	data_controls.append_array(result.stat_panels)
	for i in data_controls.size():
		for j in range(i + 1, data_controls.size()):
			check(not data_controls[i].get_global_rect().intersects(data_controls[j].get_global_rect()), context + " separates data/actions %d/%d" % [i,j])
	for i in result.stat_panels.size():
		check(not result.stat_captions[i].get_global_rect().intersects(result.stat_values[i].get_global_rect()), context + " separates stat caption from value %d: %s / %s" % [i, result.stat_captions[i].get_global_rect(), result.stat_values[i].get_global_rect()])
		for text: Label in [result.stat_captions[i], result.stat_values[i]]:
			check(result.stat_panels[i].get_global_rect().grow(1).encloses(text.get_global_rect()), context + " contains stat text: %s; card=%s text=%s" % [text.text, result.stat_panels[i].get_global_rect(), text.get_global_rect()])
	for text: Label in [result.context, result.heading, result.encouragement, result.record_status, result.placement, result.placement_caption] + result.stat_captions + result.stat_values:
		if text.is_visible_in_tree(): check_text(text, context)

func run() -> void:
	if "--test-mode" not in OS.get_cmdline_user_args():
		push_error("Result tests require --test-mode and an isolated save.")
		get_tree().quit(1)
		return
	SaveStore.storage_path = PROFILE
	SaveStore.data = SaveStore.defaults()
	SaveStore.data.settings.tutorial_status = "completed"
	get_window().content_scale_size = Vector2i.ZERO
	get_window().size = Vector2i(1280, 720)
	var app: Node = load("res://scenes/app.tscn").instantiate()
	add_child(app)
	await app.start_race()
	await frames()
	var result := await finish_fixture(app, 123.45)
	var key: String = app.session.record_key()
	check(result.placement.text == "2", "Result uses final session placement")
	check(result.summary.vehicle_id == app.session.vehicle_config.id, "Completion passes real vehicle ID to result artwork")
	check(result.stat_values[0].text == "02:03.45", "Race time formats minutes, seconds and centiseconds")
	check(result.stat_values[1].text == "02:03.45", "First finish displays actual personal best")
	check("第一份" in result.record_status.text and "快了" not in result.record_status.text, "First finish does not claim to beat an earlier record")
	check(not app.hud.is_visible_in_tree(), "Result hides driving HUD instead of exposing competing controls")
	var stored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
	check(is_equal_approx(float(stored.records[key]), 123.45), "Result saves through real atomic SaveStore writer")
	result = await finish_fixture(app, 121.2, 1)
	check(result.placement.text == "1", "First place shows truthful position")
	check("2.25 秒" in result.record_status.text, "New record shows actual improvement")
	check(result.stat_values[1].text == "02:01.20", "Best follows saved new record")
	result = await finish_fixture(app, 130.0, 3, true, 2)
	check(result.placement.text == "3", "Third place shows truthful position")
	check(result.stat_values[0].text == "02:10.00" and result.stat_values[1].text == "02:01.20", "Slower finish retains personal best")
	check("8.80 秒" in result.record_status.text, "Slower finish displays actual gap")
	check(result.stat_values[2].text == "2 次", "Rescue value comes from completed session")
	check("冠军" not in result.heading.text + result.encouragement.text, "Third place is encouraged without declaring a winner")
	result = await finish_fixture(app, 121.2, 2)
	check("追平" in result.record_status.text and not result.summary.new_record, "Equal best is acknowledged without a new-record claim")
	check(Results.format_time(59.999) == "01:00.00", "Time rounding carries across minute boundaries")

	# A missing parent is a deterministic write failure within the isolated test
	# directory. The production profile and its existing record stay untouched.
	SaveStore.storage_path = "res://.godot/results-missing-%d/profile.json" % Time.get_ticks_usec()
	result = await finish_fixture(app, 120.0, 1)
	check(result.summary.save_failed and SaveStore.last_error != OK, "Completion passes actual persistence failure")
	check("未保存" in result.record_status.text and "已保存" not in result.record_status.text, "Failure does not claim a persisted record")
	stored = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
	check(is_equal_approx(float(stored.records[key]), 121.2), "Failed save leaves previous on-disk record intact")
	SaveStore.storage_path = PROFILE
	SaveStore.data.records[key] = 121.2

	# Every state uses native controls at tablet, phone and portrait sizes.
	var states := [
		{"name":"first", "place":1, "friendly":true, "seconds":112.02, "best":INF, "rescues":0, "failed":false},
		{"name":"new", "place":1, "friendly":true, "seconds":112.02, "best":114.27, "rescues":0, "failed":false},
		{"name":"equal", "place":2, "friendly":true, "seconds":112.02, "best":112.02, "rescues":0, "failed":false},
		{"name":"slower", "place":3, "friendly":true, "seconds":120.82, "best":112.02, "rescues":2, "failed":false},
		{"name":"sixth", "place":6, "friendly":true, "seconds":128.82, "best":112.02, "rescues":0, "failed":false},
		{"name":"solo", "place":1, "friendly":false, "seconds":112.02, "best":114.27, "rescues":0, "failed":false},
		{"name":"save-failed", "place":1, "friendly":true, "seconds":112.02, "best":114.27, "rescues":0, "failed":true},
	]
	for vehicle_index in Content.vehicles.size():
		app.session.vehicle_config = Content.vehicles[vehicle_index]
		for dimensions: Vector2i in SIZES:
			get_window().size = dimensions
			await frames()
			for state in states:
				app.session.friendly = state.friendly
				key = app.session.record_key()
				if is_finite(state.best): SaveStore.data.records[key] = state.best
				else: SaveStore.data.records.erase(key)
				SaveStore.storage_path = "res://.godot/results-missing-%d/profile.json" % Time.get_ticks_usec() if state.failed else PROFILE
				result = await finish_fixture(app, state.seconds, state.place, state.friendly, state.rescues)
				result.safe_override = Rect2(36, 0, dimensions.x - 72, dimensions.y) if dimensions.x < 900 and dimensions.x > dimensions.y else Rect2()
				result.relayout()
				await frames()
				check_layout(result, dimensions, Content.vehicles[vehicle_index].id + " " + state.name)
				check(result.summary.vehicle_id == Content.vehicles[vehicle_index].id, "Artwork identity follows each selected vehicle")
				if not state.friendly:
					check(result.placement.text == "★" and result.placement_caption.text == "完赛", "Solo driving has no fabricated race position")
	SaveStore.storage_path = PROFILE
	get_window().size = Vector2i(1280, 720)
	result = await finish_fixture(app, 121.2)
	var old_session: RaceSession = app.session
	await click(result.retry_button)
	if app.is_loading: await app.transition_finished
	await frames()
	check(app.overlay == null and app.session != old_session, "Actual pointer click on retry creates fresh race")
	check(app.session.phase == RaceSession.Phase.COUNTDOWN, "Retry begins with normal countdown")
	check(app.hud.is_visible_in_tree(), "Retry restores driving HUD")
	result = await finish_fixture(app, 125.0)
	await click(result.garage_button)
	if app.is_loading: await app.transition_finished
	await frames()
	check(app.menu != null and app.session == null and app.overlay == null, "Actual pointer click returns to garage")
	app.queue_free()
	await frames()
	print("RACE RESULTS: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)
