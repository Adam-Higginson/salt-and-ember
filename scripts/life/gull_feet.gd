extends RefCounted
## Fit the webbing to the painted contact surface, including the buoy's curved rim.
## The gameplay collider can be much simpler than the visible roof or pile cap.

const RECHECK_ANGLE: float = 0.035
const REACH: float = 0.045

var _skeleton: Skeleton3D
var _bones: Array[int] = []
var _original: PackedVector3Array
var _sole: PackedVector3Array
var _spot: GullPerch
var _heading: Vector3 = Vector3.ZERO
var _lift: Vector2 = Vector2.ZERO


## Read just the bottom of the feet from the rig's standing bind pose.
func bind(skeleton: Skeleton3D, bird: MeshInstance3D) -> bool:
	_skeleton = skeleton
	# Rigify exported the foot and shin as independent roots on each side.
	for part: String in ["DEF-Leg.R", "DEF-Leg.L", "DEF-Foot.R", "DEF-Foot.L"]:
		var index: int = skeleton.find_bone(part)
		if index < 0 or skeleton.get_bone_parent(index) != -1:
			return false
		_bones.append(index)
	if not bird.mesh or bird.mesh.get_surface_count() == 0:
		return false
	var vertices: PackedVector3Array = bird.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	# One low point per centimetre of webbing keeps wind turns inexpensive.
	var lowest: Dictionary[Vector2i, Vector3] = {}
	for v: Vector3 in vertices:
		if v.y >= 0.019:
			continue
		var cell: Vector2i = Vector2i((Vector2(v.x, v.z) * 100.0).floor())
		if not lowest.has(cell) or v.y < lowest[cell].y:
			lowest[cell] = v
	_sole = PackedVector3Array(lowest.values())
	return not _sole.is_empty()


## Build the collision copy of what [param spot] sits on now, while the island
## loads (#676). Making one reads the art back from the graphics card, which
## took 35 to 60 ms the first time a gull settled; Godot keeps it after that.
func prepare(spot: GullPerch) -> void:
	if spot == null or not is_instance_valid(spot.anchor) or not spot.anchor.is_inside_tree():
		return
	for mesh: MeshInstance3D in _surfaces_under(spot):
		mesh.mesh.generate_triangle_mesh()


## Remove the last correction before advancing the clips, including during blends.
func release() -> void:
	for i: int in _original.size():
		_skeleton.set_bone_pose_position(_bones[i], _original[i])
	_original.clear()


## Raise the shin and foot together on each side of the bird.
func plant(spot: GullPerch, facing: Basis, weight: float) -> void:
	if weight <= 0.0 or spot == null or not is_instance_valid(spot.anchor) \
			or not spot.anchor.is_inside_tree():
		return
	var heading: Vector3 = spot.anchor.global_basis.inverse() * facing.z
	if spot != _spot or _heading.distance_to(heading) > RECHECK_ANGLE:
		_spot = spot
		_heading = heading
		_lift = _contact(spot, facing)
	for i: int in _bones.size():
		var bone: int = _bones[i]
		var start: Vector3 = _skeleton.get_bone_pose_position(bone)
		_original.append(start)
		_skeleton.set_bone_pose_position(bone, start + Vector3.UP * _lift[i % 2] * weight)


func _contact(spot: GullPerch, facing: Basis) -> Vector2:
	var centre: Vector3 = spot.point() + HomeGulls.REST_OFFSET
	var heights: Vector2 = Vector2(-INF, -INF)
	for mesh: MeshInstance3D in _surfaces_under(spot):
		var world: Transform3D = mesh.global_transform
		var surface: TriangleMesh = mesh.mesh.generate_triangle_mesh()
		if surface == null:
			continue
		var local: Transform3D = world.affine_inverse()
		# A centimetre segment becomes too short for the triangle test on scaled art.
		var down: Vector3 = (local.basis * Vector3.DOWN).normalized()
		for v: Vector3 in _sole:
			var toe: Vector3 = centre + facing * v
			var start: Vector3 = local * (toe + Vector3.UP * REACH)
			var hit: Dictionary = surface.intersect_ray(start, down)
			if not hit.is_empty():
				var point: Vector3 = hit["position"]
				var side: int = 0 if v.x < 0.0 else 1
				var height: float = (world * point).y - toe.y
				if absf(height) <= REACH:
					heights[side] = maxf(heights[side], height)
	for side: int in 2:
		if not is_finite(heights[side]):
			heights[side] = 0.0
	return heights


## The visible art round [param spot]'s point that the feet could rest on.
func _surfaces_under(spot: GullPerch) -> Array[MeshInstance3D]:
	var centre: Vector3 = spot.point() + HomeGulls.REST_OFFSET
	var found: Array[MeshInstance3D] = []
	for node: Node in spot.anchor.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if not mesh.mesh or not mesh.is_visible_in_tree():
			continue
		if (mesh.global_transform * mesh.get_aabb()).grow(0.11).has_point(centre):
			found.append(mesh)
	return found
