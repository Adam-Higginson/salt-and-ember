class_name Treads
extends Node
## Leaves somebody's prints in soft ground as they go (#1210). Everyone and everything that
## walks has one: [CharacterModel] gives people theirs, and [method Traces.give] gives a
## creature its own. A person's are read off their own feet; a creature's come every
## [member stride] metres. The player's are pressed by GroundContact, which already knows each
## step, landing and skid.

const Surface = preload("res://scripts/player/step_surface.gd")
## Nobody sees prints made further off than this, in metres.
const NEAR: float = 40.0
## The slowest movement that makes a step, and the fastest that isn't being put somewhere
## else, in metres a second.
const SLOWEST: float = 0.12
const FASTEST: float = 14.0

## Whose steps.
var body: Node3D
## The person, if it's a person: their feet say when.
var person: CharacterModel
## What a creature's foot leaves, and how far it goes between steps, in metres. How big the
## foot is, and how far from the middle, is measured off its model ([FootSize]).
var shape: GroundPrints.Shape = GroundPrints.Shape.PAW
var stride: float = 0.3
## How hard it presses: 1 is a person walking.
var weight: float = 1.0

var _measured: bool = false
var _its_foot: Rect2 = Rect2()
var _last: Vector3 = Vector3.INF
var _gone: float = 0.0
var _side: int = 0


func _physics_process(delta: float) -> void:
	if body == null or not body.is_inside_tree():
		return
	# Now, as it stands, not in the middle of its first step.
	if person == null and not _measured:
		_measured = true
		_foot()
	var at: Vector3 = body.global_position
	var moved: Vector3 = (at - _last).slide(Vector3.UP) if _last.is_finite() else Vector3.ZERO
	_last = at
	var pace: float = moved.length() / delta
	if pace < SLOWEST or pace > FASTEST or not body.is_visible_in_tree() or not _is_near(at):
		_gone = 0.0
		if person != null:
			_side = 0
		return
	if person != null:
		_follow_feet(pace)
		return
	_gone += moved.length()
	if _gone >= stride:
		_gone = 0.0
		_side = -1 if _side > 0 else 1
		var right: Vector3 = moved.normalized().cross(Vector3.UP)
		# A crab's legs point the way it faces, not the way it scuttles.
		var faces: Vector3 = body.global_basis.z if shape == GroundPrints.Shape.PRICKS else moved
		var foot: Rect2 = _foot()
		leave(at + right * _apart(foot) * _side, faces, foot.size, weight, _side > 0)


## Presses one print at [param at], pointing [param way], if the ground there takes them.
func leave(at: Vector3, way: Vector3, big: Vector2, depth: float, right_foot: bool,
		as_shape: int = -1) -> void:
	if big.x <= 0.0 or big.y <= 0.0:
		return
	var floor_here: Dictionary = _floor_at(at)
	if floor_here.is_empty():
		return
	var made: GroundPrints.Shape = shape if as_shape < 0 else as_shape as GroundPrints.Shape
	var on: Vector3 = floor_here["position"]
	var normal: Vector3 = floor_here["normal"]
	GroundPrints.in_world(body).press(made, on, normal, way, big, depth, right_foot,
			person == null)


## A creature setting both its feet down at once, pointing [param way].
func stand(way: Vector3) -> void:
	var right: Vector3 = way.slide(Vector3.UP).normalized().cross(Vector3.UP)
	var foot: Rect2 = _foot()
	for side: int in [-1, 1]:
		leave(body.global_position + right * _apart(foot) * side, way, foot.size, weight, side > 0)


# One of its feet as big as it is in the world: its model may be smaller or larger than life.
func _foot() -> Rect2:
	if not _its_foot.has_area():
		_its_foot = FootSize.foot_of(body, shape)
	var scaled: Vector3 = body.global_basis.get_scale()
	var by: Vector2 = Vector2(scaled.x, scaled.z)
	return Rect2(_its_foot.position * by, _its_foot.size * by)


func _apart(foot: Rect2) -> float:
	return 0.0 if shape in FootSize.ALL_AT_ONCE else absf(foot.get_center().x)


## A person's foot coming down: [param speed] is how fast they're going.
func step(left: bool, speed: float, depth: float = 1.0) -> void:
	var foot: Transform3D = person.sole_at(left)
	if foot.basis.z.is_zero_approx():
		return
	var reach: float = foot.basis.z.length()
	var sole: Rect2 = person.sole_size(left)
	var middle: Vector2 = sole.get_center()
	var at: Vector3 = foot.origin + foot.basis.z * middle.y \
			+ foot.basis.z.cross(Vector3.UP) * middle.x
	# A run pushes off harder.
	leave(at, foot.basis.z, sole.size * reach,
			depth * lerpf(0.85, 1.1, smoothstep(2.0, 5.5, speed)), not left,
			GroundPrints.Shape.SOLE)


## Both feet coming down at once, from a height: [param hard] is 0 to 1.
func land(hard: float) -> void:
	for left: bool in [true, false]:
		step(left, 0.0, lerpf(1.1, 1.5, hard))


## Stopping hard, going [param way].
func skid(way: Vector3) -> void:
	for left: bool in [true, false]:
		var foot: Transform3D = person.sole_at(left)
		# As wide as the shoe, and dragged.
		var sole: Vector2 = person.sole_size(left).size * foot.basis.z.length()
		leave(foot.origin, way, sole * Vector2(1.0, 1.6), 1.15, not left,
				GroundPrints.Shape.SCRAPE)


func _follow_feet(pace: float) -> void:
	if person.player != null or person.skeleton == null:
		return
	var gap: float = person.sole_at(true).origin.y - person.sole_at(false).origin.y
	var side: int = Footfalls.weight_on(_side, gap)
	if side != _side and _side != 0:
		step(side < 0, pace)
	_side = side


func _is_near(at: Vector3) -> bool:
	var camera: Camera3D = body.get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_squared_to(at) < NEAR * NEAR


# The ground under [param at] and how it leans, or nothing if it takes no prints.
func _floor_at(at: Vector3) -> Dictionary:
	var skip: Array[RID] = []
	var solid: Node = body
	for up: int in 4:
		if solid is CollisionObject3D:
			skip.append((solid as CollisionObject3D).get_rid())
		solid = solid.get_parent() if solid != null else null
	if not GroundPrints.takes(Surface.under(body, at, skip)):
		return {}
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.35, at + Vector3.DOWN * 0.5, Surface.FLOORS, skip)
	return body.get_world_3d().direct_space_state.intersect_ray(ray)
