class_name BayBolter
extends BayCreature
## A squirrel or a rabbit: it minds its own business in one spot, stops to look when you come
## near, and bounds off into cover when you come nearer. It creeps back once you have gone.

enum State { AT_HOME, WARY, BOLTING, HIDDEN, RETURNING }

## How it passes the time, and how it looks up.
var pastimes: Array[StringName] = []
var looks_up: StringName
var bounds: StringName
## Metres a second, and how high and how long each bound is.
var pace: float = 5.0
var bound: Vector2 = Vector2(0.9, 0.16)
## The ways out from home, each ending in cover.
var ways: Array[PackedVector3Array] = []
## How long it stays hidden once you are out of its sight.
var shy_for: float = 7.0
var state: State = State.AT_HOME

var _home: Vector3
var _facing: float
var _way: PackedVector3Array
var _gone: float = 0.0
var _wait: float = 0.0


func settle(at: Vector3, facing: Vector3) -> void:
	_home = at
	_facing = atan2(facing.x, facing.z)
	position = at
	rotation.y = _facing
	_wait = _random.randf_range(2.0, 6.0)
	_play(pastimes[0], 0.0)
	_clips.seek(_random.randf() * _clips.current_animation_length)


func startle(from: Vector3) -> void:
	if state == State.AT_HOME or state == State.WARY:
		_bolt(from)


## Which of [param choices] leads best away from [param from].
static func way_out(choices: Array[PackedVector3Array], from: Vector3) -> PackedVector3Array:
	var best: PackedVector3Array = choices[0]
	for way: PackedVector3Array in choices:
		if way[mini(1, way.size() - 1)].distance_to(from) \
				> best[mini(1, best.size() - 1)].distance_to(from):
			best = way
	return best


func _live(delta: float, at: Vector3, speed: float) -> void:
	var distance: float = at.distance_to(global_position)
	match state:
		State.AT_HOME:
			_wait -= delta
			rotation.y = lerp_angle(rotation.y, _facing, 1.0 - exp(-4.0 * delta))
			if _wait < 0.0:
				_wait = _random.randf_range(4.0, 9.0)
				_play(pastimes[_random.randi() % pastimes.size()], 0.3)
			if minds(distance, speed, nerve):
				_bolt(at)
			elif distance < nerve * 1.7:
				state = State.WARY
				_play(looks_up, 0.12)
				_say(_voice)
		State.WARY:
			_face(at - global_position, delta, 5.0)
			if not _clips.is_playing():
				_play(pastimes[0], 0.3)
			if minds(distance, speed, nerve):
				_bolt(at)
			elif distance > nerve * 2.1:
				state = State.AT_HOME
				_wait = 0.0
		State.BOLTING:
			if _run(delta):
				state = State.HIDDEN
				_wait = shy_for
				hide()
		State.HIDDEN:
			_wait = _wait - delta if at.distance_to(_home) > nerve * 2.1 else shy_for
			if _wait < 0.0:
				_way = _way.duplicate()
				_way.reverse()
				_gone = 0.0
				state = State.RETURNING
				_play(bounds, 0.0)
				show()
		State.RETURNING:
			if _run(delta):
				state = State.AT_HOME
				_wait = _random.randf_range(3.0, 6.0)
				_play(pastimes[0], 0.25)


func _bolt(from: Vector3) -> void:
	_way = way_out(ways, from)
	_gone = 0.0
	state = State.BOLTING
	_play(bounds, 0.08)


# Along the way in bounds. True once it has got there.
func _run(delta: float) -> bool:
	_gone += pace * delta
	var left: float = _gone
	for i: int in range(1, _way.size()):
		var leg: Vector3 = _way[i] - _way[i - 1]
		var long: float = leg.length()
		if left < long:
			# A steep leg is one leap; the rest go bound by bound.
			var leap: float = clampf(-leg.y * 0.3, 0.0, 0.6)
			var lift: float = absf(sin(_gone / bound.x * PI)) * bound.y
			position = arc(_way[i - 1], _way[i], leap, left / long) + Vector3.UP * lift
			_face(leg, delta, 14.0)
			return false
		left -= long
	position = _way[-1]
	return true
