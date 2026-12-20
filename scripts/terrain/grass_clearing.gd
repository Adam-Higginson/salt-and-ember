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


func _ready() -> void:
	add_to_group(GrassPath.GROUP)
	set_notify_transform(true)
	_changed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_changed()


## How much grass is kept off at the world point ([param at].x, [param at].y):
## 1 inside the footprint, easing to 0 over [member margin] outside it.
func weight_at(at: Vector2) -> float:
	var local: Vector3 = (global_transform if is_inside_tree() else transform).affine_inverse() \
			* Vector3(at.x, 0.0, at.y)
	var flat: Vector2 = Vector2(local.x, local.z)
	var outside: float = _outside_distance(flat)
	if outside <= 0.0:
		return 1.0
	return 1.0 - smoothstep(0.0, maxf(margin, 0.001), outside)


# How far [param flat] (local) is outside the footprint, 0 inside.
func _outside_distance(flat: Vector2) -> float:
	if outline.size() >= 3:
		if Geometry2D.is_point_in_polygon(flat, outline):
			return 0.0
		var best: float = INF
		for i: int in outline.size():
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i + 1) % outline.size()]
			best = minf(best, flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, a, b)))
		return best
	var over: Vector2 = flat.abs() - half_extents
	return Vector2(maxf(over.x, 0.0), maxf(over.y, 0.0)).length()


func _changed() -> void:
	GrassPath.regrow(self)
