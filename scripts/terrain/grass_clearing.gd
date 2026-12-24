@tool
class_name GrassClearing
extends Node3D
## A footprint the grass keeps off (#643), like the hideout's deck: a box
## ([member half_extents], turned and placed like the node) or, if
## [member outline] has three or more points, that polygon (in this node's
## space, x and z). No near grass ([IslandGrass]) grows inside it, and it fades
## back in over [member margin] metres outside.

## Half the box's width and depth, in metres, used when there is no outline.
@export var half_extents: Vector2 = Vector2(2.0, 2.0):
	set(value):
		half_extents = value
		_changed()
## A polygon instead of the box, in this node's space (x, z).
@export var outline: PackedVector2Array = PackedVector2Array():
	set(value):
		outline = value
		_changed()
## How far outside the footprint the grass takes to grow back, in metres.
@export_range(0.0, 3.0, 0.05, "or_greater") var margin: float = 0.3:
	set(value):
		margin = value
		_changed()


## The footprint as it lies on the ground, copied out of the node, so the grass can
## ask it from a background thread.
class Footprint extends RefCounted:
	## The corners, in world x and z.
	var ground: PackedVector2Array = PackedVector2Array()
	var margin: float = 0.0


	## See [method GrassClearing.weight_at].
	func weight_at(at: Vector2) -> float:
		if ground.size() < 3:
			return 0.0
		if Geometry2D.is_point_in_polygon(at, ground):
			return 1.0
		var best: float = INF
		for i: int in ground.size():
			var a: Vector2 = ground[i]
			var b: Vector2 = ground[(i + 1) % ground.size()]
			best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)))
		return 1.0 - smoothstep(0.0, maxf(margin, 0.001), best)


	## See [method GrassClearing.reaches].
	func reaches(rect: Rect2) -> bool:
		return ground.size() >= 3 and bounds().intersects(rect, true)


	## The rectangle outside which [method weight_at] is always 0. Empty with no ground.
	func bounds() -> Rect2:
		if ground.size() < 3:
			return Rect2()
		var around: Rect2 = Rect2(ground[0], Vector2.ZERO)
		for corner: Vector2 in ground:
			around = around.expand(corner)
		return around.grow(maxf(margin, 0.001))


func _ready() -> void:
	add_to_group(GrassPath.GROUP)
	set_notify_transform(true)
	_changed()


func _exit_tree() -> void:
	# Taken out: the grass forgets it and grows again.
	GrassPath.regrow(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_changed()


## How much grass is kept off at the world point ([param at].x, [param at].y):
## 1 inside the footprint, easing to 0 over [member margin] outside it. The
## footprint is this node's box or outline carried into the world and flattened
## onto the ground (x, z), so a raised or tilted clearing still covers the
## ground under it.
func weight_at(at: Vector2) -> float:
	return copied().weight_at(at)


## Whether the clearing keeps grass off anywhere in [param rect] (world x,
## z): false only when all of it is beyond the footprint and its margin, so
## [method weight_at] there is 0 (#669).
func reaches(rect: Rect2) -> bool:
	return copied().reaches(rect)


## The footprint as it lies now, copied out of the node.
func copied() -> Footprint:
	var made: Footprint = Footprint.new()
	made.ground = footprint()
	made.margin = margin
	return made


## The footprint's corners on the ground, in world x and z.
func footprint() -> PackedVector2Array:
	var local: PackedVector2Array = outline
	if local.size() < 3:
		local = PackedVector2Array([Vector2(-half_extents.x, -half_extents.y),
				Vector2(half_extents.x, -half_extents.y), Vector2(half_extents.x, half_extents.y),
				Vector2(-half_extents.x, half_extents.y)])
	var here: Transform3D = global_transform if is_inside_tree() else transform
	var ground: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in local:
		var world: Vector3 = here * Vector3(corner.x, 0.0, corner.y)
		ground.append(Vector2(world.x, world.z))
	return ground


func _changed() -> void:
	GrassPath.regrow(self)
