class_name Dodge
extends Node
## Jumping out of the way, as in Ocarina of Time. Interact, with nothing in
## front to use it on, dodges (the [InteractionDetector3D] says when):
##
## - Locked on, the stick picks the move, against the way the player faces
##   the target: left or right sidehops, back (or the stick left alone)
##   backflips, forward rolls in towards it.
## - Not locked on, a roll the way the stick points, if it's pushed. In a fight,
##   the stick left alone flips back from whatever you're fighting, or hops out of
##   the way of something running at you, locked on or not.
##
## A cut is yours to break off once it has landed, and a charge at any time;
## only the swing itself has to be seen through. Pressed a moment too soon, the
## dodge waits and goes as soon as it can. It breaks off the knife's chain. A
## child of the [Player3D], which carries the move out; the moves are
## [DodgeMove]s in data/combat/.

## Which way of dodging.
enum Kind { NONE, SIDEHOP_LEFT, SIDEHOP_RIGHT, BACKFLIP, ROLL }

const SIDEHOP: DodgeMove = preload("res://data/combat/sidehop.tres")
const BACKFLIP: DodgeMove = preload("res://data/combat/backflip.tres")
const ROLL: DodgeMove = preload("res://data/combat/roll.tres")

## How far the stick may be off its middle and still count as left alone.
const STICK_SLACK: float = 0.2

## The hop to either side.
@export var sidehop: DodgeMove = SIDEHOP
## The flip away from the target.
@export var backflip: DodgeMove = BACKFLIP
## The roll, in towards the target or the way the stick points.
@export var roll: DodgeMove = ROLL
## How long a press that came too soon is remembered, in seconds.
@export var remember_seconds: float = 0.27
## In a fight, how near something is before a dodge gets away from it, in metres.
@export var foe_within: float = 12.0

## The ground a set fight is held on, as its middle and how far round it goes (0: anywhere).
var ring_middle: Vector3
var ring: float = 0.0

var _wanted_left: float = 0.0

@onready var _player: Player3D = get_parent() as Player3D
@onready var _detector: InteractionDetector3D = $"../InteractionDetector"
@onready var _duellist: Duellist = get_node_or_null("../Duellist") as Duellist


func _ready() -> void:
	_detector.interact_missed.connect(ask)


func _physics_process(delta: float) -> void:
	if _wanted_left <= 0.0:
		return
	_wanted_left -= delta
	if not _player.controls_enabled:
		_wanted_left = 0.0
	elif can_dodge():
		_wanted_left = 0.0
		try_dodge()


## The button: dodges now, or as soon as what the player is in the middle of lets them.
func ask() -> void:
	if not try_dodge() and _player.controls_enabled and not can_dodge():
		_wanted_left = remember_seconds


## Dodges the way the stick and lock-on say, if the player can. Returns
## whether they dodged.
func try_dodge() -> bool:
	if not can_dodge():
		return false
	var stick: Vector3 = _player.stick_direction()
	var forward: Vector3 = _player.combat_forward()
	var kind: Kind = kind_for(stick, forward, _is_locked())
	var way: Vector3 = direction_for(kind, stick, forward)
	if _detector.duelling and stick.length() <= STICK_SLACK:
		# In a fight the button always gets you out of the way (#902): a beginner
		# told to dodge is often standing still and not locked on.
		var foe: Node3D = _foe()
		if foe != null:
			_player.face_towards(foe.global_position)
			forward = Duellist.flat_direction(_player.global_position, foe.global_position)
			kind = Kind.BACKFLIP
			way = -forward
			var runner: Stumpback = foe as Stumpback
			var aside: Vector3 = Vector3.ZERO if runner == null \
					else runner.side_step(_player.global_position)
			if not aside.is_zero_approx():
				# Straight back is along its line, where it only runs you down.
				kind = Kind.SIDEHOP_RIGHT if aside.dot(right_of(forward)) > 0.0 \
						else Kind.SIDEHOP_LEFT
				way = aside
	if _detector.duelling and kind == Kind.BACKFLIP and not _has_room(way, backflip):
		# With your back to the edge or a stump a flip goes nowhere and you're caught every
		# time (#997): hop to whichever side has the room instead.
		var side: Vector3 = right_of(forward)
		var to_right: bool = _room_to(side) >= _room_to(-side)
		kind = Kind.SIDEHOP_RIGHT if to_right else Kind.SIDEHOP_LEFT
		way = side if to_right else -side
	if kind == Kind.NONE or not _player.dodge(move_for(kind), way):
		return false
	if _duellist != null:
		_duellist.combo.reset()
	return true


## Whether a dodge could start now: the player can move and the knife isn't
## on its way to landing.
func can_dodge() -> bool:
	if not _player.can_dodge():
		return false
	return _duellist == null or not _duellist.is_swinging()


## What Interact would do with nothing in front of the player, for the action
## prompt: the dodge's name while locked on, otherwise nothing ("").
func prompt() -> String:
	if not _is_locked() or not can_dodge():
		return ""
	var stick: Vector3 = _player.stick_direction()
	var move: DodgeMove = move_for(kind_for(stick, _player.combat_forward(), true))
	return move.display_name if move != null else ""


## The move for [param kind], or null for none.
func move_for(kind: Kind) -> DodgeMove:
	match kind:
		Kind.SIDEHOP_LEFT, Kind.SIDEHOP_RIGHT:
			return sidehop
		Kind.BACKFLIP:
			return backflip
		Kind.ROLL:
			return roll
	return null


## Which dodge the stick, pointing along the flat world direction
## [param stick] (zero when left alone), makes for a player facing
## [param facing]: locked on ([param locked]), the side the stick is
## pushed most towards picks it; not locked on, a roll if it's pushed.
static func kind_for(stick: Vector3, facing: Vector3, locked: bool) -> Kind:
	var pushed: bool = Vector2(stick.x, stick.z).length() > STICK_SLACK
	if not locked:
		return Kind.ROLL if pushed else Kind.NONE
	if not pushed:
		return Kind.BACKFLIP
	var ahead: float = stick.dot(facing)
	var aside: float = stick.dot(right_of(facing))
	if absf(aside) > absf(ahead):
		return Kind.SIDEHOP_RIGHT if aside > 0.0 else Kind.SIDEHOP_LEFT
	return Kind.ROLL if ahead > 0.0 else Kind.BACKFLIP


## The flat world direction [param kind] goes in, for a player facing
## [param facing] with the stick along [param stick].
static func direction_for(kind: Kind, stick: Vector3, facing: Vector3) -> Vector3:
	match kind:
		Kind.SIDEHOP_RIGHT:
			return right_of(facing)
		Kind.SIDEHOP_LEFT:
			return -right_of(facing)
		Kind.BACKFLIP:
			return -Vector3(facing.x, 0.0, facing.z).normalized()
		Kind.ROLL:
			# The way the stick points (locked on, that's mostly forward).
			return Vector3(stick.x, 0.0, stick.z).normalized()
	return Vector3.ZERO


## The flat direction to the right of [param facing].
static func right_of(facing: Vector3) -> Vector3:
	var flat: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	return flat.cross(Vector3.UP)


# Whether [param move] made [param way] would get all of its distance: inside the ring, and
# nothing in the road.
func _has_room(way: Vector3, move: DodgeMove) -> bool:
	var from: Vector3 = _player.global_position
	var to: Vector3 = from + way * move.speed * move.seconds
	if ring > 0.0 and LockOn.flat_distance(ring_middle, to) > ring:
		return false
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from + Vector3.UP * 0.5, to + Vector3.UP * 0.5, Stumpback.WALLS, [_player.get_rid()])
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
	# A slope isn't in the road.
	if hit.is_empty():
		return true
	var normal: Vector3 = hit["normal"]
	return absf(normal.y) >= 0.6


# How good a side is to hop to: nothing in the road comes first, then nearer the middle.
func _room_to(way: Vector3) -> float:
	var to: Vector3 = _player.global_position + way * sidehop.speed * sidehop.seconds
	var clear: float = 100.0 if _has_room(way, sidehop) else 0.0
	return clear - (LockOn.flat_distance(ring_middle, to) if ring > 0.0 else 0.0)


# What you're fighting: what you're locked on to, or else the nearest thing you could be.
func _foe() -> Node3D:
	if _is_locked():
		return _player.lock_target
	var found: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(LockOn.GROUP):
		if node is Node3D and (node as Node3D).is_visible_in_tree():
			found.append(node as Node3D)
	return LockOn.nearest(_player.global_position, found, foe_within)


func _is_locked() -> bool:
	return is_instance_valid(_player.lock_target)
