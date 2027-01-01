class_name BayFlyer
extends BayCreature
## A dragonfly or a butterfly. A dragonfly darts and hangs over the water; a butterfly
## flutters from flower to flower and settles. Both keep out of your way.

## Where it goes to and fro, and whether it settles there or hangs in the air.
var haunts: Array[Vector3] = []
var settles: bool = false
## Metres a second, and how much it wavers.
var pace: float = 1.0
var waver: float = 0.25
## How long it stops, least and most.
var stops: Vector2 = Vector2(0.6, 2.2)

var _to: Vector3
var _at: Vector3
var _speed: float = 0.0
var _time: float = 0.0
var _age: float = 0.0


func _init() -> void:
	walks = false


func settle(first: Vector3) -> void:
	_at = first
	_to = first
	position = first
	_age = _random.randf() * 30.0
	_time = _random.randf() * stops.y
	_play(&"fly", 0.0)


func startle(from: Vector3) -> void:
	var best: Vector3 = haunts[0]
	for haunt: Vector3 in haunts:
		if haunt.distance_to(from) > best.distance_to(from):
			best = haunt
	_set_off(best)


func _live(delta: float, at: Vector3, speed: float) -> void:
	_age += delta
	var way: Vector3 = _to - _at
	var left: float = way.length()
	if left < 0.04:
		_time -= delta
		_speed = 0.0
		if settles:
			_play(&"rest", 0.2)
		if minds(at.distance_to(position), speed, nerve):
			startle(at)
		elif _time < 0.0:
			_set_off(haunts[_random.randi() % haunts.size()])
	else:
		_play(&"fly", 0.1)
		_speed = move_toward(_speed, minf(pace, left * 3.5 + 0.1), pace * 4.0 * delta)
		_at += way / left * minf(_speed * delta, left)
		_face(way, delta, 9.0)
	# It wavers in the air, and holds still on a flower.
	var loose: float = waver * (minf(left * 1.5, 1.0) if settles else 1.0)
	position = _at + Vector3(sin(_age * 2.3) * 0.6, sin(_age * 5.1) + 0.5 * sin(_age * 8.7),
			cos(_age * 1.9) * 0.6) * loose


func _set_off(to: Vector3) -> void:
	_to = to
	_time = _random.randf_range(stops.x, stops.y)
