class_name Toss
extends Node
## Throws something up and lets it come down where it will lie, with a small bounce
## (#1209), so you see what you got over the top of whoever broke it open. Only what is
## drawn moves: the thing itself is already where it lands, and so that's what is saved.

## Emitted once it's down.
signal landed

## How high it goes above where it set off, in metres: over a kid's head.
const HIGH: float = 1.4
## How long it's in the air, and how long the bounce at the end takes, in seconds.
const FLIGHT: float = 0.5
const BOUNCE: float = 0.14
const BOUNCE_HIGH: float = 0.12
## The share of the flight it takes to grow to its full size.
const GROWS: float = 0.3

var _look: Node3D = null
var _swell: float = 1.0
var _from: Vector3 = Vector3.ZERO
var _wait: float = 0.0
var _time: float = 0.0


## Throws [param look], a part of [param thing] drawn at its middle, from [param from] (in
## the world) after [param wait] seconds. It is drawn [param swell] times its size at the
## top, so a small thing is still seen.
static func throw(thing: Node3D, look: Node3D, from: Vector3, wait: float,
		swell: float = 1.0) -> Toss:
	var toss: Toss = Toss.new()
	toss._look = look
	toss._from = thing.to_local(from)
	toss._wait = wait
	toss._swell = swell
	look.scale = Vector3.ONE * 0.01
	look.position = toss._from
	thing.add_child(toss)
	return toss


## Where it is after [param time] in the air, setting off from [param from] and landing at
## nothing.
static func place_at(from: Vector3, time: float) -> Vector3:
	if time >= FLIGHT:
		var hop: float = clampf((time - FLIGHT) / BOUNCE, 0.0, 1.0)
		return Vector3.UP * BOUNCE_HIGH * 4.0 * hop * (1.0 - hop)
	var way: float = time / FLIGHT
	var at: Vector3 = from.lerp(Vector3.ZERO, way)
	at.y += HIGH * 4.0 * way * (1.0 - way)
	return at


func _physics_process(delta: float) -> void:
	_time += delta
	var flying: float = maxf(0.0, _time - _wait)
	_look.position = place_at(_from, flying)
	var grown: float = clampf(flying / (FLIGHT * GROWS), 0.01, 1.0)
	var air: float = clampf(flying / FLIGHT, 0.0, 1.0)
	var size: float = lerpf(1.0, _swell, 4.0 * air * (1.0 - air))
	_look.scale = Vector3.ONE * size * maxf(0.01, 1.0 - pow(1.0 - grown, 3.0))
	if flying >= FLIGHT + BOUNCE:
		_look.transform = Transform3D.IDENTITY
		landed.emit()
		queue_free()
