class_name NarrowWay
extends Node3D
## A passage too narrow for two to pass, with rooms off it. Whoever gets to it first goes through,
## and anybody else who means to waits in the room they're in, out of the way of every door, until
## the passage is clear. Nobody is ever made to wait inside it, so it can't jam.
##
## Each [Marker3D] under it is a mouth: where a room gives on to the passage. Each marker under that
## is somewhere in the room to wait. For a single opening use [OneAtATime].

const GROUP: StringName = &"narrow_way"
## Further off than this, or up or down, they aren't coming here.
const NEAR: float = 7.0
const TALL: float = 1.5
## How much of their walk still to go is looked at, and how finely.
const AHEAD: float = 6.0
const STEP: float = 0.12
## How far short of it somebody takes the way, and how far short they're asked to wait if it's taken.
const COMING: float = 1.6
const ASKED: float = 2.0
## How far past the mouth they're clear of whoever was waiting.
const CLEAR: float = 0.85
## After this long they stop waiting, whatever is keeping the other.
const PATIENCE: float = 14.0
## Each tick's wait, a little longer than a tick.
const A_MOMENT: float = 0.1
const THERE: float = 0.05

## The narrow part, from above: across and along in this node's own space.
@export var parts: Array[Rect2] = []

var _going: PersonWalker
var _kept_waiting: float = 0.0
## Who has been sent to wait, first come first, and where.
var _asked: Dictionary[PersonWalker, Marker3D] = {}
var _keeping: Array[PersonWalker] = []


func _ready() -> void:
	add_to_group(GROUP)


func _physics_process(delta: float) -> void:
	_keeping.clear()
	var walkers: Array[PersonWalker] = _walkers()
	for walker: PersonWalker in _asked.keys():
		if walker not in walkers:
			_asked.erase(walker)
	if _going != null and (_going not in walkers or not _is_still_passing(_going)):
		_going = null
	if _going == null:
		_kept_waiting = 0.0
		_going = _first_of(walkers)
		_asked.erase(_going)
	if _going == null or _kept_waiting > PATIENCE:
		return
	var is_keeping_somebody: bool = false
	for walker: PersonWalker in walkers:
		if walker == _going or not _can_wait(walker) or _is_inside(_place_of(walker)):
			continue
		if not _asked.has(walker):
			var short: float = _before_it(walker)
			if short < 0.0 or short > ASKED:
				continue
			_ask_to_wait(walker as GroundWalker)
		if _asked.has(walker) and _is_at(walker, _asked[walker]):
			walker.pause_for(A_MOMENT, (_going.get_parent() as Node3D).global_position)
			_keeping.append(walker)
		is_keeping_somebody = true
	if is_keeping_somebody:
		_kept_waiting += delta


## Who has the way just now, or null.
func who_is_going() -> PersonWalker:
	return _going


## Whether [param walker] is being kept waiting here just now.
func is_keeping(walker: PersonWalker) -> bool:
	return walker in _keeping


# Somebody already in it has it, then whoever has waited longest, then whoever is nearly there.
func _first_of(walkers: Array[PersonWalker]) -> PersonWalker:
	for walker: PersonWalker in walkers:
		if _is_inside(_place_of(walker)):
			return walker
	for walker: PersonWalker in _asked:
		if _before_it(walker) >= 0.0:
			return walker
	for walker: PersonWalker in walkers:
		var short: float = _before_it(walker)
		if short >= 0.0 and short < COMING and not OneAtATime.is_kept(walker):
			return walker
	return null


func _is_still_passing(walker: PersonWalker) -> bool:
	var here: Vector3 = _place_of(walker)
	if _is_inside(here):
		return true
	# Kept at another door before they've got as far as this one, they don't hold it shut.
	if OneAtATime.is_kept(walker):
		return false
	return _before_it(walker) >= 0.0 or _mouth_near(here).position.distance_to(here) < CLEAR


# The same walk, by way of the place to wait and the mouth, to face the same way at its end.
func _ask_to_wait(walker: GroundWalker) -> void:
	var here: Vector3 = _place_of(walker)
	var mouth: Marker3D = _mouth_near(here)
	var place: Marker3D = null
	for node: Node in mouth.get_children():
		var spot: Marker3D = node as Marker3D
		if spot != null and spot not in _asked.values():
			place = spot
			break
	# Nowhere left to stand out of the way: they wait where they are.
	if place == null:
		walker.pause_for(A_MOMENT, global_position)
		return
	_asked[walker] = place
	var points: PackedVector3Array = [place.global_position, mouth.global_position]
	var is_past: bool = false
	for point: Vector3 in walker.remaining():
		is_past = is_past or _is_inside(to_local(point))
		if is_past:
			points.append(point)
	walker.walk_via(points, walker.facing_at_end())


func _is_at(walker: PersonWalker, place: Marker3D) -> bool:
	var gap: Vector3 = (walker.get_parent() as Node3D).global_position - place.global_position
	return Vector2(gap.x, gap.z).length() < THERE


func _mouth_near(here: Vector3) -> Marker3D:
	var nearest: Marker3D = null
	for node: Node in get_children():
		var mouth: Marker3D = node as Marker3D
		if mouth != null and (nearest == null
				or mouth.position.distance_to(here) < nearest.position.distance_to(here)):
			nearest = mouth
	return nearest


# How far they still have to walk before they're in it, or -1 if their walk doesn't go there.
func _before_it(walker: PersonWalker) -> float:
	var from: Vector3 = _place_of(walker)
	var gone: float = 0.0
	for point: Vector3 in walker.remaining():
		var to: Vector3 = to_local(point)
		var length: float = Vector2(to.x - from.x, to.z - from.z).length()
		for i: int in ceili(length / STEP) + 1:
			var along: float = minf(float(i) * STEP, length)
			if _is_inside(from.lerp(to, along / length if length > 0.0 else 1.0)):
				return gone + along
		gone += length
		if gone > AHEAD:
			break
		from = to
	return -1.0


func _is_inside(here: Vector3) -> bool:
	for part: Rect2 in parts:
		if part.has_point(Vector2(here.x, here.z)):
			return true
	return false


func _place_of(walker: PersonWalker) -> Vector3:
	return to_local((walker.get_parent() as Node3D).global_position)


# A cutscene's or a guide's way is laid out by hand: they keep to it.
func _can_wait(walker: PersonWalker) -> bool:
	return walker is GroundWalker and not walker.is_leading \
			and not walker.get_parent().get(&"directed")


func _walkers() -> Array[PersonWalker]:
	var found: Array[PersonWalker] = []
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var somebody: Crewmate = node as Crewmate
		if somebody == null or not somebody.is_present():
			continue
		var walker: PersonWalker = somebody.get_node_or_null(^"Walker") as PersonWalker
		if walker == null or not walker.is_walking:
			continue
		var here: Vector3 = _place_of(walker)
		if absf(here.y) < TALL and Vector2(here.x, here.z).length() < NEAR:
			found.append(walker)
	return found
