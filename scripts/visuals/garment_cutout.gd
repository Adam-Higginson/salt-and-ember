class_name GarmentCutout
## Lifts a piece of clothing off a whole character model, to photograph on its
## own (#546): the kids' everyday shirt is part of their model, not a layer.
## It keeps the triangles that move mostly with the bones named, as they are in
## the model's rest pose.

## The bones a short-sleeved shirt hangs from.
const SHIRT_BONES: PackedStringArray = [
	"Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder", "LeftUpperArm",
	"RightUpperArm",
]


## A new node holding only those triangles of [param model]'s skinned meshes,
## empty if it has none. [param model] is left as it was.
static func cut(model: Node3D, bones: PackedStringArray) -> Node3D:
	var garment: Node3D = Node3D.new()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var source: MeshInstance3D = node as MeshInstance3D
		var skeleton: Skeleton3D = source.get_node_or_null(source.skeleton) as Skeleton3D
		if source.skin == null or skeleton == null or not source.mesh is ArrayMesh:
			continue
		var wanted: Dictionary[int, bool] = _binds(source.skin, skeleton, bones)
		var mesh: ArrayMesh = ArrayMesh.new()
		for surface: int in source.mesh.get_surface_count():
			var arrays: Array = _kept(source.mesh.surface_get_arrays(surface), wanted)
			if arrays.is_empty():
				continue
			# Laid out corner by corner, so the vertices left out don't stretch
			# the box the picture is framed by.
			var tool: SurfaceTool = SurfaceTool.new()
			tool.create_from_arrays(arrays)
			tool.deindex()
			tool.commit(mesh)
			mesh.surface_set_material(
					mesh.get_surface_count() - 1, source.get_active_material(surface))
		if mesh.get_surface_count() > 0:
			var piece: MeshInstance3D = MeshInstance3D.new()
			piece.mesh = mesh
			garment.add_child(piece)
	return garment


# Which of the skin's binds belong to one of the bones wanted.
static func _binds(
		skin: Skin, skeleton: Skeleton3D, bones: PackedStringArray
) -> Dictionary[int, bool]:
	var wanted: Dictionary[int, bool] = {}
	for bind: int in skin.get_bind_count():
		var bone: int = skin.get_bind_bone(bind)
		var called: String = String(skin.get_bind_name(bind))
		if bone >= 0:
			called = skeleton.get_bone_name(bone)
		if called in bones:
			wanted[bind] = true
	return wanted


# The surface's arrays with only the triangles whose three corners each move
# most with a wanted bone, or nothing if there are none. The bones and weights
# are dropped: the piece is shown as it stands.
static func _kept(arrays: Array, wanted: Dictionary[int, bool]) -> Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_INDEX] == null:
		return []
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per_vertex: int = int(bones.size() / float(vertices.size()))
	var inside: PackedByteArray = PackedByteArray()
	inside.resize(vertices.size())
	for vertex: int in vertices.size():
		var strongest: int = vertex * per_vertex
		for i: int in range(vertex * per_vertex, (vertex + 1) * per_vertex):
			if weights[i] > weights[strongest]:
				strongest = i
		inside[vertex] = 1 if wanted.has(bones[strongest]) else 0
	var kept: PackedInt32Array = PackedInt32Array()
	for corner: int in range(0, indices.size(), 3):
		if inside[indices[corner]] and inside[indices[corner + 1]] and inside[indices[corner + 2]]:
			kept.append_array(indices.slice(corner, corner + 3))
	if kept.is_empty():
		return []
	var out: Array = arrays.duplicate()
	out[Mesh.ARRAY_INDEX] = kept
	out[Mesh.ARRAY_BONES] = null
	out[Mesh.ARRAY_WEIGHTS] = null
	return out
