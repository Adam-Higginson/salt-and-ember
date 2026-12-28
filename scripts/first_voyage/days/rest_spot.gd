@tool
class_name RestSpot
extends Marker3D
## Somewhere the player can let time go by: a bed to sleep in, or a place to sit and wait.
## The marker is where they are afterwards, its -Z the way they look. Move it with whatever it
## belongs to: nothing else knows where it is.

## What it's called in the timetable's notes: "The twins' hut".
@export var title: String = ""
## A bed, to sleep in till morning. Anywhere else you sit and wait.
@export var bed: bool = false
## How near they have to be, in metres.
@export var reach: float = 1.7
## Where to stand to use it, if that isn't where they are afterwards.
@export var station: Marker3D


func stands_at() -> Vector3:
	return global_position if station == null else station.global_position
