@tool
class_name GameFrame
extends RefCounted
## The game's 16:9 picture inside a view of another shape: where it goes, and
## how wide the view must see for that frame to hold exactly what the game will
## show. Used to frame a shot while looking through it in the editor.

## The game's shape, width over height (480 by 270, project.godot).
const ASPECT: float = 16.0 / 9.0


## The largest [param aspect] rectangle centred in a view [param view] big.
## Empty if the view has no size.
static func rect_in(view: Vector2, aspect: float = ASPECT) -> Rect2:
	if view.x <= 0.0 or view.y <= 0.0 or aspect <= 0.0:
		return Rect2()
	var size: Vector2 = view
	if view.x / view.y > aspect:
		size.x = view.y * aspect
	else:
		size.y = view.x / aspect
	return Rect2((view - size) / 2.0, size)


## The other way round from [method view_fov]: how wide, up and down in
## degrees, what's inside the frame is when a view [param view] big sees
## [param seen_fov]. A shot made from the view gets this, so it holds what the
## frame held.
static func fov_in_frame(seen_fov: float, view: Vector2, aspect: float = ASPECT) -> float:
	var frame: Rect2 = rect_in(view, aspect)
	if view.y <= 0.0 or frame.size.y <= 0.0:
		return seen_fov
	var half: float = tan(deg_to_rad(seen_fov) / 2.0) * frame.size.y / view.y
	return rad_to_deg(2.0 * atan(half))


## The field of view, up and down in degrees, a view [param view] big needs for
## its [method rect_in] frame to show what a game camera with [param frame_fov]
## does. For a camera that keeps its height. A view that is already wider than
## the frame keeps the game's own; a narrower one has to see more up and down.
static func view_fov(frame_fov: float, view: Vector2, aspect: float = ASPECT) -> float:
	var frame: Rect2 = rect_in(view, aspect)
	if frame.size.y <= 0.0:
		return frame_fov
	var half: float = tan(deg_to_rad(frame_fov) / 2.0) * view.y / frame.size.y
	return rad_to_deg(2.0 * atan(half))
