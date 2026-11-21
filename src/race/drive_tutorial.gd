class_name DriveTutorial
extends RefCounted

enum Step { TURN, BOOST, RESCUE, DONE }
var step := Step.TURN
var steering_seconds := 0.0
var status := "new"

func observe(delta: float, steering_input: float, boosting: bool) -> void:
	if step == Step.TURN:
		if absf(steering_input) > 0.2:
			steering_seconds += delta
		if steering_seconds >= 0.6:
			step = Step.BOOST
	elif step == Step.BOOST and boosting:
		step = Step.RESCUE

func manual_rescue() -> void:
	if step == Step.RESCUE:
		step = Step.DONE
		status = "completed"

func skip() -> void:
	step = Step.DONE
	status = "skipped"

func prompt() -> String:
	match step:
		Step.TURN: return "1 / 3  ◀ ▶  轻按左右，试着转弯"
		Step.BOOST: return "2 / 3  点击闪电图标，向前冲！"
		Step.RESCUE: return "3 / 3  点击回转箭头，试试救援"
	return ""
