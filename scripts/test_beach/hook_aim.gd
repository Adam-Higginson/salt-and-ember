class_name HookAim
extends RefCounted
## Finds what the hook would catch on (#873), near the middle of the view. It
## bites into anything tagged as wood, rope or iron (the same [code]step_surface[/code]
## tag that footsteps use), so there are no special targets to place.

const BITES: Array[StringName] = [&"wood", &"rope", &"iron"]
const NEAREST: float = 2.5
const SOLID: int = 1 | IslandPiece.SOLID_LAYER
## How far off the middle of the view it looks, in degrees. The camera can't look
## up far, so it looks a good way above.
const ACROSS: float = 12.0
const BELOW: float = -10.0
const ABOVE: float = 38.0
const STEP: float = 3.0
## Slightly above the middle is what people mean, and up and down matters less.
const MEANT: float = 6.0
const UPRIGHT: float = 0.55
## A line is thin and hard to look straight at, so it wins a close call.
const LINES_FIRST: float = 0.6
## How far below a top edge it can bite and still get you up there, in metres.
const CLIMB: float = 3.2
const HEAD: float = 1.3
## How far up a mast from where you look it bites, in metres, so you fly high.
const RAISE: float = 3.0
## How wide a top must be to stand on, from its middle, in metres.
const FOOTING: float = 0.35
const STANDING: float = 0.7

var reach: float = 20.0

var _player: Player3D = null
var _space: PhysicsDirectSpaceState3D = null


func _init(player: Player3D) -> void:
	_player = player


## Whether the hook holds in [param body].
static func bites(body: Object) -> bool:
	var node: Node = body as Node
	while node != null:
		if node.has_meta(&"step_surface"):
			return StringName(str(node.get_meta(&"step_surface"))) in BITES
		node = node.get_parent()
	return false


## The best thing to fire at as seen from [param eye], or null.
func find(eye: Transform3D) -> HookCatch:
	_space = _player.get_world_3d().direct_space_state
	var best: HookCatch = null
	var least: float = INF
	for food: HookCatch in _foods():
		var off: float = _off(eye, food.point, 0.0) * 0.8
		if off < 7.0 and off < least and _is_clear(food.point):
			least = off
			best = food
	for spot: HookCatch in _line_spots():
		var off: float = _off(eye, spot.point, MEANT) * LINES_FIRST
		if off < 9.0 and off < least and _is_clear(spot.point):
			least = off
			best = spot
	var start: float = eye.origin.distance_to(_hand()) - 0.5
	var bite: Dictionary = {}
	var up: float = BELOW
	while up <= ABOVE:
		var across: float = -ACROSS
		while across <= ACROSS:
			var off: float = Vector2(across, (up - MEANT) * UPRIGHT).length()
			if off < least:
				var way: Vector3 = eye.basis * Vector3.FORWARD.rotated(Vector3.RIGHT,
						deg_to_rad(up)).rotated(Vector3.UP, deg_to_rad(across))
				var hit: Dictionary = _ray(eye.origin + way * start,
						eye.origin + way * (start + reach + 3.0))
				if not hit.is_empty() and _holds(hit):
					least = off
					bite = hit
			across += STEP
		up += STEP
	return best if bite.is_empty() else _plan(bite)


func _holds(hit: Dictionary) -> bool:
	var point: Vector3 = hit["position"]
	var body: Object = hit["collider"]
	return bites(body) and _is_in_reach(point) and _is_clear(point)


func _is_in_reach(point: Vector3) -> bool:
	var far: float = _hand().distance_to(point)
	return far >= NEAREST and far <= reach


# What catching there does to you.
func _plan(hit: Dictionary) -> HookCatch:
	var caught: HookCatch = HookCatch.new()
	caught.point = hit["position"]
	var face: Vector3 = hit["normal"]
	if face.y > STANDING and _has_room(caught.point):
		caught.kind = HookCatch.Kind.LAND
		caught.goal = caught.point
		return caught
	var out: Vector3 = face.slide(Vector3.UP).normalized()
	if out.is_zero_approx():
		out = (_player.global_position - caught.point).slide(Vector3.UP).normalized()
	var above: Vector3 = caught.point - out * 0.5
	var top: Dictionary = _ray(above + Vector3.UP * CLIMB, above + Vector3.DOWN * 0.2)
	if not top.is_empty():
		var level: Vector3 = top["normal"]
		var stand: Vector3 = top["position"]
		if level.y > STANDING and _has_room(stand):
			caught.kind = HookCatch.Kind.LAND
			caught.goal = stand
			return caught
	var side: Vector3 = out.cross(Vector3.UP)
	var lean: Vector3 = _player.global_position - caught.point + _player.velocity * 0.3
	if lean.dot(side) < 0.0:
		side = -side
	for way: Vector3 in [side, -side]:
		var past: Vector3 = caught.point + way * 0.95 + out * 0.4
		if _ray(past, past - out * 2.5).is_empty():
			caught.kind = HookCatch.Kind.FLING
			caught.point = _further_up(caught.point, out)
			caught.goal = caught.point + way * 0.8 + out * 0.2 + Vector3.DOWN * HEAD
			return caught
	caught.goal = caught.point + out * 0.6 + Vector3.DOWN * HEAD
	return caught


# The highest place above [param point] it would also hold.
func _further_up(point: Vector3, out: Vector3) -> Vector3:
	var up: float = RAISE
	while up > 0.0:
		var from: Vector3 = point + out * 0.5 + Vector3.UP * up
		var hit: Dictionary = _ray(from, from - out * 0.9)
		if not hit.is_empty() and _holds(hit):
			return hit["position"]
		up -= 0.5
	return point


func _foods() -> Array[HookCatch]:
	var found: Array[HookCatch] = []
	if _player.toolbar.is_full():
		return found
	for node: Node in _player.get_tree().get_nodes_in_group(Smell.GROUP):
		var smell: Smell = node as Smell
		if smell == null or not smell.lying:
			continue
		var caught: HookCatch = HookCatch.new()
		caught.kind = HookCatch.Kind.FETCH
		caught.food = smell
		caught.point = smell.global_position + Vector3.UP * 0.15
		if _is_in_reach(caught.point):
			found.append(caught)
	return found


func _line_spots() -> Array[HookCatch]:
	var found: Array[HookCatch] = []
	for node: Node in _player.get_tree().get_nodes_in_group(HookLine.GROUP):
		var line: HookLine = node as HookLine
		if line == null or not line.can_join():
			continue
		for i: int in 41:
			var along: float = i / 40.0 * HookLine.LAST_JOIN
			var caught: HookCatch = HookCatch.new()
			caught.kind = HookCatch.Kind.LINE
			caught.line = line
			caught.along = along
			caught.point = line.point(along)
			caught.goal = caught.point + Vector3.DOWN * HookLine.HANG
			if _is_in_reach(caught.point):
				found.append(caught)
	return found


# How far from what they mean, in degrees.
func _off(eye: Transform3D, point: Vector3, meant: float) -> float:
	var seen: Vector3 = eye.affine_inverse() * point
	if seen.z >= -0.5:
		return INF
	var across: float = rad_to_deg(atan2(seen.x, -seen.z))
	var up: float = rad_to_deg(atan2(seen.y, -seen.z))
	if absf(across) > ACROSS or up < -30.0 or up > ABOVE:
		return INF
	return Vector2(across, (up - meant) * UPRIGHT).length()


func _is_clear(point: Vector3) -> bool:
	var from: Vector3 = _hand()
	return _ray(from, point.move_toward(from, 0.2)).is_empty()


# Whether somebody could stand there: a treetop or a post is no place to land.
func _has_room(at: Vector3) -> bool:
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var foot: Vector3 = at + way * FOOTING
		if _ray(foot + Vector3.UP * 0.5, foot + Vector3.DOWN * 0.5).is_empty():
			return false
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.6
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	query.collision_mask = SOLID
	query.exclude = [_player.get_rid()]
	return _space.intersect_shape(query, 1).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, SOLID,
			[_player.get_rid()]))


func _hand() -> Vector3:
	return _player.global_position + Vector3.UP * HEAD
