class_name SoundBed
extends Node3D
## The home waters' ambient sound bed (#256): waves lapping at the jetty and
## the boat's hull, an open-water swell, the wind, gulls, the chain creaking,
## the buoy's bell and faint life in the cottages. It's a set of children,
## each a [BedLoop] (a layer that's always there, louder or softer by where
## you are) or a [BedShot] (a sound now and then, if you're near enough), and
## this node is what they ask where the listener is and how hard the wind
## blows.
##
## The listener is the 3D camera (where the game's ears are) unless
## [member listener] says otherwise.

## The group the bed is in, so zones' loops can ask for its wind.
const GROUP: StringName = &"sound_bed"

## Something else to listen from, instead of the camera. Tests use it.
@export var listener: Node3D
## The boat, whose hull the waves lap ([member BedLoop.at_boat]).
@export var boat: Node3D
## Whether [member wind] is set each frame from the shared wind
## ([member WindModel.shared], #257). Turn off to set [member wind] by hand.
@export var follow_shared_wind: bool = true
## How hard the wind blows, 0 to 1. The wind layers follow it.
@export_range(0.0, 1.0) var wind: float = 0.35

## How far the whole bed is hushed, 0 to 1, for a scene with sounds of its own
## over it (the opening's [Legend]). At 1 none of it is heard.
var hush: float = 0.0


func _enter_tree() -> void:
	add_to_group(GROUP)


## Where the listener is.
func listener_position() -> Vector3:
	if is_instance_valid(listener):
		return listener.global_position
	if is_inside_tree():
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			return camera.global_position
	return global_position


func _process(_delta: float) -> void:
	if follow_shared_wind:
		wind = wind_level(WindModel.shared)


## The shared wind as 0 to 1: its push (strength with the gust in) over the
## strongest wind there is, so the usual breeze is about a third and a gale
## is full.
static func wind_level(model: WindModel) -> float:
	return clampf(model.push() / WindModel.MAX_STRENGTH, 0.0, 1.0)
