@tool
class_name SeSidePane
extends Container
## Two things side by side: its first child takes a share of the width, between a
## least and a most, and its second the rest. The first gives way, down to its
## least, when the second needs more. Only the least counts towards the
## container's own least width, so narrowing is never held back by how wide the
## first child has been.

var share: float = 0.3
## In pixels, as are [member widest] and [member gap].
var narrowest: float = 190.0
var widest: float = 330.0
var gap: float = 8.0


## The width the first child gets.
func side_width() -> float:
	var wide: float = clampf(floorf(size.x * share), narrowest, widest)
	var left: float = size.x - gap - _child(1).get_combined_minimum_size().x
	return maxf(maxf(minf(wide, left), narrowest), _child(0).get_combined_minimum_size().x)


func _get_minimum_size() -> Vector2:
	if get_child_count() < 2:
		return Vector2.ZERO
	var side: Vector2 = _child(0).get_combined_minimum_size()
	var rest: Vector2 = _child(1).get_combined_minimum_size()
	return Vector2(maxf(narrowest, side.x) + gap + rest.x, maxf(side.y, rest.y))


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() < 2:
		return
	var wide: float = side_width()
	fit_child_in_rect(_child(0), Rect2(0.0, 0.0, wide, size.y))
	fit_child_in_rect(_child(1), Rect2(wide + gap, 0.0, maxf(size.x - wide - gap, 0.0), size.y))


func _child(index: int) -> Control:
	return get_child(index) as Control
