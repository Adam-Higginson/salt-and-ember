@tool
class_name ShotPose
extends RefCounted
## Where a shot looks from and how wide it sees, read from its node: a
## Camera3D or a Marker3D in group [constant ShotCues.GROUP]. The workspace's
## pictures, look-through and monitor all use this, so they agree with the
## game ([CameraRig]).

## The game camera's own field of view, up and down in degrees: what a Marker3D
## shot is seen through. A test holds it to player.tscn.
const GAME_FOV: float = 75.0

## Where the camera is and which way it looks.
var transform: Transform3D = Transform3D.IDENTITY
## How wide it sees, up and down, in degrees.
var fov: float = GAME_FOV


func _init(at: Transform3D = Transform3D.IDENTITY, degrees: float = GAME_FOV) -> void:
	transform = at
	fov = degrees


## The pose of [param shot] as the game shows it on a screen [param aspect]
## wide; null if it's not a shot. Scale is dropped, as a camera ignores it.
static func of(shot: Node3D, aspect: float = GameFrame.ASPECT) -> ShotPose:
	var lens: Camera3D = shot as Camera3D
	if lens != null:
		return ShotPose.new(lens.global_transform.orthonormalized(),
				CameraRig.vertical_fov(lens, aspect))
	if shot is Marker3D:
		return ShotPose.new(shot.global_transform.orthonormalized(), GAME_FOV)
	return null


## Puts [param camera] where this pose is, seeing what it sees.
func apply_to(camera: Camera3D) -> void:
	camera.global_transform = transform
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = fov
