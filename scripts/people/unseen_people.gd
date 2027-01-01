class_name UnseenPeople
extends Node
## Rests the bodies of people nobody can see (#1215): off the edge of the screen, or behind the
## lie of the land. Sixteen islanders moving their bones and faces took several milliseconds of
## every frame on the opening beach, with all of them on the far side of the hill.
##
## Only the body rests (the [code]Model[/code] under a [Crewmate]). Their round, their walking and
## what they say go on as ever, so they're always where they should be. A resting body stirs now
## and then to keep up with what they're doing, and catches up as they come into sight.
##
## Somebody near, talking, startled, in a cutscene, leading the way, or picking something up or
## putting it down never rests, nor does somebody walking near enough to leave prints you could
## come upon ([Treads]). In a house, [IndoorRest] sees to people instead.

## Nobody this near the player or a camera rests, in metres: their shadow may be in sight, or the
## camera swing round to them.
const NEAR: float = 22.0
## How far from the middle of them something of theirs may be seen, in metres.
const ROOM: float = 2.5
## How long they have to have been out of sight first, in seconds.
const SETTLED: float = 1.0
## How often a resting body stirs, in seconds.
const STIRS: float = 0.5
## How many frames it takes to ask of everybody whether the land hides them.
const ROUND: int = 8
## A camera going this far in one frame, in metres, is a cut: everybody is asked about at once.
const LEAP: float = 3.0
## How far over their feet and how far into the ground a line of sight has to pass, in metres, to
## say that the land hides them, and how far apart along it the ground is asked for.
const OVERHEAD: float = 3.0
const DEEP: float = 1.0
const APART: float = 3.0
const MOST_ASKED: int = 50


## Somebody, and how their body is.
class Body extends RefCounted:
	var who: Crewmate
	var model: Node3D
	var animator: CrewAnimator
	var routine: Islander
	var walker: PersonWalker
	var hidden: bool = false
	var unseen_for: float = 0.0
	var resting: bool = false
	var missed: float = 0.0
	var mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT
	var was_at: Vector3 = Vector3.INF


var _people: Dictionary[int, Body] = {}
var _turn: int = 0
var _eyes: PackedVector3Array = []


func _ready() -> void:
	# Before the bodies, so that somebody coming into sight moves in that same frame.
	process_priority = -1000


func _exit_tree() -> void:
	for body: Body in _people.values():
		if is_instance_valid(body.who):
			_wake(body)
	_people.clear()


func _process(delta: float) -> void:
	_meet()
	# One keeper at a time, or each would take the other's stopping for how the body was.
	if IndoorRest.is_anyone_indoors(get_tree()):
		for body: Body in _people.values():
			body.unseen_for = 0.0
			if is_instance_valid(body.who):
				_wake(body)
		return
	var cameras: Array[Camera3D] = SmallShadows.cameras_of(self)
	var cut: bool = _has_cut(cameras)
	var frustums: Array[Array] = []
	for camera: Camera3D in cameras:
		frustums.append(camera.get_frustum())
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	var land: Terrain3D = GroundSnap.terrain_in(get_tree())
	_turn += 1
	for id: int in _people.keys():
		var body: Body = _people[id]
		if not is_instance_valid(body.who) or not is_instance_valid(body.model):
			_people.erase(id)
			continue
		# Not about at all (gone indoors, or waiting for their part): there's nothing to rest.
		if not body.who.is_present():
			body.unseen_for = 0.0
			continue
		if cut or (_turn + id) % ROUND == 0:
			body.hidden = _is_hidden(body, land)
		var unseen: bool = not cameras.is_empty() and not _is_near(body, player) \
				and (body.hidden or not _is_in_view(body, frustums)) and not _is_busy(body) \
				and not _is_leaving_prints(body, delta)
		if not unseen:
			body.unseen_for = 0.0
			_wake(body)
			continue
		body.unseen_for += delta
		if body.unseen_for >= SETTLED:
			_rest(body, delta)


## Whether [param who]'s body is at rest.
func is_resting(who: Crewmate) -> bool:
	var body: Body = _people.get(who.get_instance_id())
	return body != null and body.resting


## Whether [param land] stands between [param eye] and [param point], with room to spare. Never so
## for an eye under the ground itself, which is looking out of a cave or a cellar.
static func land_hides(land: Terrain3D, eye: Vector3, point: Vector3) -> bool:
	if land == null or not land.data.get_height(eye) < eye.y:
		return false
	var steps: int = clampi(ceili(eye.distance_to(point) / APART), 2, MOST_ASKED)
	for i: int in range(1, steps):
		var at: Vector3 = eye.lerp(point, float(i) / steps)
		if land.data.get_height(at) > at.y + DEEP:
			return true
	return false


func _meet() -> void:
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var who: Crewmate = node as Crewmate
		if who == null or _people.has(who.get_instance_id()):
			continue
		var body: Body = Body.new()
		body.who = who
		body.model = who.get_node_or_null(^"Model") as Node3D
		for part: Node in who.get_children():
			if part is CrewAnimator:
				body.animator = part
			elif part is Islander:
				body.routine = part
			elif part is PersonWalker:
				body.walker = part
		if body.model != null:
			_people[who.get_instance_id()] = body


func _has_cut(cameras: Array[Camera3D]) -> bool:
	var eyes: PackedVector3Array = []
	for camera: Camera3D in cameras:
		eyes.append(camera.global_position)
	var cut: bool = eyes.size() != _eyes.size()
	if not cut:
		for i: int in eyes.size():
			cut = cut or eyes[i].distance_to(_eyes[i]) > LEAP
	_eyes = eyes
	return cut


func _is_hidden(body: Body, land: Terrain3D) -> bool:
	for eye: Vector3 in _eyes:
		if not land_hides(land, eye, body.who.global_position + Vector3.UP * OVERHEAD):
			return false
	return true


func _is_near(body: Body, player: Node3D) -> bool:
	var at: Vector3 = body.who.global_position
	if player != null and player.global_position.distance_to(at) < NEAR:
		return true
	for eye: Vector3 in _eyes:
		if eye.distance_to(at) < NEAR:
			return true
	return false


func _is_leaving_prints(body: Body, delta: float) -> bool:
	var at: Vector3 = body.who.global_position
	var walking: bool = body.was_at.is_finite() \
			and at.distance_to(body.was_at) > Treads.SLOWEST * delta
	body.was_at = at
	if walking:
		for eye: Vector3 in _eyes:
			if eye.distance_to(at) < Treads.NEAR:
				return true
	return false


func _is_in_view(body: Body, frustums: Array[Array]) -> bool:
	var middle: Vector3 = body.who.global_position + Vector3.UP
	for frustum: Array in frustums:
		var inside: bool = true
		for side: Plane in frustum:
			inside = inside and side.distance_to(middle) < ROOM
		if inside:
			return true
	return false


func _is_busy(body: Body) -> bool:
	if body.who.directed or Onlooker.is_busy_reacting(body.who):
		return true
	# What they carry goes with the hand, moving or not, but taking it waits for the hand.
	if body.routine != null and body.routine.is_busy():
		return true
	if body.walker != null and body.walker.is_leading:
		return true
	var conversation: Conversation = Conversation.find(body.who)
	return conversation != null and conversation.is_active() \
			and conversation.partner == body.who


func _rest(body: Body, delta: float) -> void:
	if not body.resting:
		# Stopped by somebody else: theirs to set going again.
		if body.model.process_mode == Node.PROCESS_MODE_DISABLED:
			return
		body.resting = true
		body.missed = delta
		body.mode = body.model.process_mode
		body.model.process_mode = Node.PROCESS_MODE_DISABLED
		return
	if body.missed < STIRS:
		body.missed += delta
		body.model.process_mode = Node.PROCESS_MODE_DISABLED
		return
	# Up for one frame, to take in whatever they've started doing since.
	_catch_up(body)


func _wake(body: Body) -> void:
	if not body.resting:
		return
	body.resting = false
	if is_instance_valid(body.model):
		_catch_up(body)


func _catch_up(body: Body) -> void:
	body.model.process_mode = body.mode
	if body.animator != null and is_instance_valid(body.animator.character):
		body.animator.character.make_up(body.missed)
	body.missed = 0.0
