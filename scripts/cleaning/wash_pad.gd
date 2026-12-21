extends RefCounted
## The stick must pass through neutral after opening the bucket.
var device: int = -1
var stick: Vector2 = Vector2.ZERO
var pressure: float = 0.
var bucket_down: bool = false
var armed: bool = false


func reset(id: int) -> void:
	device = id
	stick = Vector2.ZERO
	pressure = 0.
	bucket_down = false
	armed = false


func axis(event: InputEventJoypadMotion) -> bool:
	if event.device != device:
		reset(event.device)
	match event.axis:
		JOY_AXIS_RIGHT_X: stick.x = event.axis_value
		JOY_AXIS_RIGHT_Y:
			stick.y = event.axis_value
			if absf(stick.y) < .2:
				armed = true
		JOY_AXIS_TRIGGER_RIGHT:
			pressure = clampf((event.axis_value - .1)/.82,0.,1.)
		JOY_AXIS_TRIGGER_LEFT:
			if event.axis_value < .28:
				bucket_down = false
			elif event.axis_value > .6 and not bucket_down:
				bucket_down = true
				return true
	return false


func direction() -> Vector2:
	var amount: float = clampf((stick.length() - .18)/.8,0.,1.)
	return stick.normalized() * amount * (.48 + .52*amount)


func tip() -> float:
	return clampf((stick.y - .22)/.68,0.,1.) if armed else 0.
