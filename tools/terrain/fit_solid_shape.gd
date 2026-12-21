extends SceneTree
## Works out an [IslandPiece]'s [member IslandPiece.solid_shape] from its model
## (#723): the outline of the model at six heights, each outline trimmed to a
## few points (trimming a convex outline only ever shrinks it) and drawn in a
## little towards its middle, so the body stays inside the rock. Prints the
## line to paste into the piece's scene.
##
## Usage (Git Bash, from the project folder, with the art present):
##   C:/Godot/godot_console.exe --headless --path . \
##       -s res://tools/terrain/fit_solid_shape.gd -- <model.glb> [<model.glb> ...]

## How many heights the outline is taken at, foot and top included.
const LEVELS: int = 6
## The most points kept from each outline.
const POINTS: int = 10
## How far each outline is drawn in towards its middle: 1 keeps it as it is.
const INSET: float = 0.9


func _initialize() -> void:
	for path: String in OS.get_cmdline_user_args():
		print("%s\nsolid_shape = %s" % [path, _describe(_fit(path))])
	quit(0)


func _fit(path: String) -> PackedVector3Array:
	var model: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	var verts: PackedVector3Array = PackedVector3Array()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var drawn: MeshInstance3D = node as MeshInstance3D
		var placed: Transform3D = Transform3D.IDENTITY
		var at: Node = drawn
		while at != model:
			placed = (at as Node3D).transform * placed
			at = at.get_parent()
		for surface: int in drawn.mesh.get_surface_count():
			var found: PackedVector3Array = drawn.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vert: Vector3 in found:
				verts.append(placed * vert)
	model.free()
	var box: AABB = AABB(verts[0], Vector3.ZERO)
	for vert: Vector3 in verts:
		box = box.expand(vert)
	var shape: PackedVector3Array = PackedVector3Array()
	var window: float = box.size.y / (LEVELS - 1) * 0.5
	for level: int in LEVELS:
		var height: float = box.position.y + box.size.y * level / (LEVELS - 1)
		var flat: PackedVector2Array = PackedVector2Array()
		for vert: Vector3 in verts:
			if absf(vert.y - height) <= window:
				flat.append(Vector2(vert.x, vert.z))
		var outline: PackedVector2Array = _trimmed(Geometry2D.convex_hull(flat))
		var middle: Vector2 = Vector2.ZERO
		for point: Vector2 in outline:
			middle += point
		middle /= outline.size()
		for point: Vector2 in outline:
			var drawn_in: Vector2 = middle + (point - middle) * INSET
			shape.append(Vector3(drawn_in.x, height, drawn_in.y))
	return shape


# The outline (closed: its last point is its first) with its least important
# points removed until [constant POINTS] are left, open.
func _trimmed(closed: PackedVector2Array) -> PackedVector2Array:
	var outline: PackedVector2Array = closed.slice(0, closed.size() - 1)
	while outline.size() > POINTS:
		var least: int = 0
		var least_area: float = INF
		for i: int in outline.size():
			var before: Vector2 = outline[i - 1]
			var after: Vector2 = outline[(i + 1) % outline.size()]
			var area: float = absf((outline[i] - before).cross(after - before))
			if area < least_area:
				least_area = area
				least = i
		outline.remove_at(least)
	return outline


func _describe(points: PackedVector3Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for point: Vector3 in points:
		parts.append("%.3f, %.3f, %.3f" % [point.x, point.y, point.z])
	return "PackedVector3Array(%s)" % ", ".join(parts)
