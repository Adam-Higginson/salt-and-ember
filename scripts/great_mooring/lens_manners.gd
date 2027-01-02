extends Node
## The lantern keeps out of the lens: small when the camera is near it, and not drawn while the
## lens is right behind it. Its light stays.

## Nearer than this the lantern fills the picture, in metres.
const DAZZLES: float = 1.35
## And from here in it makes itself smaller.
const SHY: float = 4.0

var _spirit: LanternSpirit
var _hidden: bool = false


static func of(spirit: LanternSpirit) -> Node:
	var manners: Node = (load("res://scripts/great_mooring/lens_manners.gd") as GDScript).new()
	manners.set(&"_spirit", spirit)
	# After the camera has been put where it goes.
	manners.process_priority = 100
	return manners


func _process(_delta: float) -> void:
	var lens: Camera3D = get_viewport().get_camera_3d()
	if lens == null or _spirit == null:
		return
	var face: Node3D = _spirit.get_node_or_null(^"Body") as Node3D
	if face == null:
		return
	var off: float = lens.global_position.distance_to(face.global_position)
	face.scale = Vector3.ONE * lerpf(0.5, 1.0, smoothstep(DAZZLES, SHY, off))
	var hides: bool = off < DAZZLES + (0.25 if _hidden else 0.0)
	if hides != _hidden:
		_hidden = hides
		for one: Node in face.find_children("*", "GeometryInstance3D", true, false):
			var part: GeometryInstance3D = one as GeometryInstance3D
			if hides:
				part.set_meta(&"shown_on", part.layers)
				part.layers = 0
			elif part.has_meta(&"shown_on"):
				var shown_on: int = part.get_meta(&"shown_on")
				part.layers = shown_on
