class_name StickStep
extends RefCounted
## Left and right as single steps, whatever is pressed. A stick sends an event for every change in
## how far it's pushed, so one flick would count many times over: here it has to go well over, and
## come most of the way back before it counts again.

const OVER: float = 0.5
const BACK: float = 0.3

var _is_over: bool = false


## 1 for a step right, -1 for left, 0 for neither.
func read(event: InputEvent) -> int:
	if event is InputEventJoypadMotion:
		return _tilt(event)
	if event.is_action_pressed("move_right"):
		return 1
	return -1 if event.is_action_pressed("move_left") else 0


func _tilt(event: InputEvent) -> int:
	if not event.is_action("move_right") and not event.is_action("move_left"):
		return 0
	var lean: float = event.get_action_strength("move_right") - event.get_action_strength("move_left")
	if absf(lean) < BACK:
		_is_over = false
	elif absf(lean) >= OVER and not _is_over:
		_is_over = true
		return 1 if lean > 0.0 else -1
	return 0
