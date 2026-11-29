class_name CaptureView
extends RefCounted
## One camera angle for the capture tool: a name, where the camera sits and
## looks, and its field of view.

const DEFAULT_FOV: float = 60.0
const DEFAULT_FAR: float = 2000.0

## The name the PNG and the sheet row carry.
var view_name: String = ""
## Where the camera is, used when there is no [member node].
var transform: Transform3D = Transform3D.IDENTITY
## The vertical field of view in degrees.
var fov: float = DEFAULT_FOV
var near: float = 0.05
var far: float = DEFAULT_FAR
## When true the scene's own camera is used as it is.
var use_scene_camera: bool = false
## The Camera3D or Marker3D this view follows, if it came from the scene. Its
## transform is read when the shot is taken, so a marker that moves is caught
## where it is then.
var node: Node3D = null


## Returns the camera's transform in the world.
func world_transform() -> Transform3D:
	if node != null and is_instance_valid(node) and node.is_inside_tree():
		return node.global_transform
	return transform
