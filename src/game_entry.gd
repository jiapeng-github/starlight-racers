extends Node
## Launch at the title; the existing app continues to own garage and race flow.
signal garage_entered
const APP := preload("res://scenes/app.tscn")
var screen: StartScreen
var title_layer: CanvasLayer
var app: Node
var entering := false
var reveal_frames := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.max_fps = 60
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

func _enter_garage() -> void:
	if entering: return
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

