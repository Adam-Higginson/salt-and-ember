@tool
class_name IslandPaths
extends RefCounted
## Asks about every [IslandPath] on the island at once (#330): how far a spot
## is from the nearest one, and the walked points of all of them. Whatever
## keeps clear of the paths (the grime, the motes, the stream's fords, the
## grass) asks here, and finds the paths by their group, never by node path.
##
## The pieces of every path are sorted into cells so a question is quick; the
## cells are thrown away when any path says it has rebuilt.

## The cells, in metres, the pieces are sorted into.
const CELL: float = 3.0

static var _pieces: Pieces = Pieces.new()
static var _built_for: int = 0
static var _stamp: int = 0


## Every path's pieces, sorted into cells. Never changed once built (a path that
## changes gets new ones made), so a background thread can keep asking the
## ones it was given.
class Pieces extends RefCounted:
	var cells: Dictionary[Vector2i, PackedInt32Array] = {}
	var from: PackedVector3Array = PackedVector3Array()
	var to: PackedVector3Array = PackedVector3Array()
	var half_span: float = 0.0


	## How far (x, z) is from the nearest path, or [param limit] beyond that.
	func capped_distance(x: float, z: float, limit: float) -> float:
		if from.is_empty():
			return limit
		# Pieces are indexed at their midpoints. Include those just outside the
		# search square whose ends can still reach inside it.
		var reach: float = limit + half_span
		var low: Vector2i = IslandPaths._cell_of(x - reach, z - reach)
		var high: Vector2i = IslandPaths._cell_of(x + reach, z + reach)
		var p: Vector2 = Vector2(x, z)
		var best: float = limit
		for cz: int in range(low.y, high.y + 1):
			for cx: int in range(low.x, high.x + 1):
				var cell: Vector2i = Vector2i(cx, cz)
				if not cells.has(cell):
					continue
				for i: int in cells[cell]:
					best = minf(best, to_piece(p, i).x)
		return best


	## How far [param p] is from piece [param index], and the path's height at
	## its nearest point.
	func to_piece(p: Vector2, index: int) -> Vector2:
		var a3: Vector3 = from[index]
		var b3: Vector3 = to[index]
		var a: Vector2 = Vector2(a3.x, a3.z)
		var ab: Vector2 = Vector2(b3.x, b3.z) - a
		var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
		return Vector2(p.distance_to(a + ab * t), lerpf(a3.y, b3.y, t))


## Forgets the cells: call when a path has changed.
static func invalidate() -> void:
	_stamp += 1


## Every path's line, in group order.
static func lines(tree: SceneTree) -> Array[PathLine]:
	var found: Array[PathLine] = []
	for node: Node in tree.get_nodes_in_group(IslandPath.GROUP):
		var path: IslandPath = node as IslandPath
		if path != null:
			var line: PathLine = path.line()
			if line != null and not line.points.is_empty():
				found.append(line)
	return found


## The nearest path to (x, z): x is how far away it is (INF where there are
## none), y the path's height there.
static func nearest(tree: SceneTree, x: float, z: float) -> Vector2:
	_prepare(tree)
	var best: Vector2 = Vector2(INF, 0.0)
	if _pieces.from.is_empty():
		return best
	var p: Vector2 = Vector2(x, z)
	var cell: Vector2i = _cell_of(x, z)
	var reach: int = 0
	# Widen the search until what was found can't be beaten by a farther cell.
	while reach <= 40:
		for cz: int in range(cell.y - reach, cell.y + reach + 1):
			for cx: int in range(cell.x - reach, cell.x + reach + 1):
				if absi(cx - cell.x) != reach and absi(cz - cell.y) != reach:
					continue
				var here: PackedInt32Array = _pieces.cells.get(Vector2i(cx, cz), PackedInt32Array())
				for i: int in here:
					var found: Vector2 = _pieces.to_piece(p, i)
					if found.x < best.x:
						best = found
		if best.x <= (reach - 1) * CELL + 0.001 * CELL and best.x < INF:
			break
		reach += 1
	return best


## Every path's pieces as they are now, for asking about many spots (or from
## another thread). Main thread only.
static func pieces(tree: SceneTree) -> Pieces:
	_prepare(tree)
	return _pieces


## Nearest horizontal distance capped at limit. Ground cover stops changing
## beyond this distance, so it never needs to search the rest of the island.
static func capped_distance(tree: SceneTree, x: float, z: float, limit: float) -> float:
	return pieces(tree).capped_distance(x, z, limit)


## Every path's points (x, height, z), one array a path, about every
## [param spacing] metres along it (never closer than the line's own quarter
## metre): for laying things along the paths in even steps.
static func walked(tree: SceneTree,
		spacing: float = PathLine.SPACING) -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = []
	for line: PathLine in lines(tree):
		var points: PackedVector3Array = PackedVector3Array([line.points[0]])
		var since: float = 0.0
		for i: int in range(1, line.points.size()):
			var a: Vector3 = line.points[i - 1]
			var b: Vector3 = line.points[i]
			since += Vector2(b.x - a.x, b.z - a.z).length()
			if since >= spacing or i == line.points.size() - 1:
				points.append(b)
				since = 0.0
		found.append(points)
	return found


static func _prepare(tree: SceneTree) -> void:
	var key: int = tree.get_instance_id() * 1000003 + _stamp
	if key == _built_for and not _pieces.cells.is_empty():
		return
	_built_for = key
	var made: Pieces = Pieces.new()
	for line: PathLine in lines(tree):
		for k: int in line.points.size() - 1:
			var a: Vector3 = line.points[k]
			var b: Vector3 = line.points[k + 1]
			var span: float = maxf(absf(a.x - b.x), absf(a.z - b.z))
			made.half_span = maxf(made.half_span, span * 0.5)
			var index: int = made.from.size()
			made.from.append(a)
			made.to.append(b)
			var cell: Vector2i = _cell_of((a.x + b.x) * 0.5, (a.z + b.z) * 0.5)
			var bucket: PackedInt32Array = made.cells.get(cell, PackedInt32Array())
			bucket.append(index)
			made.cells[cell] = bucket
	_pieces = made


static func _cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))
