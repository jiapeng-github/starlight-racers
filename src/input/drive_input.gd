extends Node

var touch := TouchState.new()
var enabled := false
var key_boost := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bind("steer_left", [KEY_A, KEY_LEFT])
	_bind("steer_right", [KEY_D, KEY_RIGHT])
	_bind("boost", [KEY_SPACE])
	_bind("rescue", [KEY_R])
	_bind("pause_race", [KEY_ESCAPE])

func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)

func _input(event: InputEvent) -> void:
	if not enabled or get_tree().paused:
		return
	if event is InputEventScreenTouch:
		touch.update_finger(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventScreenDrag:
		touch.update_finger(event.index, event.position, true)
	elif event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT:
		touch.update_finger(-1, event.position, event.pressed)
	elif event is InputEventMouseMotion and event.device != -1 and touch.fingers.has(-1):
		touch.update_finger(-1, event.position, true)
	if event.is_action_pressed("boost") and not event.is_echo():
		key_boost = true

func steering() -> float:
	if not enabled:
		return 0.0
	return clampf(touch.steering() + Input.get_axis("steer_left", "steer_right"), -1.0, 1.0)

func consume_boost() -> bool:
	var requested := key_boost or touch.consume_boost()
	# Consume even when the keyboard expression short circuits.
	touch.boost_pending = false
	key_boost = false
	return requested and enabled

func clear() -> void:
	touch.clear()
	key_boost = false
	for action in ["steer_left", "steer_right", "boost"]:
		if InputMap.has_action(action):
			Input.action_release(action)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		clear()
