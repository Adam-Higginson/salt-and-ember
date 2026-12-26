class_name ClemComesAlong
extends Node3D
## Clem comes with you for the supper things (#1036): up to the hives, down to Tom's, and
## round to the crab's beach, so there's one thing to do at a time and somebody to do it with.
##
## Three lines run from the bend above Tom's steps ([code]ToHives[/code], [code]ToBeach[/code]
## and [code]ToNells[/code]), so Clem can go from any one place to any other along them. They
## must start at the same point. [code]Toms[/code] marks where on the way to the beach Clem
## waits for you at Tom's.
##
## Which part they're at is worked out from the story's flags, so a loaded voyage picks up
## where it was, and a save keeps how far along the way they'd got (see [Kept]). Nothing
## here is needed to finish: every errand works without Clem.

## What there is for Clem to do. NONE is before Nell asks, and from the cooking on.
enum Part { NONE, BEES, FOUND, TOMS, AWAY, BACK, BEACH, HOME }

const Shopping = preload("res://scripts/intro/shopping.gd")
const TALK: StringName = &"supper_run"
## Clem has told you what else the stew wants.
const SPLIT: StringName = &"home_supper_split"
## Clem has gone ahead for the spice while you see to Tom's pots.
const OFF: StringName = &"home_clem_off"
## Clem has led you down as far as Tom's. Kept as a flag, not asked of where they stand:
## running up to you takes them off the spot again.
const LED: StringName = &"home_clem_led"
## Clem has told you about the crab.
const CRAB: StringName = &"home_crab_shown"
## Their run, a little quicker than your walk and slower than your run.
const RUN: float = 4.2
## They wait when you're this far behind, until you're this close, in metres.
const WAIT_AT: float = 7.0
const RESUME_AT: float = 4.0
## Further than this and they go on by themselves, out of your sight.
const LOST: float = 32.0
## How near they come to talk, and from how far off they'll run up to you.
const CLOSE: float = 2.4
const RUN_UP: float = 14.0
## Near enough to call something across to you.
const HAIL: float = 7.0
## How far to one side of them you look as they start talking, in metres.
const ASIDE: float = 1.3
## How often they think again about where they're going, in seconds.
const THINK: float = 0.4
## How near a line they must be to carry on along it, in metres.
const ON_THE_WAY: float = 4.0

@export var player: Player3D
@export var twin: Crewmate
## Nell's cottage: while you're in it, [code]NellsSupper[/code] has Clem.
@export var house: Node3D

var part: Part = Part.NONE

var _walker: GroundWalker
var _pace: float
var _ways: Array[PackedVector3Array] = []
var _toms: float = 0.0
var _since: float = 0.0
## Where they were when they last thought, to notice they've been stopped.
var _was: Vector3 = Vector3.INF
var _seen_here: bool = false
## How far along the way they'd got when they last led you, so that going in at a door
## doesn't move them on (#1062). INF for nowhere yet.
var _reached: Vector3 = Vector3.INF

@onready var _talk: Conversation = Conversation.find(self)


func _ready() -> void:
	_walker = twin.get_node(^"Walker") as GroundWalker
	_pace = _walker.speed
	for label: String in ["ToHives", "ToBeach", "ToNells"]:
		_ways.append(ActorCues.route_points(get_node(label) as Path3D))
	_toms = _along(_ways[1], ($Toms as Node3D).global_position)
	_talk.started.connect(_on_started)
	_talk.ended.connect(_on_ended)
	Kept.join(self)


func to_dict() -> Dictionary:
	if _reached == Vector3.INF:
		return {}
	return {"reached": [_reached.x, _reached.y, _reached.z]}


func restore(data: Dictionary) -> void:
	var at: Array = data.get("reached", [])
	if at.size() < 3:
		_reached = Vector3.INF
		return
	var x: float = at[0]
	var y: float = at[1]
	var z: float = at[2]
	_reached = Vector3(x, y, z)
	_seen_here = false


## The lines they run along.
func ways() -> Array[PackedVector3Array]:
	return _ways


## Which part the story is at.
static func part_of(state: DialogueState) -> Part:
	if not state.is_set(LentTool.FROM) or not state.is_set(&"home_shown_way") \
			or state.is_set(LentTool.UNTIL) or state.is_set(&"home_bedtime"):
		return Part.NONE
	if not state.is_set(SPLIT):
		return Part.FOUND if Shopping.has_thyme(state) else Part.BEES
	if not Shopping.has_herring(state):
		return Part.AWAY if state.is_set(OFF) and not Shopping.has_spice(state) else Part.TOMS
	if Shopping.has_spice(state):
		return Part.HOME
	return Part.BEACH if state.is_set(CRAB) else Part.BACK


func _physics_process(delta: float) -> void:
	# They wait if you stop to talk to somebody.
	if _talk.is_active() and not _talk.is_cutscene() and part != Part.NONE \
			and part != Part.AWAY and twin.talk == TALK:
		_halt()
	# Not while you're reading, indoors, or on the way back from a save.
	if _talk.is_active() or HomeKeeper.is_inside(house, player) or not player.controls_enabled:
		return
	var now: Part = part_of(Game.dialogue)
	if now != part or not _seen_here:
		_begin(now)
	if part == Part.NONE:
		return
	_since += delta
	if _since < THINK:
		return
	_since = 0.0
	# Whoever stands in a walker's way holds it up, so somebody stood still would keep Clem
	# there for good. They go round you.
	var stuck: bool = _walker.is_walking and twin.global_position.distance_to(_was) < 0.05
	_was = twin.global_position
	if stuck:
		_run(_walker.remaining())
	if part != Part.AWAY and twin.is_present() and _off_the_way() <= ON_THE_WAY:
		_reached = twin.global_position
	match part:
		Part.FOUND, Part.BACK:
			_meet()
		Part.AWAY:
			var gone: float = twin.global_position.distance_to(player.global_position)
			# Never in front of you: if you came after them, they wait there.
			if gone > RUN_UP and _is_unseen(twin.global_position):
				_leave()
		_:
			if part == Part.TOMS and not Game.dialogue.is_set(LED) \
					and twin.global_position.distance_to(_place_for(part)) < WAIT_AT:
				Game.dialogue.set_flag(LED)
			# Once Tom has said what he wants, and they've led you down to him, they tell
			# you they're off, from where they are: running to you across the jetty would
			# take them in a straight line through the sea.
			if part == Part.TOMS and Game.dialogue.is_set(&"home_tom_told") \
					and not Shopping.has_spice(Game.dialogue) and Game.dialogue.is_set(LED) \
					and twin.global_position.distance_to(player.global_position) < HAIL \
					and _is_way_clear():
				_halt()
				_tell()
				return
			_go_on()
			if part == Part.HOME and _is_there() and _is_unseen(twin.global_position):
				# In at Nell's door.
				_leave()


# The story has moved on, or you've only just come ashore or out of Nell's.
func _begin(now: Part) -> void:
	var fresh: bool = not _seen_here
	var before: Part = part
	part = now
	_seen_here = true
	_since = THINK
	if now == Part.NONE:
		# Unless somebody else has them by now (Nell's kitchen, the lookout).
		if before != Part.NONE and twin.talk == TALK:
			_halt()
			twin.talk = &"twin"
		return
	twin.talk = TALK
	_halt()
	match now:
		Part.AWAY:
			if fresh:
				_leave()
				return
			_run(_way_to(_ways[1][-1]))
		Part.BACK:
			if fresh and _reached != Vector3.INF:
				_stand_at(_reached)
			# Or still in Nell's kitchen, high over the island, if you saved in there.
			elif not twin.is_present() or _off_the_way() > ON_THE_WAY:
				_come_back()
		Part.HOME:
			if fresh or not twin.is_present() \
					or twin.global_position.distance_to(player.global_position) > LOST:
				_leave()
				return
			twin.head.say_now("That's everything! Come on, Nell's waiting.")
		_:
			# You bought the spice while they were off after it: they come back to you.
			if now == Part.TOMS and not twin.is_present() and not _is_unseen(_place_for(now)):
				_come_back()
			# Where they'd got to when the save was made.
			elif fresh and _reached != Vector3.INF:
				_stand_at(_reached)
			# Where the save or the talk left them, if that's on the way.
			elif not twin.is_present() or _off_the_way() > ON_THE_WAY:
				_stand_at(_place_for(now))


# Runs ahead to the next place, waiting whenever you fall behind.
func _go_on() -> void:
	if not twin.is_present():
		return
	var gap: float = twin.global_position.distance_to(player.global_position)
	if _is_there():
		_halt()
		twin.face_towards(player.global_position)
		return
	var goal: Vector3 = _place_for(part)
	var ahead: bool = _distance(player.global_position, goal) \
			< _distance(twin.global_position, goal)
	if gap > LOST and _is_unseen(twin.global_position) and _is_unseen(goal):
		_stand_at(goal)
	elif gap > WAIT_AT and not ahead:
		if _walker.is_walking:
			_halt()
		twin.face_towards(player.global_position)
	elif not _walker.is_walking and (ahead or gap < RESUME_AT):
		_run(_way_to(goal))


# Runs up to you with something to say, and says it.
func _meet() -> void:
	var gap: float = twin.global_position.distance_to(player.global_position)
	if gap < CLOSE:
		_halt()
		_tell()
	elif gap < RUN_UP and absf(twin.global_position.y - player.global_position.y) < 2.5 \
			and _is_way_clear():
		var near: Vector3 = player.global_position.move_toward(twin.global_position, CLOSE * 0.7)
		_run(PackedVector3Array([near]))
	elif not _walker.is_walking and not _is_there():
		_run(_way_to(_place_for(part)))


# Says what they have to say, once you're free to hear it.
func _tell() -> void:
	if not HomeKeeper.is_settled(player):
		return
	# Turn to look past them, so you don't hide them.
	var way: Vector3 = twin.global_position - player.global_position
	way.y = 0.0
	player.camera_rig.show_point(twin.global_position + Vector3.UP
			+ way.normalized().cross(Vector3.UP) * ASIDE)
	_talk.begin(TALK, player, twin)


# Whether nothing solid is between you, however the ground slopes.
func _is_way_clear() -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			twin.global_position + Vector3.UP, player.global_position + Vector3.UP,
			0xFFFFFFFF, [twin.get_rid(), player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# Back along the promenade from the beach, from wherever you can't see.
func _come_back() -> void:
	var length: float = _length(_ways[1])
	var off: float = _toms + RUN_UP
	while off < length and not _is_unseen(_at(_ways[1], off)):
		off += 4.0
	_stand_at(_at(_ways[1], minf(off, length)))


# Before its cues, one of which walks Clem to the table.
func _on_started(tree_id: StringName) -> void:
	if tree_id == &"into_nells":
		_halt()


func _on_ended(tree_id: StringName) -> void:
	if tree_id == &"out_of_nells" and _seen_here:
		# The first time out they're on the step with you. After that they've gone on.
		var now: Part = part_of(Game.dialogue)
		if now != Part.NONE and part != Part.NONE:
			twin.set_present(true)
			_stand_at(_place_for(now) if _reached == Vector3.INF else _reached)
			_seen_here = false


# Where Clem waits in [param which] part.
func _place_for(which: Part) -> Vector3:
	match which:
		Part.BEES, Part.FOUND:
			return _ways[0][-1]
		Part.TOMS, Part.BACK, Part.AWAY:
			return _at(_ways[1], _toms)
		Part.BEACH:
			return _ways[1][-1]
	return _ways[2][-1]


func _is_there() -> bool:
	var gap: Vector3 = _place_for(part) - twin.global_position
	return Vector2(gap.x, gap.z).length() < 0.6


func _stand_at(spot: Vector3) -> void:
	_halt()
	twin.set_present(true)
	twin.global_position = spot
	twin.reset_physics_interpolation()
	twin.face_towards(player.global_position)
	twin.snap_turn()


func _leave() -> void:
	_reached = Vector3.INF
	_halt()
	twin.set_present(false)


func _halt() -> void:
	if _walker.is_walking:
		_walker.stop()
	_walker.speed = _pace


func _run(points: PackedVector3Array) -> void:
	_walker.speed = RUN
	_walker.walk_via(_round_you(points))


# [param points] with a step to the side first, if you're standing in the way.
func _round_you(points: PackedVector3Array) -> PackedVector3Array:
	var here: Vector3 = twin.global_position
	var you: Vector3 = _flat(player.global_position - here)
	if you.length() > _walker.personal_space + 0.5 or you.length() < 0.01:
		return points
	# The first bend past you: any nearer one is where you're standing, or behind it.
	var next: int = 0
	while next < points.size() - 1 \
			and _flat(points[next] - here).length() < you.length() + _walker.personal_space:
		next += 1
	var ahead: Vector3 = _flat(points[next] - here)
	var blocked: bool = false
	for point: Vector3 in points.slice(0, next + 1):
		blocked = blocked or you.normalized().dot(_flat(point - here).normalized()) > 0.25
	if not blocked:
		return points
	var side: Vector3 = you.normalized().cross(Vector3.UP) * (_walker.personal_space + 0.2)
	if side.dot(ahead) < 0.0:
		side = -side
	if not _walker.is_way_clear(here + side) and _walker.is_way_clear(here - side):
		side = -side
	var way: PackedVector3Array = [here + side]
	if you.dot(ahead) > 0.0:
		way.append(here + side + you * 1.5)
	way.append_array(points.slice(next))
	return way


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


# Whether you couldn't see somebody standing at [param spot].
func _is_unseen(spot: Vector3) -> bool:
	var head: Vector3 = spot + Vector3.UP * 1.2
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not camera.is_position_in_frustum(head):
		return true
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			camera.global_position, head, 0xFFFFFFFF, [twin.get_rid(), player.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# The bends from where Clem is to [param goal], along the lines.
func _way_to(goal: Vector3) -> PackedVector3Array:
	return way_between(_ways, twin.global_position, goal)


func _off_the_way() -> float:
	var line: PackedVector3Array = _ways[_nearest(_ways, twin.global_position)]
	return _at(line, _along(line, twin.global_position)).distance_to(twin.global_position)


func _distance(from: Vector3, to: Vector3) -> float:
	return _length(way_between(_ways, from, to))


## The way from [param from] to [param to] along [param ways], lines that all start at the
## same point: back to that point and out again, unless both are on one line.
static func way_between(ways: Array[PackedVector3Array], from: Vector3,
		to: Vector3) -> PackedVector3Array:
	var first: int = _nearest(ways, from)
	var last: int = _nearest(ways, to)
	var start: float = _along(ways[first], from)
	var end: float = _along(ways[last], to)
	if first == last:
		return _stretch(ways[first], start, end)
	var way: PackedVector3Array = _stretch(ways[first], start, 0.0)
	way.append_array(_stretch(ways[last], 0.0, end).slice(1))
	return way


# Which of [param ways] passes nearest [param spot].
static func _nearest(ways: Array[PackedVector3Array], spot: Vector3) -> int:
	var best: int = 0
	var least: float = INF
	for i: int in ways.size():
		var gap: float = _at(ways[i], _along(ways[i], spot)).distance_to(spot)
		if gap < least:
			least = gap
			best = i
	return best


static func _length(line: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total


# How far along [param line] its nearest point to [param spot] is.
static func _along(line: PackedVector3Array, spot: Vector3) -> float:
	var best: float = 0.0
	var least: float = INF
	var gone: float = 0.0
	for i: int in line.size() - 1:
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(spot, line[i], line[i + 1])
		if on.distance_to(spot) < least:
			least = on.distance_to(spot)
			best = gone + line[i].distance_to(on)
		gone += line[i].distance_to(line[i + 1])
	return best


static func _at(line: PackedVector3Array, off: float) -> Vector3:
	var gone: float = 0.0
	for i: int in line.size() - 1:
		var length: float = line[i].distance_to(line[i + 1])
		if off <= gone + length:
			return line[i].move_toward(line[i + 1], maxf(off - gone, 0.0))
		gone += length
	return line[-1]


# The points of [param line] from one distance along it to another, either way.
static func _stretch(line: PackedVector3Array, from: float, to: float) -> PackedVector3Array:
	var points: PackedVector3Array = [_at(line, from)]
	var gone: float = 0.0
	var between: PackedVector3Array = []
	for i: int in line.size() - 1:
		gone += line[i].distance_to(line[i + 1])
		if gone > minf(from, to) + 0.05 and gone < maxf(from, to) - 0.05:
			between.append(line[i + 1])
	if from > to:
		between.reverse()
	points.append_array(between)
	points.append(_at(line, to))
	return points
