class_name SplashMeshes
extends RefCounted
## The shapes a splash is thrown up in (#259), modelled in code: a crown (a
## ring of water thrown up round a post), a sheet (a curved wall thrown off a
## crest) and a lip (a curl of water arcing forward and over). Each is about a
## metre across and a metre high, its foot at the origin, thrown towards +Z.
##
## UV.x runs across the shape, UV.y from its foot (0) to its top edge (1):
## the splash shader (shaders/splash_piece.gdshader) erodes it from the top.


## A ring of water thrown up round a post: open at the top, flaring out as it
## rises, its rim drawn up into a few points.
static func crown(segments: int = 18, rows: int = 5) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for column: int in segments + 1:
		var u: float = float(column) / float(segments)
		var angle: float = u * TAU
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		# Every other column is a point thrown up higher.
		var reach: float = 1.0 if column % 2 == 0 else 0.62
		reach *= 0.85 + 0.15 * sin(float(column) * 2.3)
		for row: int in rows + 1:
			var v: float = float(row) / float(rows)
			var flare: float = 0.5 + 0.35 * pow(v, 1.4)
			var point: Vector3 = out * flare + Vector3.UP * v * reach
			tool.set_uv(Vector2(u, v))
			tool.set_normal((out + Vector3.UP * 0.3).normalized())
			tool.add_vertex(point)
	_grid_indices(tool, segments, rows)
	return tool.commit()


## A curved wall of water thrown off a crest, bowed towards +Z and leaning
## that way as it rises, its top edge ragged.
static func sheet(columns: int = 12, rows: int = 5) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for column: int in columns + 1:
		var u: float = float(column) / float(columns)
		var x: float = u * 2.0 - 1.0
		# Lower towards its ends, with a few ragged points along the top.
		var reach: float = sqrt(1.0 - x * x * 0.85) * (0.8 + 0.2 * sin(float(column) * 2.9))
		for row: int in rows + 1:
			var v: float = float(row) / float(rows)
			var z: float = -0.25 * x * x + 0.45 * v * v
			var point: Vector3 = Vector3(x * (0.6 + 0.25 * v), v * reach, z)
			tool.set_uv(Vector2(u, v))
			tool.set_normal(Vector3(x * 0.4, 0.2, 1.0).normalized())
			tool.add_vertex(point)
	_grid_indices(tool, columns, rows)
	return tool.commit()


## A curl of water: rises off the crest and arcs forward (+Z) and down,
## narrowing towards its tip, like the lip of a breaking wave.
static func lip(columns: int = 10, rows: int = 8) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for column: int in columns + 1:
		var u: float = float(column) / float(columns)
		var x: float = u * 2.0 - 1.0
		var taper: float = sqrt(maxf(1.0 - x * x, 0.0))
		for row: int in rows + 1:
			var v: float = float(row) / float(rows)
			# Round an arch of shrinking radius: up, forward, and over.
			var angle: float = v * deg_to_rad(165.0)
			var arc: float = 0.55 * (1.0 - 0.35 * v) * (0.35 + 0.65 * taper)
			var point: Vector3 = Vector3(x * 0.7 * (1.0 - 0.3 * v),
					arc * sin(angle) * 1.3, arc * (1.0 - cos(angle)))
			tool.set_uv(Vector2(u, v))
			tool.set_normal(Vector3(0.0, cos(angle), -sin(angle)).normalized())
			tool.add_vertex(point)
	_grid_indices(tool, columns, rows)
	return tool.commit()


# Two triangles for every cell of a (columns x rows) grid of vertices added
# column by column, each column [param rows] + 1 tall.
static func _grid_indices(tool: SurfaceTool, columns: int, rows: int) -> void:
	for column: int in columns:
		for row: int in rows:
			var a: int = column * (rows + 1) + row
			var b: int = a + rows + 1
			tool.add_index(a)
			tool.add_index(b)
			tool.add_index(a + 1)
			tool.add_index(a + 1)
			tool.add_index(b)
			tool.add_index(b + 1)
