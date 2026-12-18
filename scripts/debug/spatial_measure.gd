class_name SpatialMeasure
extends RefCounted
## Where things actually are in the running scene (#616): how far a thing
## hangs above whatever is under it, how far apart two things are, whether a
## loose end is near any surface at all, and where the water is.
##
## Geometry only. It says a rope end is 2.4 m from the nearest surface; it
## does not say whether that is wrong. Judging the arrangement is still a
## matter of looking at it -- this is here so the looking starts from
## measurements instead of from guesses about coordinates.

## How far to look for a surface before calling something loose, in metres.
const LOOK: float = 12.0
## Within this of a surface, a thing is touching it rather than floating.
const TOUCHING: float = 0.05
## How many pieces of nearby geometry to name.
const CANDIDATES: int = 4


## The six ways to look for the nearest surface.
static func around() -> Array[Vector3]:
	return [Vector3.DOWN, Vector3.UP, Vector3.LEFT, Vector3.RIGHT,
			Vector3.FORWARD, Vector3.BACK]


## Everything worth knowing about where [param path] sits in [param scene].
func about(scene: Node, path: String) -> Dictionary:
	var node: Node3D = find(scene, path)
	if node == null:
		return {"error": "There's nothing called '%s' here." % path}
	var box: AABB = bounds(node)
	var said: Dictionary = {
		"node": String(scene.get_path_to(node)),
		"position": _three(node.global_position),
		"bounds": {
			"centre": _three(box.get_center()),
			"size": _three(box.size),
			"bottom": snappedf(box.position.y, 0.001),
			"top": snappedf(box.position.y + box.size.y, 0.001),
		},
	}
	if box.size == Vector3.ZERO:
		said["draws_nothing"] = true
	# The rays below find physics bodies only, and a prop like creel_arm.tscn is
	# all mesh and no collider: without this, measuring a pot against the arm it
	# hangs from reports some far-off seabed as the nearest surface.
	var close: Array[Dictionary] = nearest_visible(scene, box.get_center(), node)
	if not close.is_empty():
		said["visible"] = close
	var guesses: PackedStringArray = guessy_parts(node)
	if not guesses.is_empty():
		said["bounds"]["culling_boxes"] = guesses
		said["bounds"]["warning"] = ("These box numbers include a particle "
				+ "system's visibility box, which is set for culling and is "
				+ "not where the particles are. Don't measure against them.")
	var mine: Array[RID] = _bodies(node)
	var under: Dictionary = _look(node, Vector3(box.get_center().x,
			box.position.y, box.get_center().z), Vector3.DOWN, mine)
	if not under.is_empty():
		said["below"] = under
	var closest: Dictionary = nearest(node, mine)
	if not closest.is_empty():
		said["nearest"] = closest
	var sea: Dictionary = water(scene, box)
	if not sea.is_empty():
		said["water"] = sea
	var reaches: Array[Dictionary] = areas(scene, node)
	if not reaches.is_empty():
		said["areas"] = reaches
	return said


## How far apart [param here] and [param there] are in [param scene].
func between(scene: Node, here: String, there: String) -> Dictionary:
	var one: Node3D = find(scene, here)
	var two: Node3D = find(scene, there)
	if one == null or two == null:
		return {"error": "There's nothing called '%s' here."
				% (here if one == null else there)}
	var first: AABB = bounds(one)
	var second: AABB = bounds(two)
	var apart: Vector3 = two.global_position - one.global_position
	return {
		"between": [String(scene.get_path_to(one)), String(scene.get_path_to(two))],
		"centres": snappedf(apart.length(), 0.001),
		"delta": _three(apart),
		"gap": snappedf(_gap(first, second), 0.001),
		"overlapping": first.intersects(second),
	}


## What is around [param from] in [param scene]: the nearest surface each way,
## and whether there is anything within reach at all. For a place rather than a
## thing -- how high the deck is under a spot, or whether a rope end has
## anything to be tied to.
func at_point(scene: Node, from: Vector3, ignore: Node) -> Dictionary:
	var anchor: Node3D = _somewhere(scene)
	if anchor == null:
		return {"error": "Nothing in this scene has a place in the world to measure from."}
	var said: Dictionary = {"from": _three(from)}
	# Leave the ignored thing out of the rays too: measuring just outside a crate
	# while ignoring it should not keep answering "the crate".
	var skipped: Node3D = ignore as Node3D
	var none: Array[RID] = _bodies(skipped) if skipped != null else ([] as Array[RID])
	var ways: Dictionary = {}
	var best: Dictionary = {}
	var shortest: float = INF
	for way: Vector3 in around():
		var hit: Dictionary = _look(anchor, from, way, none)
		if hit.is_empty():
			continue
		ways[_way_called(way)] = hit
		var gap: float = hit["gap"]
		if gap < shortest:
			best = hit
			shortest = gap
	said["around"] = ways
	if not best.is_empty():
		said["nearest"] = best
		said["touching"] = shortest <= TOUCHING
	# Nothing within LOOK metres any way: a loose end, hanging in the air.
	said["loose"] = best.is_empty()
	var meshes: Array[Dictionary] = nearest_visible(scene, from, ignore)
	if not meshes.is_empty():
		said["visible"] = meshes
	return said


## The visible geometry nearest to [param from], closest first, skipping
## [param ignore] and anything under it. Rays only find physics bodies, and
## most dressing -- posts, eaves, bunting, a cottage's painted trim -- carries
## no collider at all, so a ray says "nothing there" about a post you can
## plainly see. This asks the meshes instead.
##
## Several boxes can hold one point: the island's grass is one multimesh whose
## box covers everything. So ties on distance are broken by the smaller box,
## which puts the post you are asking about above the field it stands in, and
## a few candidates come back rather than one, because a box is not a shape.
func nearest_visible(scene: Node, from: Vector3, ignore: Node) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for part: Node in _descendants(scene):
		# Geometry only: a light, a decal or a reflection probe has a box and
		# no surface, and a window light's box was swallowing the cottage.
		var seen: GeometryInstance3D = part as GeometryInstance3D
		if seen == null or not seen.is_visible_in_tree():
			continue
		if ignore != null and (seen == ignore or ignore.is_ancestor_of(seen)):
			continue
		var box: AABB = seen.global_transform * seen.get_aabb()
		if box.size == Vector3.ZERO:
			continue
		var near: Vector3 = _closest_on(box, from)
		var one: Dictionary = {"node": str(scene.get_path_to(seen)),
				"gap": snappedf(near.distance_to(from), 0.001),
				"at": _three(near), "box": snappedf(box.get_volume(), 0.01)}
		if seen is GPUParticles3D:
			one["culling_box"] = true
		found.append(one)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var one: float = a["gap"]
		var two: float = b["gap"]
		if is_equal_approx(one, two):
			var first: float = a["box"]
			var second: float = b["box"]
			return first < second
		return one < two)
	return found.slice(0, CANDIDATES)


func _closest_on(box: AABB, point: Vector3) -> Vector3:
	var far: Vector3 = box.position + box.size
	return Vector3(clampf(point.x, box.position.x, far.x),
			clampf(point.y, box.position.y, far.y),
			clampf(point.z, box.position.z, far.z))


func _way_called(way: Vector3) -> String:
	if way == Vector3.DOWN:
		return "down"
	if way == Vector3.UP:
		return "up"
	if way == Vector3.LEFT:
		return "left"
	if way == Vector3.RIGHT:
		return "right"
	if way == Vector3.FORWARD:
		return "forward"
	return "back"


func _somewhere(scene: Node) -> Node3D:
	var here: Node3D = scene as Node3D
	if here != null:
		return here
	for part: Node in _descendants(scene):
		here = part as Node3D
		if here != null:
			return here
	return null


## The node at [param path] from [param scene], by path or by name.
func find(scene: Node, path: String) -> Node3D:
	if scene == null or path.is_empty():
		return null
	var found: Node = scene.get_node_or_null(NodePath(path))
	if found == null:
		found = scene.find_child(path, true, false)
	return found as Node3D


## Everything [param node] draws, as one box in world space. An empty box
## (position and size both zero) means it draws nothing itself.
func bounds(node: Node3D) -> AABB:
	var box: AABB = AABB()
	var started: bool = false
	for part: Node in _descendants(node):
		var drawn: GeometryInstance3D = part as GeometryInstance3D
		if drawn == null or not drawn.is_visible_in_tree():
			continue
		var theirs: AABB = drawn.global_transform * drawn.get_aabb()
		box = theirs if not started else box.merge(theirs)
		started = true
	if not started:
		# Nothing drawn under it. An empty box sits at the world origin, and
		# everything built on it -- what is below, the water, how far from the
		# next thing -- would then be measured from a place the node has never
		# been. Stand it where the node stands instead.
		return AABB(node.global_position, Vector3.ZERO)
	return box


## The particle systems [param node] draws with, by name. Their box is a
## visibility box the artist set for culling, not where the particles are: the
## sea spray's is 48 m across and 9 m tall. Anything measured off a node with
## one of these in it is a guess, so the answer says so rather than reading as
## a measurement.
func guessy_parts(node: Node3D) -> PackedStringArray:
	var guesses: PackedStringArray = PackedStringArray()
	for part: Node in _descendants(node):
		var puffs: GPUParticles3D = part as GPUParticles3D
		if puffs != null and puffs.is_visible_in_tree():
			guesses.append(puffs.name)
	return guesses


## The nearest surface to [param node] in any of the six directions, or
## nothing if there is none within [constant LOOK].
func nearest(node: Node3D, mine: Array[RID]) -> Dictionary:
	var from: Vector3 = bounds(node).get_center()
	if from == Vector3.ZERO:
		from = node.global_position
	var best: Dictionary = {}
	var shortest: float = INF
	for way: Vector3 in around():
		var hit: Dictionary = _look(node, from, way, mine)
		if hit.is_empty():
			continue
		var gap: float = hit["gap"]
		if gap < shortest:
			best = hit
			shortest = gap
	return best


## Where the water is, and how far [param box] clears it. The swash is the
## band the water rises and falls through: the foam lives in it, so anything
## hanging inside it is seen against moving white rather than against the sea.
func water(scene: Node, box: AABB) -> Dictionary:
	var shore: Shore = null
	for part: Node in _descendants(scene):
		shore = part as Shore
		if shore != null:
			break
	if shore == null:
		return {}
	var top: float = shore.sea_level + shore.swash_height
	return {
		"level": snappedf(shore.sea_level, 0.001),
		"swash": snappedf(shore.swash_height, 0.001),
		"foam_top": snappedf(top, 0.001),
		"clear_of_foam": snappedf(box.position.y - top, 0.001),
		"in_the_foam": box.position.y < top,
	}


## Every [Area3D] under [param node]: what a player has to reach to use it.
func areas(scene: Node, node: Node3D) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for part: Node in _descendants(node):
		var area: Area3D = part as Area3D
		if area == null:
			continue
		var box: AABB = _shape_of(area)
		var about: Dictionary = {
			"node": String(scene.get_path_to(area)),
			"centre": _three(box.get_center()),
			"size": _three(box.size),
			"bottom": snappedf(box.position.y, 0.001),
			"top": snappedf(box.position.y + box.size.y, 0.001),
			"monitoring": area.monitoring,
		}
		# An Interactable3D always has monitoring off: the player's own detector
		# does the overlapping, and the area only has to be monitorable. Reading
		# monitoring as "enabled" called every usable thing in the game
		# disabled, the rock pool and the bell tower included. Its own `enabled`
		# is the switch that decides whether it can be used at all.
		var usable: Interactable3D = area as Interactable3D
		if usable != null:
			about["enabled"] = usable.enabled
		found.append(about)
	return found


func _look(node: Node3D, from: Vector3, way: Vector3, mine: Array[RID]) -> Dictionary:
	var world: World3D = node.get_world_3d()
	if world == null:
		return {}
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from + way * LOOK)
	query.exclude = mine
	query.collide_with_areas = false
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var what: Node = hit["collider"]
	var at: Vector3 = hit["position"]
	return {
		"node": "?" if what == null else String(what.name),
		"at": _three(at),
		"gap": snappedf(from.distance_to(at), 0.001),
		"towards": _three(way),
	}


## The collision bodies of [param node], so a ray doesn't find the thing it
## was cast from.
func _bodies(node: Node3D) -> Array[RID]:
	var found: Array[RID] = []
	for part: Node in _descendants(node):
		var body: CollisionObject3D = part as CollisionObject3D
		if body != null:
			found.append(body.get_rid())
	return found


## [param node] and everything under it.
func _descendants(node: Node) -> Array[Node]:
	var all: Array[Node] = [node]
	all.append_array(node.find_children("*", "", true, false))
	return all


## Where [param area] can be reached, as a box in world space.
func _shape_of(area: Area3D) -> AABB:
	var box: AABB = AABB(area.global_position, Vector3.ZERO)
	var started: bool = false
	for part: Node in area.find_children("*", "CollisionShape3D", true, false):
		var holder: CollisionShape3D = part as CollisionShape3D
		if holder == null or holder.shape == null:
			continue
		var theirs: AABB = holder.global_transform * holder.shape.get_debug_mesh().get_aabb()
		box = theirs if not started else box.merge(theirs)
		started = true
	return box


## The shortest distance between two boxes, 0 where they overlap.
func _gap(one: AABB, two: AABB) -> float:
	var apart: Vector3 = Vector3.ZERO
	for axis: int in 3:
		var low: float = maxf(one.position[axis], two.position[axis])
		var high: float = minf(one.position[axis] + one.size[axis],
				two.position[axis] + two.size[axis])
		apart[axis] = maxf(0.0, low - high)
	return apart.length()


func _three(point: Vector3) -> Array[float]:
	return [snappedf(point.x, 0.001), snappedf(point.y, 0.001), snappedf(point.z, 0.001)]
