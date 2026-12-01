class_name DrystoneWalls
extends Node3D
## Drystone retaining walls for the home island (#316): real stonework, not
## boxes, and only where a wall has something to hold up.
## - Round each crop plot ([constant HomeIslandShape.PLOTS]), along every
##   edge where the ground outside falls away.
## - Beside a path, where a cottage's garden stands on a steep bank above the
##   walkway (the second cottage's, above the main path): the bank was a bare
##   cut with its texture smeared down it.
## Each wall is irregular stones ([StoneMesh]) laid in courses from the
## ground up, each course's joints staggered over the one below, with a row
## of thin cope stones stood on edge along the top. One MultiMesh a stone
## shape, the same every run (seeded). They are looks only: the bank they
## stand against is the terrain's, and that is what stops you.

## How many stone shapes there are to choose between.
const SHAPES: int = 6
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
const STONE_LONG: Vector2 = Vector2(0.38, 0.8)
const COURSE: Vector2 = Vector2(0.2, 0.3)
const DEEP: float = 0.5
## The cope stones along the top: thin slabs stood on edge.
const COPE_LONG: Vector2 = Vector2(0.14, 0.24)
const COPE_TALL: Vector2 = Vector2(0.24, 0.34)
## No stone of a plot's wall stands within this of a path's middle.
const PATH_CLEAR: float = 0.95
## A garden wall beside a path: how far from the path's middle its face is,
## how far beyond that the bank's top is read, how much higher than the
## walkway that must be, how near a cottage's shelf it must be to count as
## its garden, and the shortest run worth building, in metres.
const BANK_FACE: float = 1.15
const BANK_BACK: float = 1.1
const BANK_RISE: float = 0.9
const BANK_GARDEN: float = 3.2
const BANK_SHORTEST: float = 1.5

## Where the ground's height is read from: x, z to height.
var ground: Callable = Callable()
## How far (x, z) is from the nearest path, for keeping stones off the
## walkway; without one the island's shape answers.
var path_distance: Callable = Callable()
## What the stones are seeded from, for [method lay].
var seed_value: int = 316
## Set by the one-off migration (#330) to keep every wall line laid: {"face",
## "outs", "tops", "clear"}.
var recorded: Array[Dictionary] = []
var recording: bool = false
## How many stones were laid, and how many metres of wall, for the tests.
var stones: int = 0
var length: float = 0.0
## Where every stone is: a unit stone ([StoneMesh]) scaled and turned, its
## origin at the middle of its top.
var spots: Array[Transform3D] = []

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _tints: PackedColorArray = PackedColorArray()


## Builds every wall. [param stone_material] draws the stones.
func build(stone_material: Material) -> void:
	_rng.seed = 316
	spots = []
	_tints = PackedColorArray()
	length = 0.0
	for patch: Dictionary in HomeIslandShape.PLOTS:
		_wall_round(patch)
	_walls_under_gardens()
	stones = spots.size()
	_add(stone_material)


## Builds one wall: its face along [param face] (x, z), looking along
## [param outs], its top at [param tops] (a height a point), with no stone
## nearer a path than [param path_clear] (#330, [IslandWall]).
func lay(stone_material: Material, face: PackedVector2Array, outs: PackedVector2Array,
		tops: PackedFloat32Array, path_clear: float) -> void:
	_rng.seed = seed_value
	spots = []
	_tints = PackedColorArray()
	length = 0.0
	_wall_line(face, outs, tops, path_clear)
	stones = spots.size()
	_add(stone_material)


## The four corners of [param patch], in order round it (x, z).
static func corners(patch: Dictionary) -> PackedVector2Array:
	var centre: Vector2 = patch["centre"]
	var half: Vector2 = patch["half"]
	var yaw: float = patch["yaw"]
	var found: PackedVector2Array = PackedVector2Array()
	for local: Vector2 in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
			Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		found.append(centre + local.rotated(-yaw))
	return found


func _wall_round(patch: Dictionary) -> void:
	var centre: Vector2 = patch["centre"]
	var level: float = _height(centre)
	var corner: PackedVector2Array = corners(patch)
	for side: int in 4:
		var a: Vector2 = corner[side]
		var b: Vector2 = corner[(side + 1) % 4]
		var along: Vector2 = (b - a).normalized()
		# Outwards: away from the patch's middle.
		var out: Vector2 = along.orthogonal()
		if out.dot((a + b) * 0.5 - centre) < 0.0:
			out = -out
		var face: PackedVector2Array = [a - along * FACE_OUT + out * FACE_OUT,
				b + along * FACE_OUT + out * FACE_OUT]
		var outs: PackedVector2Array = [out, out]
		var tops: PackedFloat32Array = [level + PROUD, level + PROUD]
		_wall_line(face, outs, tops, PATH_CLEAR)


# Along every walked path, on either side: where the ground just beyond the
# walkway stands well above it and is a cottage's garden, a wall from the
# walkway's edge up to the garden.
func _walls_under_gardens() -> void:
	for path: PackedVector3Array in HomeIslandShape.walked(0.5):
		for side: float in [1.0, -1.0]:
			var face: PackedVector2Array = PackedVector2Array()
			var outs: PackedVector2Array = PackedVector2Array()
			var tops: PackedFloat32Array = PackedFloat32Array()
			for i: int in path.size():
				var here: Vector3 = path[i]
				var next: Vector3 = path[mini(i + 1, path.size() - 1)]
				var before: Vector3 = path[maxi(i - 1, 0)]
				var along: Vector2 = Vector2(next.x - before.x, next.z - before.z)
				var wanted: bool = false
				if along.length() > 0.01:
					var away: Vector2 = along.normalized().orthogonal() * side
					var at: Vector2 = Vector2(here.x, here.z) + away * BANK_FACE
					var back: Vector2 = at + away * BANK_BACK
					var up: float = _height(back)
					if up - here.y > BANK_RISE and _in_a_garden(back):
						wanted = true
						face.append(at)
						# The wall faces the walkway.
						outs.append(-away)
						tops.append(up + PROUD)
				if not wanted or i == path.size() - 1:
					if _run_length(face) >= BANK_SHORTEST:
						_wall_line(face, outs, tops, 0.0)
					face = PackedVector2Array()
					outs = PackedVector2Array()
					tops = PackedFloat32Array()


func _path_near(at: Vector2) -> float:
	if path_distance.is_valid():
		return path_distance.call(at.x, at.y)
	return HomeIslandShape.shared().path_at(at.x, at.y).x


func _in_a_garden(at: Vector2) -> bool:
	for i: int in HomeIslandShape.SHELVES.size():
		if HomeIslandShape.shared().outside_shelf(i, at.x, at.y) < BANK_GARDEN:
			return true
	return false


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
	if recording:
		recorded.append({"face": face, "outs": outs, "tops": tops, "clear": path_clear})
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
			var basis: Basis = Basis(Vector3.UP, yaw + _rng.randf_range(-0.05, 0.05)) \
					* Basis.from_scale(Vector3(long * 1.04, tall * 1.08,
					DEEP * _rng.randf_range(0.85, 1.1)))
			var jut: float = _rng.randf_range(-0.03, 0.04)
			spots.append(Transform3D(basis, Vector3(middle.x + out.x * jut, course_top,
					middle.y + out.y * jut)))
			_tints.append(_tint())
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
		var basis: Basis = Basis(Vector3.UP, yaw + _rng.randf_range(-0.12, 0.12)) \
				* Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12)) \
				* Basis.from_scale(Vector3(thick, tall, DEEP * _rng.randf_range(0.9, 1.05)))
		spots.append(Transform3D(basis, Vector3(middle.x + out.x * 0.02, top + tall * 0.6,
				middle.y + out.y * 0.02)))
		_tints.append(_tint())
		length += thick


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
	return HomeIslandShape.shared().height_at(at.x, at.y)


func _tint() -> Color:
	var v: float = _rng.randf_range(0.82, 1.12)
	var warm: float = _rng.randf_range(-0.04, 0.06)
	return Color(v + warm, v, v - warm)


# One MultiMesh a stone shape.
func _add(stone_material: Material) -> void:
	var by_shape: Array[PackedInt32Array] = []
	for k: int in SHAPES:
		by_shape.append(PackedInt32Array())
	for i: int in spots.size():
		by_shape[i % SHAPES].append(i)
	for k: int in SHAPES:
		var picked: PackedInt32Array = by_shape[k]
		if picked.is_empty():
			continue
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = StoneMesh.build(400 + k, StoneMesh.SLAB)
		multi.instance_count = picked.size()
		for n: int in picked.size():
			multi.set_instance_transform(n, spots[picked[n]])
			multi.set_instance_custom_data(n, _tints[picked[n]])
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = "WallStones%d" % k
		instance.multimesh = multi
		instance.material_override = stone_material
		add_child(instance)
