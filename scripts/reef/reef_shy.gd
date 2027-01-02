class_name ReefShy
extends Node3D
## Something that hides when you're close or quick and comes out when you keep still (#1143):
## an anemone folding in, a crab, a fish looking out of its hole. It drives [member what]
## with a spring between out (as it was placed) and hidden.

## Emitted as it comes out again, and as it hides.
signal peeped
signal hid

## Everything in this group is shown the watcher by [ReefLife].
const GROUP: StringName = &"reef_shy"
## This close to where it means to be, and this slow, it has got there.
const SETTLED: float = 0.0005

## What moves. Left empty, the first [Node3D] child.
@export var what: Node3D
## Added to where [member what] is, when fully hidden.
@export var hidden_offset: Vector3 = Vector3.ZERO
## Its scale when fully hidden, as a part of its own.
@export var hidden_scale: Vector3 = Vector3(0.15, 0.15, 0.15)
## Closer than this it hides whatever you do, in metres.
@export var near: float = 1.2
## Closer than this it hides if you're quick.
@export var wary: float = 4.0
## How fast is quick, in metres a second.
@export var quick: float = 1.2
## How long it must be calm before it comes out, in seconds.
@export var patience: float = 2.0
## How stiff and how damped the spring is. Hiding is four times as stiff as coming out.
@export var stiffness: float = 40.0
@export var damping: float = 9.0

## Who it watches for. Nobody: it stays out.
var watcher: ReefWatcher
## 1 is right out, 0 hidden.
var out: float = 1.0

var _hiding: bool = false
var _calm: float = 0.0
var _speed: float = 0.0
var _home: Vector3 = Vector3.ZERO
var _size: Vector3 = Vector3.ONE


func _ready() -> void:
	add_to_group(GROUP)
	if what == null:
		for child: Node in get_children():
			if child is Node3D:
				what = child as Node3D
				break
	if what != null:
		_home = what.position
		_size = what.scale


func _process(delta: float) -> void:
	tick(delta)


## Whether it's hiding now.
func is_hiding() -> bool:
	return _hiding


## Moves it on by [param delta] seconds.
func tick(delta: float) -> void:
	if watcher != null and watcher.in_water:
		var far: float = watcher.position.distance_to(global_position)
		var fright: bool = far < near or (far < wary and watcher.velocity.length() > quick)
		# Keep still and it will come out even with you close by.
		if fright and not (far > near * 0.4 and watcher.still_for > patience):
			_calm = 0.0
			if not _hiding:
				_hiding = true
				hid.emit()
		else:
			_calm += delta
	else:
		_calm += delta
	if _hiding and _calm >= patience:
		_hiding = false
		peeped.emit()
	var goal: float = 0.0 if _hiding else 1.0
	# At rest there's nothing to move (#1215).
	if out == goal and _speed == 0.0:
		return
	var stiff: float = stiffness * (4.0 if _hiding else 1.0)
	var drag: float = damping * (2.0 if _hiding else 1.0)
	var step: float = minf(delta, 1.0 / 30.0)
	_speed += ((goal - out) * stiff - _speed * drag) * step
	out = clampf(out + _speed * step, 0.0, 1.15)
	if absf(out - goal) < SETTLED and absf(_speed) < SETTLED:
		out = goal
		_speed = 0.0
	if what != null:
		what.position = _home + hidden_offset * (1.0 - out)
		what.scale = _size * hidden_scale.lerp(Vector3.ONE, out)
