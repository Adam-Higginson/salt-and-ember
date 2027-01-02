class_name WorkProp
extends Resource
## One thing somebody uses while a clip plays: a spoon, a crate, the bowl in front of them. When it
## is in the hand and when it lies where it was put are seconds into each clip. Made with the clips
## by [code]tools/anim/watch_things.gd[/code]; see [WorkProps].

## The model. A path, as some are in the private art.
@export var model: String = ""
## The bone it is held by. Empty for something that is never held.
@export var bone: StringName = &""
## Where it is in that bone's own space, in metres.
@export var held_at: Transform3D = Transform3D.IDENTITY
## From when until when it's in the hand, for each clip it's held in.
@export var held: Dictionary[StringName, Vector2] = {}
## Where it lies, from where they stand (their -Z ahead of them).
@export var lies_at: Transform3D = Transform3D.IDENTITY
## From when until when it lies there, for each clip.
@export var lies: Dictionary[StringName, Vector2] = {}
## How it lies when it's out of the way, for something drawn from there into its place and put back: a net in
## a heap on the floor, a letter in on the table.
@export var heap: Transform3D = Transform3D.IDENTITY
## For each clip that moves it: the second it's out of the way, and the second it's in its place. The
## second comes first when it's dropped.
@export var comes: Dictionary[StringName, Vector2] = {}
## How far it's lifted over whatever is in the way, in metres: it rises first, and only then comes across.
## None for something that slides.
@export var lifted: float = 0.0


## Whether it's in the hand [param seconds] into [param clip].
func is_held(clip: StringName, seconds: float) -> bool:
	return _is_in(held, clip, seconds)


## Whether it lies where it was put, [param seconds] into [param clip].
func is_lying(clip: StringName, seconds: float) -> bool:
	return _is_in(lies, clip, seconds)


## Where it lies, [param seconds] into [param clip], from where they stand.
func lies_now(clip: StringName, seconds: float) -> Transform3D:
	if not comes.has(clip):
		return lies_at
	var when: Vector2 = comes[clip]
	var part: float = clampf(inverse_lerp(when.x, when.y, seconds), 0.0, 1.0)
	var there: float = smoothstep(0.0, 1.0, part)
	var at: Vector3 = heap.origin.lerp(lies_at.origin, there)
	if lifted > 0.0:
		there = smoothstep(0.0, 0.55, part)
		at = heap.origin.lerp(lies_at.origin, smoothstep(0.5, 0.95, part))
		at.y = lerpf(heap.origin.y, lies_at.origin.y + lifted, there) - lifted * smoothstep(0.85, 1.0, part)
	# Column by column: a heap is flat, which a turn between the two can't be.
	return Transform3D(heap.basis.x.lerp(lies_at.basis.x, there), heap.basis.y.lerp(lies_at.basis.y, there),
			heap.basis.z.lerp(lies_at.basis.z, there), at)


func _is_in(times: Dictionary[StringName, Vector2], clip: StringName, seconds: float) -> bool:
	if not times.has(clip):
		return false
	var span: Vector2 = times[clip]
	return seconds >= span.x and seconds < span.y
