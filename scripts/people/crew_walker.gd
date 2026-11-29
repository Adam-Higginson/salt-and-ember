class_name CrewWalker
extends PersonWalker
## Walks its crewmate (its parent) about the ship (#157): along the ship's
## [Walkways] to a mark, turning to face the way they're going, then turning
## to face the way the mark does once there. Never popping from place to
## place. The waiting, turning and signals are [PersonWalker]'s.
##
## The walk is in the walkways' space, so the ship carries them as she sails.

var _walkways: Walkways = null


func _ready() -> void:
	super()
	for child: Node in _crewmate.get_children():
		if child is CrewStation:
			# Moved to their spot while you slept: whatever walk was under way
			# is over.
			(child as CrewStation).moved.connect(func(_spot: Node3D) -> void: stop())


## Sets off for [param target] (a mark), to stand on it facing the way its
## -Z points. Returns whether there's a way there.
func walk_to(target: Node3D) -> bool:
	var ahead: Vector3 = -target.global_basis.z
	return walk_to_point(target.global_position, ahead)


## Sets off for [param point] (in world space), to face [param facing] (a
## world direction) once there, or the way they arrived if it's zero.
## Returns whether there's a way there.
func walk_to_point(point: Vector3, facing: Vector3 = Vector3.ZERO) -> bool:
	_walkways = Walkways.find(self)
	if _walkways == null or _crewmate == null:
		return false
	var from: Vector3 = _walkways.to_local(_crewmate.global_position)
	var path: PackedVector3Array = _walkways.route(from, _walkways.to_local(point))
	if path.is_empty():
		return false
	_begin(path, facing)
	return true


## Sets off back to where they belong at this time of day: their
## [CrewStation]'s spot. Returns whether there's a way there (false with no
## station).
func walk_home() -> bool:
	for child: Node in _crewmate.get_children():
		if child is CrewStation:
			var post: Node3D = (child as CrewStation).post()
			return post != null and walk_to(post)
	return false


func _frame() -> Node3D:
	return _walkways
