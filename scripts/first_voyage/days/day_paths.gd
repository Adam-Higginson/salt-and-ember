class_name DayPaths
extends RefCounted
## One footpath network for the whole island, so somebody can walk from any door to any job.
## The island has painted paths ([code]Island/Lines/Paths[/code]) that nobody could follow end to
## end, and four short networks round people's work. This lays [Waypoint]s along the painted
## ones, takes in the four, adds the ways that aren't painted ([param links], drawn in
## [code]village_day.tscn[/code]) and joins them where they meet.

## Metres between one waypoint and the next along a painted path.
const STRIDE: float = 1.6
const Bay = preload("res://scripts/first_voyage/west_bay.gd")
## Two ways this near each other meet, if nothing solid is between.
const MEETS: float = 2.7
## Steeper than this is a drop, not a way, whatever is painted on it.
const STEEPEST: float = 0.9
## Lower than this is in the sea.
const DRY: float = 0.2
## Decks people walk on that the island doesn't say they can.
const DECKS: Array[NodePath] = [^"Island/Jetty/Walkway"]


## Lays the network in [param world] and makes it the only one people find.
static func lay(world: Node3D, links: Node3D, doors: Array[DayDoor]) -> Walkways:
	var ways: Walkways = Walkways.new()
	ways.name = "DayPaths"
	ways.group = Walkways.FOOTPATHS
	for deck: NodePath in DECKS:
		world.get_node(deck).add_to_group(GroundWalker.WALKABLE)
	_ease_onto(world.get_node(^"Island/MillBridge") as Node3D)
	var terrain: Terrain3D = world.get_node(^"Island/Terrain") as Terrain3D
	var strands: Array[Array] = []
	for node: Node in world.get_node(^"Island/Lines/Paths").get_children():
		var path: Path3D = node as Path3D
		if path != null and path.curve != null and path.curve.point_count > 1:
			strands.append(_walk_the_line(ways, path, terrain))
	for node: Node in world.get_tree().get_nodes_in_group(Walkways.FOOTPATHS):
		if node is Walkways:
			strands.append(_take_in(ways, node as Node3D))
			node.remove_from_group(Walkways.FOOTPATHS)
	strands.append(_take_in(ways, links))
	if world.has_node("WestBay"):
		strands.append(_through_the_wood(ways, world, terrain))
	# A waypoint on each doorstep, so nobody sets out by going back the wrong way to the first.
	for door: DayDoor in doors:
		strands.append([_put(ways, "%sDoorstep" % door.name, door.outside())] as Array[Waypoint])
	_join(world, strands)
	_drop_the_cut_off(ways)
	world.add_child(ways)
	return ways


# The bridge's planks end a hand above the ground. This is a slope up to each end that only a
# walker's feet find.
static func _ease_onto(bridge: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var slope: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		var points: PackedVector3Array = PackedVector3Array()
		for z: float in [-1.0, 1.0]:
			points.append(Vector3(side * 2.6, 0.03, z))
			points.append(Vector3(side * 4.2, -0.42, z))
			points.append(Vector3(side * 2.6, -0.42, z))
		slope.points = points
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = slope
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = DayDoor.STEPS_LAYER
		body.collision_mask = 0
		body.add_to_group(GroundWalker.WALKABLE)
		body.add_child(shape)
		bridge.add_child(body)


static func _walk_the_line(ways: Walkways, path: Path3D, terrain: Terrain3D) -> Array:
	var strand: Array[Waypoint] = []
	var length: float = path.curve.get_baked_length()
	var before: Waypoint = null
	var count: int = maxi(ceili(length / STRIDE), 1)
	for i: int in count + 1:
		var at: Vector3 = path.to_global(path.curve.sample_baked(length * i / count))
		at = _on_the_ground(at, terrain)
		if at.y < DRY:
			before = null
			continue
		var point: Waypoint = _put(ways, "%s%d" % [path.name, i], at)
		strand.append(point)
		if before != null and _is_walkable(before.position, at):
			point.links.append(before.name)
		before = point
	return strand


# Follow the same bends, bridge and steps as the player, in walking order.
static func _through_the_wood(ways: Walkways, world: Node3D, terrain: Terrain3D) -> Array:
	var bridge: Node3D = world.get_node("WestBay/BridgeDeck") as Node3D
	bridge.add_to_group(GroundWalker.WALKABLE)
	var path: Array[Vector2] = [
		Vector2(-23, 61), Vector2(-25, 63), Vector2(-26.5, 66), Vector2(-29, 69)]
	var spur: GrassPath = world.get_node("ShrineWood/HideoutSpur") as GrassPath
	for local: Vector3 in spur.points:
		var foot: Vector3 = spur.to_global(local)
		path.append(Vector2(foot.x, foot.z))
	for j: int in range(Bay.Planting.WOOD_PATH.size() - 1, -1, -1):
		var wood: Vector2 = Bay.Planting.WOOD_PATH[j]
		path.append(BayFrame.spot(wood.x, wood.y))
	var fork: int = Bay.Planting.HUT_PATH.find(Bay.Planting.WOOD_PATH[0])
	for j: int in range(fork - 1, -1, -1):
		var hut: Vector2 = Bay.Planting.HUT_PATH[j]
		path.append(BayFrame.spot(hut.x, hut.y))
	var line: Array[Vector3] = []
	for xy: Vector2 in path:
		line.append(Vector3(xy.x, GroundSnap.height_at(terrain, xy.x, xy.y), xy.y))
	var bay := world.get_node(^"WestBay") as Bay
	for end: Vector3 in [bay.bridge_far, bay.bridge_near]:
		line.append(BayFrame.point(end.x, end.y, end.z))
	for j: int in range(Bay.STAIR.size() - 1, -1, -1):
		var step: Vector3 = Bay.STAIR[j]
		line.append(BayFrame.point(step.x, step.y, step.z))
	for mark: Vector2 in [Vector2(-8.8, 28), Vector2(-8.3, 25), Vector2(-7.2, 22.6)]:
		var shore: Vector2 = BayFrame.spot(mark.x, mark.y)
		line.append(Vector3(shore.x, GroundSnap.height_at(terrain, shore.x, shore.y), shore.y))
	line.append(RowingMate.AT_WEST)
	var strand: Array[Waypoint] = []
	for foot: Vector3 in line:
		var point: Waypoint = _put(ways, "BayWalk%d" % strand.size(), foot)
		if not strand.is_empty():
			point.links.append(strand[-1].name)
		strand.append(point)
	return strand


static func _take_in(ways: Walkways, from: Node3D) -> Array:
	var strand: Array[Waypoint] = []
	for child: Node in from.get_children():
		var old: Waypoint = child as Waypoint
		if old == null:
			continue
		var point: Waypoint = _put(ways, "%s_%s" % [from.name, old.name], old.global_position)
		for other: StringName in old.links:
			point.links.append(StringName("%s_%s" % [from.name, other]))
		strand.append(point)
	return strand


static func _put(ways: Walkways, title: String, at: Vector3) -> Waypoint:
	var point: Waypoint = Waypoint.new()
	point.name = title
	point.position = at
	ways.add_child(point)
	return point


# Unless it's up on a deck or a quay.
static func _on_the_ground(at: Vector3, terrain: Terrain3D) -> Vector3:
	var ground: float = GroundSnap.height_at(terrain, at.x, at.z)
	return Vector3(at.x, ground, at.z) if is_finite(ground) and absf(at.y - ground) < 1.0 else at


static func _is_walkable(one: Vector3, other: Vector3) -> bool:
	var flat: float = Vector2(other.x - one.x, other.z - one.z).length()
	return absf(other.y - one.y) <= maxf(flat, 0.3) * STEEPEST


static func _join(world: Node3D, strands: Array[Array]) -> void:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for a: int in strands.size():
		for b: int in range(a + 1, strands.size()):
			for one: Waypoint in strands[a]:
				for other: Waypoint in strands[b]:
					if one.position.distance_to(other.position) > MEETS \
							or not _is_walkable(one.position, other.position):
						continue
					var knee: Vector3 = Vector3.UP * 0.5
					var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
							one.position + knee, other.position + knee)
					if _is_open(world, space, look):
						one.links.append(other.name)


# A bit of path with a cliff at both ends leads nowhere, but would still be the nearest to
# somebody standing by it. Only what joins up is kept.
static func _drop_the_cut_off(ways: Walkways) -> void:
	var next_to: Dictionary[StringName, PackedStringArray] = {}
	for point: Waypoint in ways.waypoints():
		next_to[point.name] = PackedStringArray()
	for point: Waypoint in ways.waypoints():
		for other: StringName in point.links:
			next_to[point.name].append(other)
			next_to[other].append(point.name)
	var most: Dictionary[StringName, bool] = {}
	var seen: Dictionary[StringName, bool] = {}
	for start: StringName in next_to:
		if seen.has(start):
			continue
		var together: Dictionary[StringName, bool] = {start: true}
		var left: Array[StringName] = [start]
		while not left.is_empty():
			for other: String in next_to[left.pop_back()]:
				if not together.has(StringName(other)):
					together[StringName(other)] = true
					left.append(StringName(other))
		seen.merge(together)
		if together.size() > most.size():
			most = together
	for point: Waypoint in ways.waypoints():
		if not most.has(point.name):
			ways.remove_child(point)
			point.free()


# People don't close a way by standing in it.
static func _is_open(world: Node3D, space: PhysicsDirectSpaceState3D,
		look: PhysicsRayQueryParameters3D) -> bool:
	var passed: Array[RID] = []
	for node: Node in world.get_tree().get_nodes_in_group(Speaker.GROUP):
		var body: CollisionObject3D = node.get_parent() as CollisionObject3D
		if body != null:
			passed.append(body.get_rid())
	var player: CollisionObject3D = world.get_tree().get_first_node_in_group(Player3D.GROUP) as CollisionObject3D
	if player != null:
		passed.append(player.get_rid())
	look.exclude = passed
	return space.intersect_ray(look).is_empty()
