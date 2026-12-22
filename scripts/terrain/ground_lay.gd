class_name GroundLay
extends Node
## Lays its parent flat on the ground when the scene starts, leaning with the
## slope under its middle, however steep: for a mat of something growing on a
## bank (#792). [GroundSnap] stands a prop on the lowest ground under it, which
## on a bank would bury the uphill half.

## How far into the ground it goes, in metres.
@export var sink: float = 0.02


func _ready() -> void:
	# Deferred, so the terrain has loaded wherever it is in the tree.
	lay.call_deferred()


## Lays the parent on the terrain now.
func lay() -> void:
	var mat: Node3D = get_parent() as Node3D
	var ground: Terrain3D = GroundSnap.terrain_in(get_tree()) if is_inside_tree() else null
	if mat == null or ground == null:
		return
	const REACH: float = 0.35
	var at: Vector3 = mat.global_position
	var across: float = GroundSnap.height_at(ground, at.x + REACH, at.z) \
			- GroundSnap.height_at(ground, at.x - REACH, at.z)
	var along: float = GroundSnap.height_at(ground, at.x, at.z + REACH) \
			- GroundSnap.height_at(ground, at.x, at.z - REACH)
	var height: float = GroundSnap.height_at(ground, at.x, at.z)
	if is_nan(across) or is_nan(along) or is_nan(height):
		return
	var up: Vector3 = Vector3(-across, 2.0 * REACH, -along).normalized()
	mat.global_basis = Basis(Quaternion(Vector3.UP, up)) * mat.global_basis
	mat.global_position = Vector3(at.x, height, at.z) - up * sink
