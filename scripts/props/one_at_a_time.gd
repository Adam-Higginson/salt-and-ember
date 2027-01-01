class_name OneAtATime
extends Node3D
## A doorway too narrow for two to pass. Whoever gets to it first goes through, and anybody coming
## the other way steps aside to a place out of their line until they are by. Put it in the middle
## of the opening with its Z through it.
##
## Nobody can be stuck: only the one on the far side ever waits, never the one going through, and
## they give it up after [constant PATIENCE], whatever is keeping the other.

## How wide the opening is to either side of the middle.
const HALF_WIDE: float = 0.65
## Every opening is in this group, so they can tell who is waiting at another.
const GROUP: StringName = &"one_at_a_time"
## Further off than this, or up or down, they aren't at this opening.
const NEAR: float = 4.5
const TALL: float = 1.5
## How far short of their step somebody takes the way, and how far short they are asked to step
## aside when it is taken.
const COMING: float = 1.6
const ASKED: float = 2.0
## How far past the far step they are clear of whoever was waiting.
const CLEAR: float = 0.85
## On the step itself they can still step back; this much past it they can't.
const ON_THE_STEP: float = 0.15
## This far short of the far step they count as out.
const OUT: float = 0.5
const PATIENCE: float = 10.0
## Each tick's wait, a little longer than a tick.
const A_MOMENT: float = 0.1
## Near enough to the place to wait to be standing on it.
const THERE: float = 0.05

## Where the way through begins on each side, along Z: where the ways indoors and out meet it.
@export var step_behind: float = -1.0
@export var step_before: float = 1.0
## Where somebody on each side can wait, clear of every way that leads to the step. They go to the
## nearest, so give one for each way they come from that would otherwise cross another.
@export var aside_behind: PackedVector3Array = [Vector3(1.0, 0.0, -1.5)]
@export var aside_before: PackedVector3Array = [Vector3(1.0, 0.0, 1.5)]

var _going: PersonWalker
var _going_way: float = 0.0
var _kept_waiting: float = 0.0
## Who has been asked to step aside while the one going through goes.
var _asked: Array[PersonWalker] = []
## Who is being kept waiting here this moment.
var _keeping: Array[PersonWalker] = []


func _ready() -> void:
	add_to_group(GROUP)


func _physics_process(delta: float) -> void:
	_keeping.clear()
	var walkers: Array[PersonWalker] = _walkers()
	if _going != null and (_going not in walkers or not _is_still_passing()):
		_going = null
	if _going == null:
		_kept_waiting = 0.0
		_asked.clear()
		_give_way_to_the_first(walkers)
	# Two openings close together would otherwise each keep the other's waiting.
	if _going == null or _kept_waiting > PATIENCE or _is_kept_elsewhere(_going):
		return
	# Once they are out in the open the two step round each other, as they do anywhere.
	var far_step: float = step_before if _going_way > 0.0 else -step_behind
	var is_out: bool = _place_of(_going).z * _going_way > far_step - OUT
	var is_keeping_somebody: bool = false
	for walker: PersonWalker in walkers:
		var way: float = _way_through(walker)
		if walker == _going or way == 0.0 or way == _going_way or not _can_wait(walker):
			continue
		var here: Vector3 = _place_of(walker)
		if walker not in _asked:
			if is_out or _is_between(here) or _from_step(here, -way) > ASKED:
				continue
			_asked.append(walker)
			_ask_aside(walker as GroundWalker, -way)
		if _is_aside(here, -way):
			walker.pause_for(A_MOMENT, (_going.get_parent() as Node3D).global_position)
			_keeping.append(walker)
		is_keeping_somebody = true
	if is_keeping_somebody:
		_kept_waiting += delta


## Who has the way through just now, or null.
func who_is_going() -> PersonWalker:
	return _going


## Whether any narrow opening is keeping [param walker] waiting just now.
static func is_kept(walker: PersonWalker) -> bool:
	for node: Node in walker.get_tree().get_nodes_in_group(GROUP):
		var opening: OneAtATime = node as OneAtATime
		if opening != null and opening.is_keeping(walker):
			return true
	return false


## Whether [param walker] is being kept waiting here just now.
func is_keeping(walker: PersonWalker) -> bool:
	return walker in _keeping


func _is_kept_elsewhere(walker: PersonWalker) -> bool:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: OneAtATime = node as OneAtATime
		if other != null and other != self and other.is_keeping(walker):
			return true
	for node: Node in get_tree().get_nodes_in_group(NarrowWay.GROUP):
		if (node as NarrowWay).is_keeping(walker):
			return true
	return false


# Somebody already in the opening has it before anybody who is only coming up to it.
func _give_way_to_the_first(walkers: Array[PersonWalker]) -> void:
	for must_be_in: bool in [true, false] as Array[bool]:
		for walker: PersonWalker in walkers:
			var way: float = _way_through(walker)
			if way == 0.0:
				continue
			var here: Vector3 = _place_of(walker)
			if _is_between(here) or (not must_be_in and _from_step(here, -way) < COMING):
				_going = walker
				_going_way = way
				return


func _is_still_passing() -> bool:
	if not _going.is_walking:
		return false
	var here: Vector3 = _place_of(_going)
	return _way_through(_going) == _going_way or _is_between(here) \
			or _from_step(here, _going_way) < CLEAR


# The same walk, by way of the place to wait and the step, to face the same way at its end.
func _ask_aside(walker: GroundWalker, side: float) -> void:
	var here: Vector3 = _place_of(walker)
	var aside: Vector3 = here
	var nearest: float = INF
	for place: Vector3 in aside_before if side > 0.0 else aside_behind:
		if here.distance_to(place) < nearest:
			nearest = here.distance_to(place)
			aside = place
	var step: float = step_before if side > 0.0 else step_behind
	var points: PackedVector3Array = [to_global(aside), to_global(Vector3(0.0, 0.0, step))]
	for point: Vector3 in walker.remaining():
		if points.size() > 2 or point.distance_to(points[1]) > ON_THE_STEP:
			points.append(point)
	walker.walk_via(points, walker.facing_at_end())


func _is_aside(here: Vector3, side: float) -> bool:
	for place: Vector3 in aside_before if side > 0.0 else aside_behind:
		if Vector2(here.x - place.x, here.z - place.z).length() < THERE:
			return true
	return false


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


func _place_of(walker: PersonWalker) -> Vector3:
	return to_local((walker.get_parent() as Node3D).global_position)


func _is_between(here: Vector3) -> bool:
	return absf(here.x) < HALF_WIDE and here.z > step_behind + ON_THE_STEP \
			and here.z < step_before - ON_THE_STEP


# How far [param here] is from the step on that side: 1 for the one before it, -1 behind.
func _from_step(here: Vector3, side: float) -> float:
	return Vector2(here.x, here.z - (step_before if side > 0.0 else step_behind)).length()


# Which way their walk takes them through the opening from here, 1 or -1, or 0 if it doesn't.
func _way_through(walker: PersonWalker) -> float:
	var from: Vector3 = _place_of(walker)
	for point: Vector3 in walker.remaining():
		var to: Vector3 = to_local(point)
		if (from.z < 0.0) != (to.z < 0.0):
			var at: Vector3 = from.lerp(to, from.z / (from.z - to.z))
			if absf(at.x) < HALF_WIDE:
				return 1.0 if to.z > from.z else -1.0
		from = to
		if Vector2(from.x, from.z).length() > NEAR:
			return 0.0
	return 0.0
