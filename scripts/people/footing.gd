class_name Footing
extends RefCounted
## What is underfoot at a place: the island's ground, the floor of a room built into it, something
## walkable laid over it, and the stones of a path. Whoever walks asks here, people
## ([GroundWalker]) and animals ([WalkingAnimal]) alike (#1239).

## The group of bodies a walker steps up onto and walks over, like a bridge's deck, rather than
## the ground beneath.
const WALKABLE: StringName = &"walkable"
## How far above their feet something walkable can be for them to step onto it, in metres: a
## bridge's end, not a deck they pass under.
const STEP_UP: float = 0.6
## How many things in the way a look down for something walkable passes through (a rail, someone
## else) before giving up.
const LOOKS: int = 4
## How far ahead and behind along their way a stone still holds them, in metres: up before the
## leading boot reaches its edge, not dropped while the other is still on it, and not dipping into
## the gaps between stones.
const STONE_REACH: float = 0.25


## The height of the ground at [param point], all in the world, or NAN where there is none to
## follow (no terrain, or off its edge). A room built into the hill ([RoomFloor]) has its own.
static func ground(asker: Node, point: Vector3) -> float:
	var indoors: float = RoomFloor.height_at(asker.get_tree(), point)
	if not is_nan(indoors):
		return indoors
	var terrain: Terrain3D = \
			asker.get_tree().get_first_node_in_group(GroundSnap.GROUND_GROUP) as Terrain3D
	return NAN if terrain == null else GroundSnap.height_at(terrain, point.x, point.z)


## The top of something walkable under [param point], between a step above it and
## [param height], the ground there, or NAN where nothing is.
static func deck(asker: Node3D, point: Vector3, height: float) -> float:
	var top: float = maxf(point.y, height) + STEP_UP
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(point.x, top, point.z), Vector3(point.x, height - 0.05, point.z))
	var space: PhysicsDirectSpaceState3D = asker.get_world_3d().direct_space_state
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


## Where feet at [param point] stand: on a deck if there is one, or on the ground. With neither,
## the point's own height.
static func under(asker: Node3D, point: Vector3) -> float:
	var height: float = ground(asker, point)
	height = point.y if is_nan(height) else height
	var over: float = deck(asker, point, height)
	return height if is_nan(over) else maxf(over, height)


## How far above [param at], a place on the ground, a path's stones hold somebody there, or just
## ahead of them or behind as they go along [param way] (zero if they stand).
static func stones(asker: Node, at: Vector3, way: Vector3 = Vector3.ZERO) -> float:
	var tree: SceneTree = asker.get_tree()
	if not tree.has_group(&"path_slabs"):
		return 0.0
	var top: float = PathStones.top_at(tree, at)
	if way != Vector3.ZERO:
		var along: Vector3 = way.normalized() * STONE_REACH
		for spot: Vector3 in [at + along, at - along]:
			top = maxf(top, PathStones.top_at(tree, spot))
	return maxf(0.0, top - at.y) if is_finite(top) else 0.0
