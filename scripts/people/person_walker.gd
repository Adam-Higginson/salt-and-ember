class_name PersonWalker
extends Node
## What every walker has in common (#295): it walks its person (its parent)
## along a path one physics tick at a time, turning to face the way they're
## going, then to face the way the mark does once there. They wait, rather
## than push through, while the player stands in their way or someone is
## talking with them, then carry on.
##
## A walk can lead someone ([method lead]): they wait, turned to watch them,
## while that person falls behind. Once there they face the way the last
## stretch of the walk points: draw it at what they're bringing you to.
##
## The walk is in a frame's space (see [method _frame]): the ship's walkways
## for [CrewWalker], so the ship carries the crew as she sails, or the world
## for [GroundWalker], an islander on land. Subclasses only decide how a path
## is found; [CrewAnimator] plays the walk from the signals here.

## Emitted when they set off, and when they stop or start again on the way
## (waiting for the player, or talking): [param moving] says which.
signal walking_changed(moving: bool)
## Emitted when they've reached where they were going.
signal arrived
## Emitted when a walk is over, whether they got there or were stopped.
signal walk_ended

## How fast they walk, in metres a second.
@export var speed: float = 1.1
## How fast they turn, in degrees a second.
@export var turn_speed: float = 300.0
## How close the player can be in front of them before they stop and wait,
## in metres.
@export var personal_space: float = 1.0
## Leading someone, how far behind they can fall before the walker stops to
## wait for them, in metres.
@export var lead_wait_distance: float = 6.0
## Leading someone and waiting, how close they must come before the walker
## sets off again, in metres. Closer than [member lead_wait_distance], so
## the walker doesn't stop and start at the edge.
@export var lead_resume_distance: float = 3.0
## How fast they go leading someone at a run, in metres a second. A
## [CharacterModel] runs rather than walks from its [member CharacterModel.run_from].
@export var lead_run_speed: float = 3.8

## Whether they're on their way somewhere (even if waiting just now).
var is_walking: bool:
	get:
		return not _path.is_empty()
## Whether they're on their way but stopped, waiting for the player to move
## or a conversation to end.
var is_waiting: bool:
	get:
		return is_walking and not _moving
## Whether they're leading someone on this walk (see [method lead]).
var is_leading: bool:
	get:
		return is_walking and is_instance_valid(_follower)

var _crewmate: Node3D = null
## The way still to go, in the frame's space.
var _path: PackedVector3Array = PackedVector3Array()
var _next: int = 0
## Where to face on arrival, as a turn about the up axis in the person's
## parent's space, or NAN to face the way they arrived.
var _end_yaw: float = NAN
var _moving: bool = false
## Who this walk is leading, or null.
var _follower: Node3D = null
## Whether they've stopped to let the one they lead catch up.
var _waiting_for_follower: bool = false
## Seconds they're still stopping on the way, to greet somebody.
var _pause: float = 0.0
## Where they're turned meanwhile, in the world.
var _pause_at: Vector3 = Vector3.ZERO
## Their own speed while a lead has them running, or NAN.
var _speed_before_lead: float = NAN


func _ready() -> void:
	_crewmate = get_parent() as Node3D


## Stops where they are, going nowhere: the turn they'd have made on
## arriving is given up too, so whoever stopped them keeps their facing.
func stop() -> void:
	_end(false)
	_end_yaw = NAN


## Sets off for [param target] (a mark), to stand on it facing the way its -Z
## points. Returns whether they set off. The base has no way to find a path:
## [CrewWalker] and [GroundWalker] do, so a cutscene can send either (#328).
func walk_to(_target: Node3D) -> bool:
	return false


## Makes the walk under way lead [param follower]: they stop to wait while
## [param follower] falls more than [member lead_wait_distance] behind,
## turned to watch them, until they come within [member lead_resume_distance].
## On arriving they face the way they came in. A follower out ahead is no reason
## to wait. With [param running] they go at [member lead_run_speed] until
## the lead is over. The lead ends with the walk.
func lead(follower: Node3D, running: bool = false) -> void:
	if not is_walking:
		return
	_follower = follower
	_waiting_for_follower = false
	if running and is_nan(_speed_before_lead):
		_speed_before_lead = speed
		speed = lead_run_speed
		# They set off as the walk began: say so again, at the new pace.
		if _moving:
			walking_changed.emit(true)


## Stops them on their way for [param seconds] (to say hello), turned towards
## [param point] (world); then they go on.
func pause_for(seconds: float, point: Vector3) -> void:
	if not is_walking:
		return
	_pause = maxf(_pause, seconds)
	_pause_at = point


## The way still to go (in the frame's space), for tests and the editor.
func remaining() -> PackedVector3Array:
	return _path.slice(_next)


## Which way they will face at the end of this walk, in the world, or nought to face however they
## arrive.
func facing_at_end() -> Vector3:
	if is_nan(_end_yaw):
		return Vector3.ZERO
	var facing: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _end_yaw)
	var around: Node3D = get_parent().get_parent() as Node3D
	return around.global_basis * facing if around != null else facing


func _physics_process(delta: float) -> void:
	if _crewmate == null:
		return
	if not is_walking:
		if not is_nan(_end_yaw):
			_turn_to(_end_yaw, delta)
			if is_zero_approx(angle_difference(_crewmate.rotation.y, _end_yaw)):
				_end_yaw = NAN
		return
	if _pause > 0.0:
		_pause -= delta
		_set_moving(false)
		var towards: Vector3 = _pause_at - _crewmate.global_position
		if Vector2(towards.x, towards.z).length() > 0.05:
			_turn_to(_yaw_of(towards), delta)
		return
	if _is_held():
		_set_moving(false)
		if _waiting_for_follower and is_leading:
			_turn_to(_yaw_of(_frame_basis() * _flat_gap_to(_follower)), delta)
		return
	_set_moving(true)
	var here: Vector3 = _to_frame(_crewmate.global_position)
	var step: float = speed * delta
	while step > 0.0 and _next < _path.size():
		var to_goal: Vector3 = _path[_next] - here
		var distance: float = to_goal.length()
		if distance <= step:
			here = _path[_next]
			step -= distance
			_next += 1
		else:
			here += to_goal / distance * step
			step = 0.0
	_crewmate.global_position = _from_frame(here)
	if _next >= _path.size():
		_end(true)
		return
	var heading: Vector3 = _frame_basis() * (_path[_next] - here)
	if Vector2(heading.x, heading.z).length() > 0.001:
		_turn_to(_yaw_of(heading), delta)


## The node whose space the path is in, or null for the world. Subclasses
## say; this is the world.
func _frame() -> Node3D:
	return null


# Starts walking [param path] (in the frame's space), to face [param facing]
# (a world direction) once there, or the way they arrived if it's zero.
func _begin(path: PackedVector3Array, facing: Vector3) -> void:
	_path = path
	_next = 0
	_pause = 0.0
	var was_running: bool = not is_nan(_speed_before_lead)
	_stop_leading()
	_end_yaw = NAN if facing.is_zero_approx() else _yaw_of(facing)
	if _crewmate is Crewmate:
		(_crewmate as Crewmate).rest()
	# Already on the move from a lead at a run: say so again, at their own pace.
	if _moving and was_running:
		walking_changed.emit(true)
	_set_moving(true)


# Whoever they were leading, they lead no longer, at their own pace again.
func _stop_leading() -> void:
	_follower = null
	_waiting_for_follower = false
	if not is_nan(_speed_before_lead):
		speed = _speed_before_lead
		_speed_before_lead = NAN


func _to_frame(point: Vector3) -> Vector3:
	var frame: Node3D = _frame()
	return point if frame == null else frame.to_local(point)


func _from_frame(point: Vector3) -> Vector3:
	var frame: Node3D = _frame()
	return point if frame == null else frame.to_global(point)


func _frame_basis() -> Basis:
	var frame: Node3D = _frame()
	return Basis.IDENTITY if frame == null else frame.global_basis


# Ends the walk under way: [param reached] says whether they got there.
# [signal arrived] (if they did) comes before [signal walk_ended], so whoever
# waits for the end can already tell which it was.
func _end(reached: bool) -> void:
	var was_walking: bool = is_walking
	_stop_leading()
	_path = PackedVector3Array()
	_next = 0
	_set_moving(false)
	if reached:
		arrived.emit()
	if was_walking:
		walk_ended.emit()


# Whether something is stopping them for now: someone talking with them, or
# the player standing in their way.
func _is_held() -> bool:
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.is_active() and conversation.partner == _crewmate:
		return true
	if _is_waiting_for_follower():
		return true
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	if player == null or not player.visible:
		return false
	var here: Vector3 = _to_frame(_crewmate.global_position)
	var them: Vector3 = _to_frame(player.global_position)
	var ahead: Vector3 = _path[_next] - here
	var gap: Vector3 = them - here
	if absf(gap.y) > 1.5:
		return false
	ahead.y = 0.0
	gap.y = 0.0
	if gap.length() > personal_space or ahead.length() < 0.001:
		return false
	return gap.normalized().dot(ahead.normalized()) > 0.3


# Whether to stand and wait for the one they lead: once they've fallen
# [member lead_wait_distance] behind, until they're back within
# [member lead_resume_distance] (or out ahead).
func _is_waiting_for_follower() -> bool:
	if not is_leading:
		_waiting_for_follower = false
		return false
	var here: Vector3 = _to_frame(_crewmate.global_position)
	var gap: Vector3 = _to_frame(_follower.global_position) - here
	# The way on from here, past any point they're standing on already.
	var ahead: Vector3 = Vector3.ZERO
	for i: int in range(_next, _path.size()):
		ahead = _path[i] - here
		ahead.y = 0.0
		if ahead.length() > 0.001:
			break
	var flat: Vector3 = Vector3(gap.x, 0.0, gap.z)
	var out_ahead: bool = ahead.length() > 0.001 and flat.length() > 0.001 \
			and flat.normalized().dot(ahead.normalized()) > 0.5
	if out_ahead:
		_waiting_for_follower = false
	elif _waiting_for_follower:
		_waiting_for_follower = gap.length() > lead_resume_distance
	else:
		_waiting_for_follower = gap.length() > lead_wait_distance
	return _waiting_for_follower


# From the person to [param other] across the ground, in the frame's space.
func _flat_gap_to(other: Node3D) -> Vector3:
	var gap: Vector3 = _to_frame(other.global_position) - _to_frame(_crewmate.global_position)
	gap.y = 0.0
	return gap


# A world direction as a turn about the up axis in the person's parent's
# space, where 0 faces -Z.
func _yaw_of(direction: Vector3) -> float:
	var parent: Node3D = _crewmate.get_parent() as Node3D
	var local: Vector3 = direction
	if parent != null:
		local = parent.global_basis.inverse() * direction
	return atan2(-local.x, -local.z)


func _turn_to(yaw: float, delta: float) -> void:
	_crewmate.rotation.y = rotate_toward(_crewmate.rotation.y, yaw, deg_to_rad(turn_speed) * delta)


func _set_moving(moving: bool) -> void:
	if moving == _moving:
		return
	_moving = moving
	walking_changed.emit(moving)
