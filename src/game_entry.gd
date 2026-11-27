extends Node
## Launch at the title; the existing app continues to own garage and race flow.
signal garage_entered
const APP := preload("res://scenes/app.tscn")
var screen: StartScreen
var title_layer: CanvasLayer
var app: Node
var exit_dialog: ConfirmationDialog
var entering := false
var reveal_frames := 0
var loading_screen: LoadingScreen
var workshop_resources: ResourceWarmup
var loading_cancelled := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().go_back_requested.connect(_title_back)
	Engine.max_fps = 60
	_show_title()

func _show_title() -> void:
	entering = false
	DriveInput.enabled = false
	DriveInput.clear()
	GameAudio.play_music("garage")
	title_layer = CanvasLayer.new()
	title_layer.layer = 100
	add_child(title_layer)
	screen = StartScreen.new()
	title_layer.add_child(screen)
	screen.start_requested.connect(_enter_garage)
	set_process(false)

func _title_back() -> void:
	if not is_instance_valid(screen): return
	if entering:
		_cancel_entry()
		return
	if not is_instance_valid(exit_dialog):
		exit_dialog = ConfirmationDialog.new()
		exit_dialog.title = "退出游戏"
		exit_dialog.dialog_text = "要退出星途赛车吗？"
		exit_dialog.ok_button_text = "退出游戏"
		exit_dialog.cancel_button_text = "继续玩"
		exit_dialog.dialog_close_on_escape = true
		exit_dialog.exclusive = true
		exit_dialog.transient = true
		exit_dialog.theme = GarageStyle.theme()
		var panel := GarageStyle.card(Color("fff8e8"), Color("e5be70"), 12)
		exit_dialog.theme.set_stylebox("panel", "AcceptDialog", panel)
		exit_dialog.get_label().add_theme_color_override("font_color", GarageStyle.INK)
		exit_dialog.confirmed.connect(func(): get_tree().quit())
		exit_dialog.go_back_requested.connect(exit_dialog.hide)
		title_layer.add_child(exit_dialog)
	if exit_dialog.visible:
		exit_dialog.hide()
	else:
		exit_dialog.popup_centered(Vector2i(320, 160))
		exit_dialog.get_cancel_button().grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(screen) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_title_back()

func _return_to_title() -> void:
	if is_instance_valid(screen) or not is_instance_valid(app): return
	app.queue_free()
	app = null
	_show_title()

func _enter_garage() -> void:
	if entering or (is_instance_valid(exit_dialog) and exit_dialog.visible): return
	entering = true
	loading_cancelled = false
	screen.set_entry_status(true)
	loading_screen = LoadingScreen.new()
	screen.add_child(loading_screen)
	loading_screen.title.text = "车库准备中"
	loading_screen.destination.text = "星途车库"
	loading_screen.back.text = "返回开始页"
	loading_screen.return_requested.connect(_cancel_entry)
	loading_screen.update_stage(0, "正在读取车库资源…")
	# Present the loading controls before kicking off the worker.
	reveal_frames = 2
	set_process(true)

func _cancel_entry() -> void:
	if not is_instance_valid(loading_screen) or loading_screen.back.disabled: return
	loading_cancelled = true
	loading_screen.back.disabled = true
	loading_screen.detail.text = "正在返回开始页…"
	if workshop_resources:
		workshop_resources.cancel()

func _reset_entry(message: String) -> void:
	workshop_resources = null
	loading_screen.hide()
	loading_screen.queue_free()
	loading_screen = null
	entering = false
	screen.set_entry_status(false, message)
	set_process(false)

func _process(_delta: float) -> void:
	if not entering: return
	reveal_frames -= 1
	if reveal_frames > 0: return
	if not is_instance_valid(app):
		_prepare_workshop()
		return
	set_process(false)
	var fade := create_tween()
	fade.tween_property(screen, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(_finish_entry)

func _prepare_workshop() -> void:
	if workshop_resources == null:
		if loading_cancelled:
			_reset_entry("")
			return
		var vehicle := Content.vehicle_by_id(SaveStore.data.garage.vehicle_id)
		if vehicle == null and not Content.vehicles.is_empty():
			vehicle = Content.vehicles[0]
		workshop_resources = ResourceWarmup.new()
		workshop_resources.begin(WorkshopPreview.entry_resources(vehicle))
		return
	if not workshop_resources.finished():
		workshop_resources.poll()
		if not workshop_resources.finished():
			if not loading_cancelled:
				loading_screen.update_stage(100 * workshop_resources.fraction(), "正在读取车库资源…")
			return
	if loading_cancelled or workshop_resources.error != OK:
		_reset_entry("" if loading_cancelled else "车库加载失败，请重试")
		return
	if not loading_screen.back.disabled:
		loading_screen.back.disabled = true
		loading_screen.progress.indeterminate = true
		loading_screen.detail.text = "正在布置车库…"
		reveal_frames = 2
		return
	# Resource references stay alive until the garage has attached its own.
	app = APP.instantiate()
	app.title_requested.connect(_return_to_title)
	add_child(app)
	workshop_resources = null
	loading_screen.detail.text = "正在准备展示画面…"
	reveal_frames = 3

func _finish_entry() -> void:
	title_layer.queue_free()
	title_layer = null
	screen = null
	loading_screen = null
	garage_entered.emit()

func _exit_tree() -> void:
	if workshop_resources:
		workshop_resources.close()

