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
## [constant STEP_UP].

## The group of bodies a walker steps up onto and walks over, like a bridge's
## deck, rather than the ground beneath.
const WALKABLE: StringName = &"walkable"
## How far above their feet something walkable can be for them to step onto
## it, in metres: a bridge's end, not a deck they pass under.
const STEP_UP: float = 0.6
## How many things in the way a look down for something walkable passes
## through (a rail, someone else) before giving up.
const LOOKS: int = 4

## Whether to keep their feet on the island's ground.
@export var follow_ground: bool = true

var _terrain: Terrain3D = null


func _ready() -> void:
	super()
	# Deferred, so the terrain has loaded wherever it is in the tree.
	_settle.call_deferred()


func _physics_process(delta: float) -> void:
	_level_the_way()
	super(delta)
	_put_on_ground()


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
# no ground to follow (no terrain, or off its edge). Tests stand in their own.
func _ground_height(point: Vector3) -> float:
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
	if is_nan(_ground_height(_crewmate.global_position)):
		return
	var height: float = _crewmate.global_position.y
	for i: int in range(_next, _path.size()):
		_path[i].y = height


func _put_on_ground() -> void:
	if _crewmate == null or not follow_ground:
		return
	_crewmate.global_position.y = _ground_at(_crewmate.global_position)


func _settle() -> void:
	# Put off to the end of the first frame: the scene may be gone by then.
	if not is_inside_tree():
		return
	_put_on_ground()
