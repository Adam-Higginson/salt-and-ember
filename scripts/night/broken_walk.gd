extends RefCounted
## How the thing in Nell's kitchen walks (#834): it doesn't, quite. It stands dead
## still, then it is somewhere else, and what carried it there bent the wrong way.
## This says when it moves and how each joint is thrown. Whoever is staging it
## reads that off and moves it.

## It has just stopped: the foot is down.
signal landed
## A joint has gone, while it stood still.
signal cracked

enum Way { HELD, LURCHING, TICKING }

const LURCH_PACE: float = 3.1

var way: Way = Way.HELD
## How fast it is going: nothing, or far too fast.
var pace: float = 0.0
## Turned, nodded and tipped, in radians.
var head: Vector3 = Vector3.ZERO
var chest: Vector3 = Vector3.ZERO
## Left and right.
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var knees: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _left: float = 0.5
var _ticks: int = 0
var _shiver: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _head: Vector3 = Vector3.ZERO
var _chest: Vector3 = Vector3.ZERO
var _hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _knees: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _init(seeded: int = 834) -> void:
	_rng.seed = seeded


## [param wants] is whether it has anywhere to go. [param wild] is how far its
## joints are thrown, from 0 to 1.
func advance(delta: float, wants: bool, wild: float = 1.0) -> void:
	_left -= delta
	if _left <= 0.0:
		_next(wants, wild)
	pace = LURCH_PACE if way == Way.LURCHING else 0.0
	# There in two or three frames, and then not a hair further.
	var snap: float = 1.0 - exp(-52.0 * delta)
	_shiver = maxf(0.0, _shiver - delta)
	var shake: Vector3 = Vector3.ZERO
	if _shiver > 0.0:
		shake = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * wild
	head = head.lerp(_head, snap) + shake * 0.05
	chest = chest.lerp(_chest, snap) + shake * 0.008
	for i: int in 2:
		hands[i] = hands[i].lerp(_hands[i], snap) + shake * 0.02
		knees[i] = knees[i].lerp(_knees[i], snap) + shake * 0.012
		feet[i] = feet[i].lerp(_feet[i], snap)


func _next(wants: bool, wild: float) -> void:
	match way:
		Way.HELD when wants:
			way = Way.LURCHING
			_left = _rng.randf_range(0.11, 0.26)
			_throw(wild)
			return
		Way.LURCHING:
			landed.emit()
		Way.TICKING when _ticks > 0:
			_tick(wild)
			return
	# The neck goes round by itself in little clicks, or nothing moves at all.
	if way != Way.TICKING and _rng.randf() < 0.4:
		way = Way.TICKING
		_ticks = _rng.randi_range(2, 5)
		_left = _rng.randf_range(0.15, 0.4)
		return
	way = Way.HELD
	_left = _rng.randf_range(0.9, 1.5) if _rng.randf() < 0.22 else _rng.randf_range(0.16, 0.55)
	if _rng.randf() < 0.5:
		_shiver = _rng.randf_range(0.06, 0.2)


func _tick(wild: float) -> void:
	_ticks -= 1
	_left = _rng.randf_range(0.05, 0.13)
	var far: Vector3 = Vector3(1.5, 0.5, 1.15) * wild
	_head = (_head + Vector3(0.24, -0.06, 0.21) * signf(_head.x + 0.001)).clamp(-far, far)
	cracked.emit()


func _throw(wild: float) -> void:
	# Tipped the other way from last time, so it never settles.
	var over: float = -1.0 if _head.z > 0.0 else 1.0
	_head = Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.35, 0.45),
			over * _rng.randf_range(0.25, 0.95)) * wild
	_chest = Vector3(-over * _rng.randf_range(0.03, 0.17), _rng.randf_range(-0.14, 0.03),
			_rng.randf_range(-0.12, 0.06)) * wild
	var lame: int = _rng.randi_range(0, 1)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_hands[i] = Vector3.ZERO
		if _rng.randf() < 0.45:
			_hands[i] = Vector3(side * _rng.randf_range(0.1, 0.5), _rng.randf_range(-0.5, 0.35),
					_rng.randf_range(-0.7, -0.1)) * wild
		# One knee goes back like a bird's and that foot is left behind it.
		var bad: float = 1.0 if i == lame else 0.25
		_knees[i] = Vector3(side * _rng.randf_range(0.0, 0.13), _rng.randf_range(-0.05, 0.03),
				_rng.randf_range(0.16, 0.34)) * bad * wild
		_feet[i] = Vector3(side * _rng.randf_range(-0.05, 0.13), 0.0,
				_rng.randf_range(0.06, 0.26)) * bad * wild
