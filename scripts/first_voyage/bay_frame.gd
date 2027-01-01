class_name BayFrame
extends RefCounted
## The woodland bay is laid out from a painting (#1154), so every place in it is said the way the
## painting is read: metres to the right of where the painter stood, and metres in front of them.
## tools/terrain/bay/bay_shape.py shapes the ground in the same terms.

const PAINTER: Vector2 = Vector2(-84.0, 60.0)
const AHEAD: Vector2 = Vector2(0.70007, 0.71407)
const RIGHT: Vector2 = Vector2(-0.71407, 0.70007)
## The turn that makes something's front (+Z) face the painter.
const FACING: float = -2.36607


## The spot [param right] and [param ahead] metres from the painter, as world x and z.
static func spot(right: float, ahead: float) -> Vector2:
	return PAINTER + RIGHT * right + AHEAD * ahead


## The same, at a height.
static func point(right: float, ahead: float, height: float) -> Vector3:
	var at: Vector2 = spot(right, ahead)
	return Vector3(at.x, height, at.y)


## A line of (right, ahead, height) as world points.
static func line(marks: Array[Vector3]) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for mark: Vector3 in marks:
		points.append(point(mark.x, mark.y, mark.z))
	return points


## A place in the world as the painter saw it: metres right, metres ahead.
static func seen(at: Vector3) -> Vector2:
	var from: Vector2 = Vector2(at.x, at.z) - PAINTER
	return Vector2(from.dot(RIGHT), from.dot(AHEAD))
