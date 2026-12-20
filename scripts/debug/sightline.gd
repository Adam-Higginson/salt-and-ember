class_name Sightline
extends RefCounted
## Whether someone standing somewhere can actually be seen from somewhere
## else, measured rather than guessed (#602).
##
## A shot is no good if its subject is behind a wall, and the eye is a poor
## judge from a still: a figure half hidden at the edge of frame reads as
## "there" to whoever placed her and as nothing to a player. The obvious
## check -- one ray to where her head would be -- is worse than no check,
## because it passes in exactly the case that looks wrong. A retaining wall
## can hide everything but her hair and still let that ray through.
##
## So this asks about a body, not a point: several heights from ankle to head,
## answering how many are clear and what stopped the first that wasn't. Three
## of four is a figure; one of four is a sliver nobody will notice.

## How big a visible mesh's box may be before it counts as the scenery the
## question is asked inside, rather than something standing in the way. The
## island's grass is one multimesh whose box covers everything, and the water
## and the ground are no better: without this, every line crosses them.
const DRESSING_BOX: float = 200.0
## How many pieces of dressing to name. A box is not a shape, so these are
## candidates for the author to look at, not a verdict.
const DRESSING_NAMED: int = 4
## Where up a body to look, as fractions of its height: ankle, waist, chest,
## head. Four is enough to tell a figure from a sliver without being slow.
const HEIGHTS: Array[float] = [0.1, 0.45, 0.75, 0.95]
## How tall a person is, in metres, when nobody says.
const TALL: float = 1.7
## How far down to look for the ground under a spot, in metres.
const DROP: float = 40.0


## How much of someone standing with their feet at [param foot] can be seen
## from [param eye]. Answers [code]{at, seen, of, blocked_by}[/code]:
## [code]seen[/code] of [code]of[/code] heights were clear, and
## [code]blocked_by[/code] names what stopped the lowest that wasn't.
static func look(space: PhysicsDirectSpaceState3D, eye: Vector3, foot: Vector3,
		tall: float = TALL, skip: Array[RID] = []) -> Dictionary:
	var seen: int = 0
	var stopper: String = ""
	for fraction: float in HEIGHTS:
		var aim: Vector3 = foot + Vector3.UP * tall * fraction
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, aim)
		query.exclude = skip
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			seen += 1
		elif stopper.is_empty():
			var blocker: Node = hit["collider"]
			stopper = blocker.name if blocker != null else "something unnamed"
	return {"at": [foot.x, foot.y, foot.z], "seen": seen, "of": HEIGHTS.size(),
			"blocked_by": stopper}


## The ground under [param over], or [param over] itself when there is none
## within [constant DROP] below it. [param found] says which happened, because
## a spot with no ground under it is not a place anyone can stand.
static func ground(space: PhysicsDirectSpaceState3D, over: Vector3,
		found: Array[bool] = [], skip: Array[RID] = []) -> Vector3:
	var from: Vector3 = Vector3(over.x, over.y + DROP * 0.5, over.z)
	var to: Vector3 = Vector3(over.x, over.y - DROP, over.z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = skip
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		found.append(false)
		return over
	found.append(true)
	var floor_at: Vector3 = hit["position"]
	return floor_at


## Every spot on a square of ground [param span] metres across, [param step]
## apart, looked at from [param eye]. The spots come back worst first, so the
## ones worth standing on are at the end, and a sweep that finds nowhere clear
## says so plainly rather than offering its least bad spot.
static func sweep(space: PhysicsDirectSpaceState3D, eye: Vector3, middle: Vector3,
		span: float, step: float, tall: float = TALL,
		skip: Array[RID] = []) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var reach: float = maxf(span, 0.0) * 0.5
	var gap: float = maxf(step, 0.1)
	var across: int = int(reach * 2.0 / gap) + 1
	for xi: int in across:
		for zi: int in across:
			var over: Vector3 = Vector3(middle.x - reach + float(xi) * gap, middle.y,
					middle.z - reach + float(zi) * gap)
			var found: Array[bool] = []
			var foot: Vector3 = ground(space, over, found, skip)
			if found.is_empty() or not found[0]:
				continue
			spots.append(look(space, eye, foot, tall, skip))
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var left: int = a["seen"]
			var right: int = b["seen"]
			return left < right)
	return spots


## The visible meshes lying across the line from [param eye] to someone
## standing at [param foot], named nearest the eye first, at most
## [constant DRESSING_NAMED] of them.
##
## Rays only find physics bodies, and most dressing carries no collider at all
## (`bunting_post.tscn` draws an opaque pole two and a half metres tall and has
## none), so "nothing hit" is not the same as "she can be seen". These are what
## a ray cannot feel. They are candidates, not a verdict: a box is not a shape,
## so a thing whose box the line crosses may still be nowhere near it. Look
## before trusting a clear answer that names dressing.
static func dressing_across(scene: Node, eye: Vector3, foot: Vector3, tall: float = TALL,
		ignore: Node = null) -> Array[String]:
	var crossing: Array[Dictionary] = []
	var head: Vector3 = foot + Vector3.UP * tall * HEIGHTS[HEIGHTS.size() - 1]
	for part: Node in _everything_under(scene):
		var seen: GeometryInstance3D = part as GeometryInstance3D
		if seen == null or not seen.is_visible_in_tree():
			continue
		if ignore != null and (seen == ignore or ignore.is_ancestor_of(seen)):
			continue
		var box: AABB = seen.global_transform * seen.get_aabb()
		if box.size == Vector3.ZERO or box.get_volume() > DRESSING_BOX:
			continue
		# Along her whole height, not one line: a post can miss her head and
		# stand in front of her waist.
		if not box.intersects_segment(eye, foot) and not box.intersects_segment(eye, head):
			continue
		crossing.append({"name": str(scene.get_path_to(seen)),
				"gap": eye.distance_to(box.get_center())})
	crossing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var near: float = a["gap"]
		var far: float = b["gap"]
		return near < far)
	var named: Array[String] = []
	for one: Dictionary in crossing.slice(0, DRESSING_NAMED):
		named.append(str(one["name"]))
	return named


## Every collision body under [param what], for a ray to pass through: the
## person being looked at is not what hides her.
static func bodies_under(what: Node) -> Array[RID]:
	var found: Array[RID] = []
	if what == null:
		return found
	for part: Node in _everything_under(what):
		var body: CollisionObject3D = part as CollisionObject3D
		if body != null:
			found.append(body.get_rid())
	var self_body: CollisionObject3D = what as CollisionObject3D
	if self_body != null:
		found.append(self_body.get_rid())
	return found


static func _everything_under(top: Node) -> Array[Node]:
	var all: Array[Node] = []
	var left: Array[Node] = [top]
	while not left.is_empty():
		var one: Node = left.pop_back()
		# Internal children too: an island piece keeps its solid body there (Unsaved.keep).
		for child: Node in one.get_children(true):
			all.append(child)
			left.append(child)
	return all
