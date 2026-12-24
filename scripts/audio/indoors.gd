class_name Indoors
extends RefCounted
## What a sound from outside is like from inside a house: quieter, as through the
## walls. A house is any room with a [MapInterior]; one built out of sight is still
## close enough to hear the harbour bells from, so they would ring as loud as on
## the doorstep. A sound made in the same room is left alone.
##
## Each sound glides between the two, so nothing is cut off at the door.

## How much of an outdoor sound the walls take off, in decibels.
const WALLS_DB: float = -12.0
## Seconds to go all the way from outdoors to indoors, or back.
const GLIDE_SECONDS: float = 0.8


## Whether the listener, at the camera, is in a room that [param source] isn't.
static func shut_out(source: Node3D) -> bool:
	if not source.is_inside_tree():
		return false
	var camera: Camera3D = source.get_viewport().get_camera_3d()
	if camera == null:
		return false
	var room: MapInterior = MapInterior.room_at(source.get_tree(), camera.global_position)
	return room != null and not room.holds(source.global_position)


## [param walls] (0 outdoors, 1 behind the walls) a [param delta] later for
## [param source]. A negative one hasn't been anywhere yet, so it starts where it is.
static func glide(walls: float, source: Node3D, delta: float) -> float:
	var target: float = 1.0 if shut_out(source) else 0.0
	return target if walls < 0.0 else move_toward(walls, target, delta / GLIDE_SECONDS)
