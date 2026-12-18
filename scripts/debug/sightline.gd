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
		tall: float = TALL) -> Dictionary:
	var seen: int = 0
	var stopper: String = ""
	for fraction: float in HEIGHTS:
		var aim: Vector3 = foot + Vector3.UP * tall * fraction
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, aim)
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
		found: Array[bool] = []) -> Vector3:
	var from: Vector3 = Vector3(over.x, over.y + DROP * 0.5, over.z)
	var to: Vector3 = Vector3(over.x, over.y - DROP, over.z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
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
		span: float, step: float, tall: float = TALL) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var reach: float = maxf(span, 0.0) * 0.5
	var gap: float = maxf(step, 0.1)
	var across: int = int(reach * 2.0 / gap) + 1
	for xi: int in across:
		for zi: int in across:
			var over: Vector3 = Vector3(middle.x - reach + float(xi) * gap, middle.y,
					middle.z - reach + float(zi) * gap)
			var found: Array[bool] = []
			var foot: Vector3 = ground(space, over, found)
			if found.is_empty() or not found[0]:
				continue
			spots.append(look(space, eye, foot, tall))
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var left: int = a["seen"]
			var right: int = b["seen"]
			return left < right)
	return spots
