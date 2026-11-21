class_name TouchState
extends RefCounted

var regions: Dictionary = {}
var fingers: Dictionary = {}
var boost_pending := false

func update_finger(index: int, point: Vector2, pressed: bool) -> void:
	var old_boost := is_held("boost")
	if pressed:
		var action := ""
		for name in regions:
			if (regions[name] as Rect2).has_point(point):
				action = name
				break
		fingers[index] = action
	else:
		fingers.erase(index)
	if not old_boost and is_held("boost"):
		boost_pending = true

func is_held(action: String) -> bool:
	return fingers.values().has(action)

func steering() -> float:
	return float(is_held("right")) - float(is_held("left"))

func consume_boost() -> bool:
	var pending := boost_pending
	boost_pending = false
	return pending

func clear() -> void:
	fingers.clear()
	boost_pending = false

