extends RefCounted
## Cuts the two rectangular openings through the stone and its separate inner lining.
## Work on a fresh surface so other houses keep the original geometry and textures.

var _points: PackedVector3Array
var _normals: PackedVector3Array
var _uv: PackedVector2Array
var _colours: PackedColorArray
var _local: PackedVector3Array
var _kept: PackedInt32Array


func fit(part: MeshInstance3D, house: Node3D, openings: Array[AABB]) -> void:
	var source: Mesh = part.mesh
	var result: ArrayMesh = ArrayMesh.new()
	var to_house: Transform3D = house.global_transform.affine_inverse() * part.global_transform
	for surface: int in source.get_surface_count():
		var data: Array = source.surface_get_arrays(surface)
		_points = data[Mesh.ARRAY_VERTEX]
		_normals = data[Mesh.ARRAY_NORMAL]
		_local = to_house * _points
		_uv = data[Mesh.ARRAY_TEX_UV] if data[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		_colours = data[Mesh.ARRAY_COLOR] if data[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for opening: AABB in openings:
			indices = _cut(indices, opening)
		var clipped: Array = []
		clipped.resize(Mesh.ARRAY_MAX)
		clipped[Mesh.ARRAY_VERTEX] = _points
		clipped[Mesh.ARRAY_NORMAL] = _normals
		clipped[Mesh.ARRAY_INDEX] = indices
		if not _uv.is_empty():
			clipped[Mesh.ARRAY_TEX_UV] = _uv
		if not _colours.is_empty():
			clipped[Mesh.ARRAY_COLOR] = _colours
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clipped)
		result.surface_set_material(surface, source.surface_get_material(surface))
	part.mesh = result


func _cut(indices: PackedInt32Array, opening: AABB) -> PackedInt32Array:
	_kept = PackedInt32Array()
	for i: int in range(0, indices.size(), 3):
		var a: int = indices[i]
		var b: int = indices[i + 1]
		var c: int = indices[i + 2]
		var bounds: AABB = AABB(_local[a], Vector3.ZERO).expand(_local[b]).expand(_local[c])
		if not bounds.intersects(opening):
			_kept.append(a)
			_kept.append(b)
			_kept.append(c)
			continue
		# Each plane peels off another strip of the original triangle. Only the
		# polygon inside every plane belongs to the hole and can be discarded.
		var face: PackedInt32Array = PackedInt32Array([a, b, c])
		for axis: int in [2, 0, 1]:
			face = _split(face, axis, opening.position[axis], 1.0)
			face = _split(face, axis, opening.end[axis], -1.0)
			if face.is_empty():
				break
	return _kept


func _split(face: PackedInt32Array, axis: int, edge: float, side: float) -> PackedInt32Array:
	if face.is_empty():
		return face
	var inside: PackedInt32Array = PackedInt32Array()
	var outside: PackedInt32Array = PackedInt32Array()
	var a: int = face[-1]
	var start: float = (_local[a][axis] - edge) * side
	for b: int in face:
		var end: float = (_local[b][axis] - edge) * side
		if start * end < 0.0:
			var cut: int = _crossing(a, b, start / (start - end))
			inside.append(cut)
			outside.append(cut)
		if end >= 0.0:
			inside.append(b)
		if end <= 0.0:
			outside.append(b)
		a = b
		start = end
	for i: int in range(2, outside.size()):
		_kept.append(outside[0])
		_kept.append(outside[i - 1])
		_kept.append(outside[i])
	return inside


func _crossing(a: int, b: int, weight: float) -> int:
	_points.append(_points[a].lerp(_points[b], weight))
	_local.append(_local[a].lerp(_local[b], weight))
	_normals.append(_normals[a].lerp(_normals[b], weight).normalized())
	if not _uv.is_empty():
		_uv.append(_uv[a].lerp(_uv[b], weight))
	if not _colours.is_empty():
		_colours.append(_colours[a].lerp(_colours[b], weight))
	return _points.size() - 1
