class_name Flock
extends Node
## Animals that go about together (#1239): in a line behind whoever they follow, along the way
## that one really went, so they never cut a corner into a wall. The last is always late.
##
## Put it beside them, not over them, and list them under [member members].

## How often the line is told where to go, in seconds.
const TELLS: float = 0.25
## How far apart the marks they follow are, in metres.
const CRUMB: float = 0.25

@export var members: Array[WalkingAnimal] = []
## How far behind the leader the first keeps, and each behind the one before, in metres.
@export var behind: float = 1.0
@export var apart: float = 0.55
## The last falls this much further back, until it notices, in metres, and how long between its
## noticing, in seconds.
@export var straggles: float = 3.5
@export var notices: float = 7.0

var leader: Node3D = null

var _crumbs: PackedVector3Array = []
var _reached: PackedInt32Array = []
var _wait: float = 0.0
var _late: float = 0.0


func _ready() -> void:
	set_physics_process(false)


## Falls in behind [param who], wherever they go, until [method stop].
func follow(who: Node3D) -> void:
	leader = who
	_crumbs = PackedVector3Array([who.global_position])
	_reached.resize(members.size())
	_reached.fill(-1)
	_late = 0.0
	set_physics_process(true)


func stop() -> void:
	leader = null
	_crumbs = []
	set_physics_process(false)


func is_following() -> bool:
	return leader != null


func _physics_process(delta: float) -> void:
	if not is_instance_valid(leader):
		stop()
		return
	_late = fmod(_late + delta, notices)
	if leader.global_position.distance_to(_crumbs[-1]) >= CRUMB:
		_crumbs.append(leader.global_position)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = TELLS
	var place: int = 0
	for i: int in members.size():
		# One of them may be the one in front.
		if members[i] != leader:
			_tell(i, place)
			place += 1


func _tell(i: int, place: int) -> void:
	var back: float = behind + apart * place
	if i == members.size() - 1 and _late < notices * 0.6:
		back += straggles
	var to: int = _crumbs.size() - 1 - ceili(back / CRUMB)
	if to <= _reached[i]:
		return
	var one: WalkingAnimal = members[i]
	# What it has already passed of the last stretch it was given.
	var from: int = maxi(_reached[i], 0)
	while from < to and one.global_position.distance_to(_crumbs[from]) < CRUMB * 1.5:
		from += 1
	var left: float = one.global_position.distance_to(_crumbs[from]) + (to - from) * CRUMB
	one.walk_via(_crumbs.slice(from, to + 1), Vector3.ZERO,
			clampf(left / 0.8, one.pace, one.bolt_pace * 1.25))
	_reached[i] = from
