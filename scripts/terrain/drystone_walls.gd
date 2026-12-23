@tool
class_name DrystoneWalls
extends Node3D
## Drystone retaining walls for the home island (#316): real stonework, not
## boxes, and only where a wall has something to hold up.
## Laid along an [IslandWall] (#330): a ring round a crop plot, or a run beside
## a path, only where the ground outside falls away.
## Each wall is irregular stones ([StoneMesh]) laid in courses from the
## ground up, their worn faces looking out and each course's joints staggered
## over the one below, here and there two thin stones for one, with a row
## of thin cope stones stood on edge along the top. One MultiMesh a stone
## shape, the same every run (seeded). They are looks only: the bank they
## stand against is the terrain's, and that is what stops you.

## How many stone shapes there are to choose between.
const SHAPES: int = 4
const COPE_SHAPES: int = 2
## The walls' own stone: paler and warmer than the paths'.
const STONE: Material = preload("res://assets/placeholder/materials/wall_stone.tres")
## A wall is built only where its top stands at least this far above the
## ground at its foot, and no more than [constant TALLEST] of it, metres.
const LEAST: float = 0.45
const TALLEST: float = 5.0
## How far above the ground it holds up the wall's top stands, and how far
## outside a plot's edge its face is.
const PROUD: float = 0.3
const FACE_OUT: float = 0.3
## A stone: how long it is along the wall (shortest and longest), how tall a
## course is, and how deep the wall is, in metres.
const STONE_LONG: Vector2 = Vector2(0.34, 0.86)
const COURSE: Vector2 = Vector2(0.2, 0.34)
## How often two thin stones stand in for one.
const THIN_PAIRS: float = 0.16
const DEEP: float = 0.5
## The cope stones along the top: thin slabs stood on edge.
const COPE_LONG: Vector2 = Vector2(0.12, 0.34)
const COPE_TALL: Vector2 = Vector2(0.2, 0.38)
## No stone of a plot's wall stands within this of a path's middle.
const PATH_CLEAR: float = 0.95

## Where the ground's height is read from: x, z to height.
var ground: Callable = Callable()
## How far (x, z) is from the nearest path, for keeping stones off the
## walkway; without one the island's shape answers.
var path_distance: Callable = Callable()
## What the stones are seeded from, for [method lay].
var seed_value: int = 316
## How many stones were laid, and how many metres of wall, for the tests.
var stones: int = 0
var length: float = 0.0
## Where every stone is: a unit stone ([StoneMesh]) scaled and turned, its
## origin at the middle of its worn face (a cope stone's, of its top).
var spots: Array[Transform3D] = []

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _tints: PackedColorArray = PackedColorArray()
# Which of the spots are cope stones.
var _copes: PackedInt32Array = PackedInt32Array()


## Builds one wall: its face along [param face] (x, z), looking along
## [param outs], its top at [param tops] (a height a point), with no stone
## nearer a path than [param path_clear] (#330, [IslandWall]).
func lay(stone_material: Material, face: PackedVector2Array, outs: PackedVector2Array,
		tops: PackedFloat32Array, path_clear: float) -> void:
	_rng.seed = seed_value
	spots = []
	_tints = PackedColorArray()
	_copes = PackedInt32Array()
	length = 0.0
	_wall_line(face, outs, tops, path_clear)
	stones = spots.size()
	var blocks: PackedInt32Array = PackedInt32Array()
	for i: int in spots.size():
		if not _copes.has(i):
			blocks.append(i)
	_add(stone_material, blocks, "WallStones", 400, SHAPES, StoneMesh.BLOCK)
	_add(stone_material, _copes, "CopeStones", 420, COPE_SHAPES, StoneMesh.COPE)


func _path_near(at: Vector2) -> float:
	if path_distance.is_valid():
		return path_distance.call(at.x, at.y)
	return INF


func _run_length(line: PackedVector2Array) -> float:
	var run: float = 0.0
	for i: int in range(1, line.size()):
		run += line[i - 1].distance_to(line[i])
	return run


# A wall whose face runs along [param face] (x, z points), looking along
# [param outs] (one direction a point), its top at [param tops] (a height a
# point). Laid a course at a time, at the same heights all along it, each
# stone only where it is under the wall's top there and over the ground at
# its foot. [param path_clear]: no stone nearer a path's middle than this.
func _wall_line(face: PackedVector2Array, outs: PackedVector2Array, tops: PackedFloat32Array,
		path_clear: float) -> void:
	var total: float = _run_length(face)
	if total < 0.3:
		return
	var highest: float = -INF
	for top: float in tops:
		highest = maxf(highest, top)
	var built: bool = false
	var course_top: float = highest
	var course: int = 0
	while highest - course_top < TALLEST:
		var tall: float = _rng.randf_range(COURSE.x, COURSE.y)
		var at: float = -_rng.randf_range(0.0, STONE_LONG.x) if course % 2 == 1 else 0.0
		var laid: bool = false
		while at < total:
			var long: float = _rng.randf_range(STONE_LONG.x, STONE_LONG.y)
			var spot: Dictionary = _on_line(face, outs, tops, clampf(at + long * 0.5, 0.0, total))
			at += long
			var middle: Vector2 = spot["at"]
			var out: Vector2 = spot["out"]
			var top: float = spot["top"]
			if course_top > top + 0.02:
				# Above the wall's top here; it may still be wanted lower down.
				laid = true
				continue
			var foot: float = _height(middle + out * 0.45)
			if top - foot < LEAST or course_top < foot - 0.1:
				continue
			if path_clear > 0.0 and _path_near(middle) < path_clear:
				continue
			var yaw: float = spot["yaw"]
			var looks: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
			if looks.dot(Vector3(out.x, 0.0, out.y)) < 0.0:
				looks = -looks
			if _rng.randf() < THIN_PAIRS:
				var share: float = _rng.randf_range(0.4, 0.6)
				_block(middle, looks, course_top, long, tall * share)
				# The lower one only where it isn't buried.
				if course_top - tall * share >= foot - 0.1:
					_block(middle, looks, course_top - tall * share, long, tall * (1.0 - share))
			else:
				_block(middle, looks, course_top, long, tall)
			laid = true
			built = true
		if not laid:
			break
		course_top -= tall
		course += 1
	if not built:
		return
	# The cope stones: thin slabs on edge, leaning a little, along the top.
	var along: float = 0.0
	while along < total:
		var thick: float = _rng.randf_range(COPE_LONG.x, COPE_LONG.y)
		var tall: float = _rng.randf_range(COPE_TALL.x, COPE_TALL.y)
		var spot: Dictionary = _on_line(face, outs, tops, minf(along + thick * 0.5, total))
		along += thick
		var middle: Vector2 = spot["at"]
		var out: Vector2 = spot["out"]
		var top: float = spot["top"]
		if top - _height(middle + out * 0.45) < LEAST:
			continue
		if path_clear > 0.0 and _path_near(middle) < path_clear:
			continue
		var yaw: float = spot["yaw"]
		var stone_basis: Basis = Basis(Vector3.UP, yaw + _rng.randf_range(-0.12, 0.12)) \
				* Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12)) \
				* Basis(Vector3.BACK, _rng.randf_range(-0.16, 0.16)) \
				* Basis.from_scale(Vector3(thick, tall, DEEP * _rng.randf_range(0.9, 1.05)))
		spots.append(Transform3D(stone_basis, Vector3(middle.x + out.x * 0.02, top + tall * 0.6,
				middle.y + out.y * 0.02)))
		_copes.append(spots.size() - 1)
		_tints.append(_tint())
		length += thick


# One block with its worn face looking along [param looks], the top of it at
# [param top], [param long] by [param tall] metres.
func _block(middle: Vector2, looks: Vector3, top: float, long: float, tall: float) -> void:
	var turn: Basis = Basis(looks, _rng.randf_range(-0.05, 0.05)) \
			* Basis(Vector3.UP, _rng.randf_range(-0.06, 0.06)) \
			* Basis(Vector3.UP.cross(looks), looks, Vector3.DOWN)
	var size: Vector3 = Vector3(long * 1.03, DEEP * _rng.randf_range(0.95, 1.1), tall * 1.06)
	var face: Vector3 = Vector3(middle.x, top - tall * 0.5, middle.y) \
			+ looks * (DEEP * 0.5 + _rng.randf_range(-0.035, 0.045))
	spots.append(Transform3D(turn * Basis.from_scale(size), face))
	_tints.append(_tint())


# The wall [param far] metres along [param face]: where ("at"), which way it
# looks ("out"), its top ("top") and how a stone lying along it is turned
# ("yaw").
func _on_line(face: PackedVector2Array, outs: PackedVector2Array, tops: PackedFloat32Array,
		far: float) -> Dictionary:
	var left: float = far
	for i: int in range(1, face.size()):
		var a: Vector2 = face[i - 1]
		var b: Vector2 = face[i]
		var piece: float = a.distance_to(b)
		if left <= piece or i == face.size() - 1:
			var t: float = clampf(left / maxf(piece, 0.0001), 0.0, 1.0)
			var along: Vector2 = (b - a).normalized()
			return {"at": a.lerp(b, t), "out": outs[i - 1].lerp(outs[i], t).normalized(),
					"top": lerpf(tops[i - 1], tops[i], t), "yaw": atan2(-along.y, along.x)}
		left -= piece
	return {"at": face[0], "out": outs[0], "top": tops[0], "yaw": 0.0}


func _height(at: Vector2) -> float:
	if ground.is_valid():
		var h: float = ground.call(at.x, at.y)
		if not is_nan(h):
			return h
	return 0.0


func _tint() -> Color:
	var v: float = _rng.randf_range(0.76, 1.14)
	var warm: float = _rng.randf_range(-0.07, 0.08)
	return Color(v + warm, v, v - warm)


# One MultiMesh a stone shape, for the spots in [param which].
func _add(stone_material: Material, which: PackedInt32Array, named: String, seed_base: int,
		shapes: int, kind: Dictionary) -> void:
	var by_shape: Array[PackedInt32Array] = []
	for k: int in shapes:
		by_shape.append(PackedInt32Array())
	for i: int in which.size():
		by_shape[i % shapes].append(which[i])
	for k: int in shapes:
		var picked: PackedInt32Array = by_shape[k]
		if picked.is_empty():
			continue
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = StoneMesh.build(seed_base + k, kind)
		multi.instance_count = picked.size()
		for n: int in picked.size():
			multi.set_instance_transform(n, spots[picked[n]])
			multi.set_instance_custom_data(n, _tints[picked[n]])
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = "%s%d" % [named, k]
		instance.multimesh = multi
		instance.material_override = stone_material
		PictureDetail.draw_stones(instance, StoneMesh.size_of(kind))
		add_child(instance)
