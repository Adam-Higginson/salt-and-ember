class_name GroundDetail
extends Node
## Keeps the ground at its finest round the camera you're looking through
## (#792). Left alone, a [Terrain3D] follows the first camera it finds for
## good: a film camera by the jetty, so the rest of the island was drawn
## coarse, over your boots and anything growing low.

@onready var _ground: Terrain3D = get_parent() as Terrain3D


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _ground != null and camera != null and _ground.get_camera() != camera:
		_ground.set_camera(camera)
