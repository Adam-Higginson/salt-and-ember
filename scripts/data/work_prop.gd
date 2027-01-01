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


## Whether it's in the hand [param seconds] into [param clip].
func is_held(clip: StringName, seconds: float) -> bool:
	return _is_in(held, clip, seconds)


## Whether it lies where it was put, [param seconds] into [param clip].
func is_lying(clip: StringName, seconds: float) -> bool:
	return _is_in(lies, clip, seconds)


func _is_in(times: Dictionary[StringName, Vector2], clip: StringName, seconds: float) -> bool:
	if not times.has(clip):
		return false
	var span: Vector2 = times[clip]
	return seconds >= span.x and seconds < span.y
