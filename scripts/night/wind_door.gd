extends RefCounted
## A heavy door the wind has got hold of (#834): it works at the latch, bursts,
## slams back against the wall, bounces, and is left swinging. Only the hinge's
## sums. scripts/intro/nells_facade.gd turns the door by them.

## It hit the wall this hard, in radians a second.
signal banged(speed: float)
## It started back the other way, loudly enough to creak.
signal creaked

## Shut, and flat against the wall.
const SHUT: float = 0.0
const WALL: float = 1.74
## How much of its speed it keeps when it bounces.
const BOUNCE: float = 0.46
const DRAG: float = 0.75
## Two shoves that don't quite do it, and the one that does.
const SHOVES: Array[Vector3] = [
	Vector3(0.15, 0.07, 20.0), Vector3(0.62, 0.09, 24.0), Vector3(1.35, 0.42, 34.0)]
## When it bursts, for whoever is timing a sound or a light by it.
const BURSTS_AT: float = 1.35
## Where it hangs between gusts, and how firmly.
const HANGS: float = 1.2
const HANG: float = 2.4

var angle: float = 0.0
var speed: float = 0.0
var elapsed: float = 0.0
var _from: float = 0.0


func _init(at: float = 0.0) -> void:
	angle = at
	_from = at


func advance(delta: float) -> void:
	# Small steps, or a slow frame would throw it through the wall.
	var steps: int = maxi(1, ceili(delta / 0.008))
	for i: int in steps:
		_step(delta / steps)


func _step(delta: float) -> void:
	elapsed += delta
	var push: float = 0.0
	for shove: Vector3 in SHOVES:
		if elapsed >= shove.x and elapsed < shove.x + shove.y:
			push = shove.z
	if elapsed < BURSTS_AT:
		# Something still holds it: it is dragged back after each shove.
		push -= (angle - _from) * 220.0 + speed * 6.0
	elif elapsed > BURSTS_AT + 0.42:
		push += (HANGS - angle) * HANG + _gust()
	var before: float = speed
	speed += (push - speed * DRAG) * delta
	angle += speed * delta
	if angle > WALL:
		angle = WALL
		if speed > 0.6:
			banged.emit(speed)
		speed *= -BOUNCE
	elif elapsed < BURSTS_AT:
		# It is still on the latch, and only rattles.
		angle = maxf(angle, SHUT)
	elif speed < 0.0 and angle < SHUT + 0.12:
		# Only on its way back: bursting, it has to swing through here, not leap past.
		angle = SHUT + 0.12
		speed = absf(speed) * BOUNCE
	if before * speed < 0.0 and elapsed > BURSTS_AT + 1.0 and absf(angle - HANGS) > 0.16:
		creaked.emit()


# Never the same twice, and strong enough now and then to find the wall again.
func _gust() -> float:
	var breath: float = sin(elapsed * 1.7) * sin(elapsed * 0.61 + 1.0) + 0.5 * sin(elapsed * 3.1 + 2.0)
	return 3.4 * breath
