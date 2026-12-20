@tool
class_name SightViewpoint
extends Node3D
## A named place a player's eyes can be (#632): the hideout deck, the thyme
## fork, the meadow. Put it on the ground where they stand; the eye is
## [member eye_height] above. The node's name is the viewpoint's name in
## reports. It can also say what the design needs: "hidden" fails the
## sightline test when the target can be seen from here.

## How far above the node the search for the ground starts, in metres.
const SNAP_REACH: float = 1.5

## The group every viewpoint is in.
const GROUP: StringName = &"sight_viewpoints"

## Metres from the feet to the eyes.
@export var eye_height: float = 1.6
## What this viewpoint must see: "any" (just report), "visible" (the target must
## be in view) or "hidden" (it must not be).
@export_enum("any", "visible", "hidden") var expect: String = "any"
## The name of the one target this viewpoint's expectation is about. Empty: all.
@export var target_name: String = ""
## Stand on the ground under this node rather than at its own height. Only a
## surface within [constant SNAP_REACH] metres above the node or below it counts,
## so a roof overhead is never mistaken for the floor.
@export var snap_to_ground: bool = true


func _enter_tree() -> void:
	add_to_group(GROUP)


## Where the eyes are, in the world. With [member snap_to_ground] and
## [param space], the feet are put on the first surface below.
func eye(space: PhysicsDirectSpaceState3D = null) -> Vector3:
	var feet: Vector3 = global_position
	if snap_to_ground and space != null:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				feet + Vector3.UP * SNAP_REACH, feet + Vector3.DOWN * 40.0)
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			feet = hit["position"]
	return feet + Vector3.UP * eye_height
