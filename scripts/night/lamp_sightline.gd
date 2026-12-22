extends RefCounted
## Keep the physical post visible to the player. When the camera swings
## close behind it, let the fight show through the wood and iron.

var _post: Node3D
var _original: Dictionary[GeometryInstance3D, float] = {}


func _init(post: Node3D) -> void:
	_post = post


func adjust(eye: Vector3, player: Vector3) -> void:
	if not is_instance_valid(_post):
		restore()
		return
	var at: Vector3 = _post.global_position
	# Use the footprint so terrain height and the hanging lamp cannot
	# disguise a collision by the player's feet.
	var toward: Vector3 = (eye - player).slide(Vector3.UP)
	var offset: Vector3 = (at - player).slide(Vector3.UP)
	var between: bool = offset.dot(toward) > 0.
	var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(
			offset, Vector3.ZERO, toward)
	var gap: float = nearest.distance_to(offset)
	if not between or offset.length() < 1.55 or gap > 1.58:
		restore()
	elif _original.is_empty() and offset.length() > 1.75 and gap < 1.32:
		for child: Node in _post.find_children("*", "GeometryInstance3D", true, false):
			var mesh: GeometryInstance3D = child as GeometryInstance3D
			if mesh.is_visible_in_tree():
				_original[mesh] = mesh.transparency
				mesh.transparency = maxf(.69, mesh.transparency)


func restore() -> void:
	for mesh: GeometryInstance3D in _original:
		if is_instance_valid(mesh):
			mesh.transparency = _original[mesh]
	_original.clear()
