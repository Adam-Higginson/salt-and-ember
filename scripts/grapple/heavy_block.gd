class_name HeavyBlock
extends AnimatableBody3D
## Something too heavy to fetch with the chain launchers. Hook it from the ground and it's you
## that moves. Hang from something by one hook, and the other drags it towards you.
##
## It runs in grooves, from one of its [member stops] to the next, so it can always be
## dragged back again and can never be stuck.
##
## Two of them can be a pair, one either side of you. Then the hook in the first holds you where
## you stand, and the hook in the second draws both together.

signal started
signal settled(stop: int)
signal refused

## How nearly a groove must point at whoever is pulling, as a cosine.
const TOWARDS: float = 0.5
const GROUP: StringName = &"heavy_blocks"
## How far the iron of a ring is from its middle, how far it stands out, and how near to a
## ring a hook has to come down to be taken for being in it.
const RIM: float = 0.41
const PROUD: float = 0.07
const BY_IT: float = 0.8

## Where it can rest, in its parent's space.
@export var stops: Array[Vector3] = []
## Which stops a groove joins, as pairs.
@export var grooves: Array[Vector2i] = []
@export var pace: float = 2.6
## Rings to hook it by, in its own space: the middle of each, facing along its z.
@export var rings: Array[Transform3D] = []
## The other one of a pair, or null.
@export var pair: HeavyBlock = null
## Hooked from the ground, it strains and lets go instead of carrying them to it: for
## something nobody should be taken to.
@export var stands_off: bool = false
## How much further off the middle of the view its rings can be hooked, in degrees. Below 0,
## only the block itself is hooked, by looking straight at it.
@export_range(-1.0, 8.0, 0.5) var help: float = -1.0

## The stop it's at, or on its way to.
var at_stop: int = 0
var _speed: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	set_meta(&"step_surface", "iron")
	sync_to_physics = false
	if not stops.is_empty():
		position = stops[at_stop]


func is_moving() -> bool:
	return not position.is_equal_approx(stops[at_stop])


## Whether its rings can be hooked just now.
func can_be_hooked() -> bool:
	return is_visible_in_tree()


## Whether a jump lets go of it in the middle of a pull.
func lets_go() -> bool:
	return false


## What to tell whoever is pulling on it, or nothing.
func says() -> String:
	return ""


## Drags it a groove nearer to [param puller], in the world. Returns whether it would go.
func haul_towards(puller: Vector3) -> bool:
	if is_moving():
		return false
	var next: int = next_stop(puller)
	if next < 0:
		refused.emit()
		return false
	at_stop = next
	started.emit()
	return true


## The stop it would go to, pulled from [param puller], or -1 if no groove leads that way.
func next_stop(puller: Vector3) -> int:
	var from: Vector3 = stops[at_stop]
	var space: Node3D = get_parent() as Node3D
	var way: Vector3 = (space.to_local(puller) - from).slide(Vector3.UP)
	var best: int = -1
	var most: float = TOWARDS
	for groove: Vector2i in grooves:
		var other: int = -1
		if groove.x == at_stop:
			other = groove.y
		elif groove.y == at_stop:
			other = groove.x
		if other < 0:
			continue
		var along: float = (stops[other] - from).slide(Vector3.UP).normalized().dot(way.normalized())
		if along > most:
			most = along
			best = other
	return best


## Where a hook aimed at [param at] and fired from [param from] closes on it, in the world:
## the near side of a ring if there is one there.
func bite(at: Vector3, from: Vector3) -> Vector3:
	for ring: Transform3D in rings:
		var middle: Vector3 = global_transform * ring.origin
		if middle.distance_to(at) > BY_IT:
			continue
		var out: Vector3 = (global_basis * ring.basis.z).normalized()
		var way: Vector3 = (from - middle).slide(out)
		way = way.normalized() if way.length() > 0.1 else Vector3.UP
		return middle + way * RIM + out * PROUD
	return at


func _physics_process(delta: float) -> void:
	if stops.is_empty() or not is_moving():
		_speed = 0.0
		return
	# It takes some shifting, and then it runs.
	_speed = move_toward(_speed, pace, pace * 1.6 * delta)
	position = position.move_toward(stops[at_stop], _speed * delta)
	if not is_moving():
		settled.emit(at_stop)
