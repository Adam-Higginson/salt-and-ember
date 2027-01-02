class_name GroundWalker
extends PersonWalker
## Walks a person (its parent) over open ground, in the world's own space
## (#295): the land version of [CrewWalker]. It goes in a straight line to a
## mark, or through a list of marks in turn, facing the way they go and
## turning to face the mark's way at the end. It has no map of the island, so
## whoever places the marks keeps the way between them clear (an islander's
## errand is a short, open stroll).
##
## Waiting for the player and for conversations, the turning and the signals
## are [PersonWalker]'s, so a [CrewAnimator] plays the walk from it just as it
## does on the ship.
##
## On an island with a [Terrain3D] (the first node in the [code]ground[/code]
## group) they keep their feet on it as they go, whatever height the marks
## were placed at. Where something walkable stands over the ground (a
## bridge's deck: a body in the [constant WALKABLE] group) they walk on that
## instead, rather than through it, if it's no higher above their feet than
## [constant STEP_UP]. A path's drawn stones stand a little proud of the
## ground, so on them they stand on the slab, not in it (#1060).

## The group of bodies a walker steps up onto and walks over, like a bridge's
## deck, rather than the ground beneath.
const WALKABLE: StringName = &"walkable"
## How far above their feet something walkable can be for them to step onto
## it, in metres: a bridge's end, not a deck they pass under.
const STEP_UP: float = 0.6
## How near somebody ahead must be before they step round them, how far to the
## side they step, and how close to their line counts as in the way, in metres.
const ROUND_FROM: float = 1.7
const ROUND_BY: float = 0.75
const IN_THE_WAY: float = 0.6
## Nearer than this, in metres, two people's shoulders would meet: whoever is walking gives
## ground, this fast at most in metres a second. Not in their last steps to where they're going.
const ELBOW_ROOM: float = 0.55
const GIVES_GROUND: float = 1.0
const LAST_STEPS: float = 0.6
## After this long giving ground they carry on regardless, or somebody stood on a corner of their
## way would hold them there.
const GIVES_UP: float = 1.0
## And how far up or down the ground there may be, in metres: no stepping aside off a jetty.
const DROP: float = 0.5
## How often they look whether somebody is in the way, in seconds.
const ROUND_LOOKS: float = 0.1
## How many things in the way a look down for something walkable passes
## through (a rail, someone else) before giving up.
const LOOKS: int = 4
## How far ahead and behind along their way a stone still holds them, in
## metres: up before the leading boot reaches its edge, not dropped while the
## other is still on it, and not dipping into the gaps between stones.
const STONE_REACH: float = 0.25
## How fast they rise onto a stone and settle off it, in metres a second: quick
## enough for a flight taken at a run, slow enough not to pop.
const STONE_RISE: float = 2.0
const STONE_FALL: float = 1.2
## How often somebody standing still makes sure of the ground under them, in seconds: it can be
## reshaped, or a deck laid over it.
const FOOTING: float = 0.25
## The same for somebody walking where nobody can see them: short enough that, even at a run up a
## steep deck, they never climb more than [constant STEP_UP] between looks.
const UNSEEN_FOOTING: float = 0.1
## Room for somebody, and for the shadow they throw, in metres.
const TALL: float = 5.0

## Whether to keep their feet on the island's ground.
@export var follow_ground: bool = true

## Whether they step round other people on the way (#885).
@export var steps_round: bool = true

var _terrain: Terrain3D = null
## Who they're stepping round just now, so they only do it once each.
var _rounding: Node3D = null
## Seconds they have been giving ground without a break.
var _giving: float = 0.0
var _round_in: float = 0.0
## Who was near enough to brush past at the last look, by instance id: they may be gone by now.
var _near: PackedInt64Array = []
## How far a path's stones hold them above the ground just now.
var _lift: float = 0.0
## Where they were last stood on the ground, for good, and how long until they look again.
var _stood: Vector3 = Vector3.INF
var _look_in: float = 0.0


func _ready() -> void:
	super()
	# Deferred, so the terrain has loaded wherever it is in the tree.
	_settle.call_deferred()


func _physics_process(delta: float) -> void:
	# A cutscene's or a guide's way is laid out by hand: they keep to it.
	_round_in -= delta
	if steps_round and is_walking and _moving and not is_leading \
			and not _crewmate.get(&"directed"):
		if _round_in <= 0.0:
			# Over in half a pace, and it means asking where everybody is.
			_round_in = ROUND_LOOKS
			_step_round()
			_see_who_is_near()
		# Every tick, or they'd edge aside in jerks.
		_give_ground(delta)
	_level_the_way()
	super(delta)
	_look_in -= delta
	if _crewmate == null:
		return
	# Where nobody can see, a stone is stepped onto outright: they ease up it a tick at a time.
	var is_unseen: bool = is_walking and not _is_seen()
	if _look_in <= 0.0 or (not is_unseen if is_walking else _crewmate.global_position != _stood):
		_put_on_ground(is_unseen)


# Walking where nobody can see, their feet needn't find the ground at every step (#1215). Somebody
# in a staged moment always does: it can cut to them at any frame.
func _is_seen() -> bool:
	return _crewmate.get(&"directed") or InSight.share(_crewmate, _crewmate.global_position, TALL) > 0.0


## Sets off for [param target] (a mark), to stand on it facing the way its -Z
## points. Returns whether they set off.
func walk_to(target: Node3D) -> bool:
	return walk_to_point(target.global_position, -target.global_basis.z)


## Sets off for [param point] (in world space), to face [param facing] (a
## world direction) once there, or the way they arrived if it's zero.
## Returns whether they set off.
func walk_to_point(point: Vector3, facing: Vector3 = Vector3.ZERO) -> bool:
	return walk_via(PackedVector3Array([point]), facing)


## Sets off through [param points] (in world space) in turn, ending at the
## last, to face [param facing] there. Returns whether they set off (false
## with no points).
func walk_via(points: PackedVector3Array, facing: Vector3 = Vector3.ZERO) -> bool:
	if points.is_empty() or _crewmate == null:
		return false
	var along: PackedVector3Array = points.duplicate()
	for i: int in along.size():
		along[i].y = _ground_at(along[i])
	_begin(along, facing)
	return true


# Adds a step to the side when somebody is close ahead on their line. Everyone
# steps to their own right, so two people meeting pass each other; to the left
# if there's something solid on that side.
func _step_round() -> void:
	var here: Vector3 = _crewmate.global_position
	if is_instance_valid(_rounding):
		if _flat(_rounding.global_position - here).length() < ROUND_FROM + 0.4:
			return
		_rounding = null
	var ahead: Vector3 = _flat(_path[_next] - here)
	var left_to_go: float = ahead.length()
	if left_to_go < 0.05:
		return
	ahead /= left_to_go
	for node: Node in get_tree().get_nodes_in_group(Speaker.GROUP):
		var other: Crewmate = node.get_parent() as Crewmate
		if other == null or other == _crewmate or not other.is_present():
			continue
		var gap: Vector3 = _flat(other.global_position - here)
		var along: float = gap.dot(ahead)
		if along <= 0.0 or along > minf(ROUND_FROM, left_to_go) \
				or (gap - ahead * along).length() > IN_THE_WAY \
				or absf(other.global_position.y - here.y) > 1.5:
			continue
		var right: Vector3 = ahead.cross(Vector3.UP)
		for side: Vector3 in [right, -right]:
			var step: Vector3 = here + ahead * along + side * ROUND_BY
			# And on from there, or a step beside a doorway is a step into its post.
			if _is_clear(here, step) and _is_clear(step, _path[_next]):
				step.y = _ground_at(step)
				_path.insert(_next, step)
				break
		_rounding = other
		return


# Anybody they could be shoulder to shoulder with before the next look.
func _see_who_is_near() -> void:
	_near.clear()
	for node: Node in get_tree().get_nodes_in_group(Speaker.GROUP):
		var other: Crewmate = node.get_parent() as Crewmate
		if other != null and other != _crewmate \
				and _flat(other.global_position - _crewmate.global_position).length() < ROUND_FROM:
			_near.append(other.get_instance_id())


# Paths that cross at an angle, or a gap with no room to step round: they edge past each other
# rather than through.
func _give_ground(delta: float) -> void:
	_giving = _giving + delta if _edge_past(delta) else 0.0


# Whether somebody is that close. Past GIVES_UP they are left where they are.
func _edge_past(delta: float) -> bool:
	var here: Vector3 = _crewmate.global_position
	if _next == _path.size() - 1 and _flat(_path[_next] - here).length() < LAST_STEPS:
		return false
	for id: int in _near:
		var other: Crewmate = instance_from_id(id) as Crewmate
		if other == null or not other.is_present() or other.asleep:
			continue
		var apart: Vector3 = _flat(here - other.global_position)
		var gap: float = apart.length()
		if gap >= ELBOW_ROOM or absf(other.global_position.y - here.y) > 1.5:
			continue
		if _giving > GIVES_UP:
			return true
		var ahead: Vector3 = _flat(_path[_next] - here).normalized()
		var aside: Vector3 = ahead.cross(Vector3.UP)
		# To the side they're already on, or their right if they're face to face.
		if apart.dot(aside) < -0.05:
			aside = -aside
		if not _can_step_to(here + aside * ELBOW_ROOM):
			aside = -aside
			if not _can_step_to(here + aside * ELBOW_ROOM):
				return true
		_crewmate.global_position += aside * minf(GIVES_GROUND * delta, ELBOW_ROOM - gap)
		return true
	return false


# Whether there's room to step aside to [param point], and ground there to stand on.
func _can_step_to(point: Vector3) -> bool:
	return _is_clear(_crewmate.global_position, point) \
			and absf(_ground_at(point) - point.y) < DROP


# Whether nothing solid (people aside) stands between two points at knee height.
func _is_clear(from: Vector3, to: Vector3) -> bool:
	var up: Vector3 = Vector3.UP * 0.45
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + up, to + up)
	var passed: Array[RID] = []
	for node: Node in get_tree().get_nodes_in_group(Speaker.GROUP):
		var body: CollisionObject3D = node.get_parent() as CollisionObject3D
		if body != null:
			passed.append(body.get_rid())
	query.exclude = passed
	return _crewmate.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


## Whether nothing solid (people aside) is between them and [param point] (world).
func is_way_clear(point: Vector3) -> bool:
	return _is_clear(_crewmate.global_position, Vector3(point.x, _crewmate.global_position.y, point.z))


# The height of the ground at [param point] (world), or the point's own
# height where there's no terrain; or of something walkable over the ground
# there, within a step of the point.
func _ground_at(point: Vector3) -> float:
	if not follow_ground:
		return point.y
	var height: float = _ground_height(point)
	var ground: float = point.y if is_nan(height) else height
	var deck: float = _walkable_height(point, ground)
	return ground if is_nan(deck) else maxf(deck, ground)


# The top of something walkable under [param point] (world), between a step
# above it and [param ground], or NAN where there's nothing walkable.
func _walkable_height(point: Vector3, ground: float) -> float:
	if _crewmate == null or not _crewmate.is_inside_tree():
		return NAN
	var top: float = maxf(point.y, ground) + STEP_UP
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(point.x, top, point.z), Vector3(point.x, ground - 0.05, point.z))
	var space: PhysicsDirectSpaceState3D = _crewmate.get_world_3d().direct_space_state
	var passed: Array[RID] = []
	for i: int in LOOKS:
		query.exclude = passed
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return NAN
		var body: Object = hit.get("collider")
		if body is Node and (body as Node).is_in_group(WALKABLE):
			var at: Vector3 = hit.get("position", Vector3.ZERO)
			return at.y
		var rid: RID = hit.get("rid", RID())
		passed.append(rid)
	return NAN


# The island's ground height at [param point] (world), or NAN where there's
# no ground to follow (no terrain, or off its edge). A room built into the hill
# ([RoomFloor]) has its own. Tests stand in their own.
func _ground_height(point: Vector3) -> float:
	var indoors: float = RoomFloor.height_at(get_tree(), point)
	if not is_nan(indoors):
		return indoors
	if _terrain == null:
		_terrain = get_tree().get_first_node_in_group(GroundSnap.GROUND_GROUP) as Terrain3D
	if _terrain == null:
		return NAN
	return GroundSnap.height_at(_terrain, point.x, point.z)


# Puts the way still to go at their own height while they're on the ground,
# so how far they've left is measured across it (#318). The ground decides
# their height: measured in 3D, a mark a few centimetres above the ground
# under their feet beside it (the height read where they set off doesn't
# always match) is never reached, because each step up is put back on the
# ground, and they walk on the spot forever.
func _level_the_way() -> void:
	if _crewmate == null or not follow_ground or not is_walking:
		return
	var height: float = _crewmate.global_position.y
	# Level already, as far as the next mark and the last.
	if _next < _path.size() and _path[_next].y == height and _path[-1].y == height:
		return
	if is_nan(_ground_height(_crewmate.global_position)):
		return
	for i: int in range(_next, _path.size()):
		_path[i].y = height


# [param at_once] stands them there outright, with no easing onto a stone.
func _put_on_ground(at_once: bool = false) -> void:
	if _crewmate == null or not follow_ground:
		_lift = 0.0
		return
	var here: Vector3 = _crewmate.global_position
	here.y -= _lift
	here.y = _ground_at(here)
	var wanted: float = _stone_lift(here)
	var rate: float = STONE_RISE if wanted > _lift else STONE_FALL
	_lift = wanted if at_once \
			else move_toward(_lift, wanted, rate * get_physics_process_delta_time())
	_crewmate.global_position.y = here.y + _lift
	_stood = _crewmate.global_position if is_equal_approx(_lift, wanted) else Vector3.INF
	# Not all of them in the same step.
	_look_in = (UNSEEN_FOOTING if is_walking else FOOTING) \
			* (0.8 + 0.004 * (get_instance_id() % 100))


# How far above [param ground] (a place on it, in the world) a path's stones
# hold somebody there, or just ahead of them on their way.
func _stone_lift(ground: Vector3) -> float:
	var tree: SceneTree = get_tree()
	if not tree.has_group(&"path_slabs"):
		return 0.0
	var top: float = PathStones.top_at(tree, ground)
	if is_walking and _next < _path.size():
		var along: Vector3 = _flat(_path[_next] - ground).normalized() * STONE_REACH
		for spot: Vector3 in [ground + along, ground - along]:
			top = maxf(top, PathStones.top_at(tree, spot))
	return maxf(0.0, top - ground.y) if is_finite(top) else 0.0


func _settle() -> void:
	# Put off to the end of the first frame: the scene may be gone by then.
	if not is_inside_tree():
		return
	_put_on_ground(true)
