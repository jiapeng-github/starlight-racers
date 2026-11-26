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
	if not is_instance_valid(screen) or entering: return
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
	# Let the button's pressed state render before creating the 3D garage.
	reveal_frames = 2
	set_process(true)

func _process(_delta: float) -> void:
	if not entering: return
	reveal_frames -= 1
	if reveal_frames > 0: return
	if not is_instance_valid(app):
		app = APP.instantiate()
		app.title_requested.connect(_return_to_title)
		add_child(app)
		reveal_frames = 3
		return
	set_process(false)
	var fade := create_tween()
	fade.tween_property(screen, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(_finish_entry)

func _finish_entry() -> void:
	title_layer.queue_free()
	title_layer = null
	screen = null
	garage_entered.emit()

