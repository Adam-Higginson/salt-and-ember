class_name StreamWater
extends Node3D
## The home island's stream (#316): its water, the stones along it and the
## stepping stones where it crosses a path.
## - The water is a ribbon laid along the stream's course
##   ([method HomeIslandShape.stream_course]) just above its bed, from the
##   spring to the shore, as wide as the stream is there, drawn by
##   [code]stream_water.gdshader[/code]. It never climbs: it lies level over
##   each pool and falls at the pool's head, where it is drawn as white water.
## - Round stones stand half sunk along both banks, with a few in the water.
## - Where it crosses a path the walkway dips into a shallow ford, and flat
##   stepping stones stand in it along the path.
## The same every run (seeded). It is looks only: you walk through it.

const SHADER: Shader = preload("res://shaders/stream_water.gdshader")
## How far apart the ribbon's cross-pieces are, in metres.
const STEP: float = 0.25
## How many points across the ribbon has.
const ACROSS: int = 7
## How deep the water lies over the bed, and how far past the bed's edge the
## ribbon reaches (it thins to nothing where it meets the bank), in metres.
const DEPTH: float = 0.2
const PAST_BED: float = 0.45
## How deep it runs down a fall: still clear of the bed's stones, which the
## terrain raises a few centimetres near the camera.
const FALL_DEPTH: float = 0.18
## An edge of the water lies no higher than this above the ground under it,
## so it always ends in the bank, never in the air.
const EDGE_OVER: float = -0.02
## The water ends where the bed is this close to the sea's height.
const SHORE: float = 0.25
## It fades in over this many metres from the spring.
const SPRING_FADE: float = 0.6
## Water falling this steeply (rise over run) is white water.
const FALL_SLOPE: Vector2 = Vector2(0.3, 1.1)
## Bank stones: how likely one stands on each side at each cross-piece, how
## big (metres across), and how far out from the bed's edge.
const BANK_CHANCE: float = 0.55
const BANK_SIZE: Vector2 = Vector2(0.16, 0.46)
const BANK_OUT: Vector2 = Vector2(0.1, 0.65)
## Rocks standing in the water: how likely at each cross-piece, and how big.
const ROCK_CHANCE: float = 0.07
const ROCK_SIZE: Vector2 = Vector2(0.3, 0.6)
## No stone within this of a path's middle (the stepping stones go there).
const PATH_CLEAR: float = 1.4
## Stepping stones: how far apart along the path, and how far from the
## stream's middle they reach past its bed.
const STEPPING_EVERY: float = 0.75
const STEPPING_PAST: float = 0.5
## How many stone shapes there are of each kind.
const SHAPES: int = 4
## How far apart the terrain's own points are, in metres.
const GRID: float = 0.5

## Where the ground's height is read from: x, z to height.
var ground: Callable = Callable()
## How long the water is (metres), its highest and lowest height, how many
## falls it has and how many stones were laid, for the tests.
var run: float = 0.0
var top: float = 0.0
var bottom: float = 0.0
var falls: int = 0
var stones: int = 0
var stepping_stones: int = 0

var _shape: HomeIslandShape = HomeIslandShape.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Lays the water and the stones. [param stone_material] draws the stones.
func build(stone_material: Material) -> void:
	_rng.seed = 317
	# Where each cross-piece is, how far along, and the water's height there.
	var course: PackedVector2Array = HomeIslandShape.stream_course()
	var points: PackedVector2Array = PackedVector2Array()
	var far: PackedFloat32Array = PackedFloat32Array()
	var surface: PackedFloat32Array = PackedFloat32Array()
	var along: float = 0.0
	var carried: float = 0.0
	var level: float = INF
	var ended: bool = false
	for i: int in course.size() - 1:
		var a: Vector2 = course[i]
		var b: Vector2 = course[i + 1]
		var piece: float = a.distance_to(b)
		var at: float = carried
		while at < piece and not ended:
			var point: Vector2 = a.lerp(b, at / piece)
			var bed: float = _height(point)
			if bed < SHORE:
				ended = true
				break
			# Never uphill: no higher than the water just upstream.
			level = minf(level, bed + DEPTH)
			points.append(point)
			far.append(along + at)
			surface.append(level)
			at += STEP
		carried = at - piece
		along += piece
	var rows: int = points.size()
	if rows < 2:
		return
	run = far[rows - 1]
	top = surface[0]
	bottom = surface[rows - 1]

	var vertices: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var colours: PackedColorArray = PackedColorArray()
	var normals: PackedVector3Array = PackedVector3Array()
	var tangents: PackedFloat32Array = PackedFloat32Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var bank_spots: Array[Transform3D] = []
	var bank_tints: PackedColorArray = PackedColorArray()
	var falling_before: bool = false
	for i: int in rows:
		var point: Vector2 = points[i]
		var ahead: int = mini(i + 1, rows - 1)
		var behind: int = maxi(i - 1, 0)
		var flow: Vector2 = (points[ahead] - points[behind]).normalized()
		var across: Vector2 = flow.orthogonal()
		var drop: float = (surface[behind] - surface[ahead]) / maxf(far[ahead] - far[behind], 0.01)
		var steep: float = smoothstep(FALL_SLOPE.x, FALL_SLOPE.y, drop)
		if steep > 0.5 and not falling_before:
			falls += 1
		falling_before = steep > 0.5
		var bed_half: float = HomeIslandShape.STREAM_BED * HomeIslandShape.stream_width(far[i])
		# Narrower and thinner where it falls: a chute, not a sheet.
		var half: float = (bed_half + PAST_BED) * lerpf(1.0, 0.7, steep)
		var deep: float = lerpf(DEPTH, FALL_DEPTH, steep)
		var shows: float = smoothstep(0.0, SPRING_FADE, far[i])
		# Several points across, each no higher over the ground under it than
		# the water is deep (and its two edges on the ground), so the water
		# hugs the bed and the banks: it never hangs out over a bank that
		# falls away, and a fall runs down the slope, not through it.
		for column: int in ACROSS:
			var side: float = column * 2.0 / (ACROSS - 1) - 1.0
			var spot: Vector2 = point + across * side * half
			var over: float = EDGE_OVER if column == 0 or column == ACROSS - 1 else deep
			vertices.append(Vector3(spot.x, minf(surface[i], _height(spot) + over), spot.y))
			uvs.append(Vector2(side * 0.5 + 0.5, far[i]))
			colours.append(Color(steep, 0.0, 0.0, shows))
			normals.append(Vector3.UP)
			tangents.append_array(PackedFloat32Array([across.x, 0.0, across.y, 1.0]))
		if i > 0:
			for column: int in ACROSS - 1:
				var base: int = (i - 1) * ACROSS + column
				indices.append_array(PackedInt32Array([base, base + 1, base + ACROSS,
						base + 1, base + ACROSS + 1, base + ACROSS]))
		# Stones along the banks and in the water, but not on a path.
		if _shape.path_at(point.x, point.y).x < PATH_CLEAR:
			continue
		for side: float in [-1.0, 1.0]:
			if _rng.randf() > BANK_CHANCE:
				continue
			var size: float = lerpf(BANK_SIZE.x, BANK_SIZE.y, pow(_rng.randf(), 1.8))
			var spot: Vector2 = point + across * side * (bed_half + _rng.randf_range(BANK_OUT.x, BANK_OUT.y)) \
					+ flow * _rng.randf_range(-0.15, 0.15)
			bank_spots.append(_stone(spot, _height(spot) + size * 0.55, size))
			bank_tints.append(_tint())
		if _rng.randf() < ROCK_CHANCE and steep < 0.3:
			var size: float = _rng.randf_range(ROCK_SIZE.x, ROCK_SIZE.y)
			var spot: Vector2 = point + across * _rng.randf_range(-0.6, 0.6) * bed_half
			bank_spots.append(_stone(spot, surface[i] + size * 0.28, size))
			bank_tints.append(_tint())

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var ribbon: ArrayMesh = ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var water: MeshInstance3D = MeshInstance3D.new()
	water.name = "Water"
	water.mesh = ribbon
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	stones = bank_spots.size()
	_add("BankStones", bank_spots, bank_tints, stone_material, 500, StoneMesh.PEBBLE)
	_lay_stepping_stones(stone_material)


## Flat stones along each path through the ford, standing in the water.
func _lay_stepping_stones(stone_material: Material) -> void:
	var spots: Array[Transform3D] = []
	var tints: PackedColorArray = PackedColorArray()
	for path: PackedVector3Array in HomeIslandShape.walked(STEPPING_EVERY):
		for i: int in path.size():
			var here: Vector3 = path[i]
			var stream: Vector2 = _shape.stream_at(here.x, here.z)
			if stream.x == INF:
				continue
			var bed_half: float = HomeIslandShape.STREAM_BED * HomeIslandShape.stream_width(
					stream.y * HomeIslandShape.stream_length())
			if stream.x > bed_half + STEPPING_PAST:
				continue
			var next: Vector3 = path[mini(i + 1, path.size() - 1)]
			var before: Vector3 = path[maxi(i - 1, 0)]
			var yaw: float = atan2(next.x - before.x, next.z - before.z) + _rng.randf_range(-0.3, 0.3)
			var wide: float = _rng.randf_range(0.5, 0.68)
			var basis: Basis = Basis(Vector3.UP, yaw) * Basis.from_scale(
					Vector3(wide, 0.34, wide * _rng.randf_range(0.75, 0.95)))
			# Its top at the walkway's own height: a dry step over the ford.
			spots.append(Transform3D(basis, Vector3(here.x + _rng.randf_range(-0.08, 0.08),
					here.y + 0.03, here.z + _rng.randf_range(-0.08, 0.08))))
			tints.append(_tint())
	stepping_stones = spots.size()
	_add("SteppingStones", spots, tints, stone_material, 520, StoneMesh.SLAB)


# A round stone [param size] metres across at [param at], its top at
# [param stone_top]: turned and squashed a little, no two alike.
func _stone(at: Vector2, stone_top: float, size: float) -> Transform3D:
	var basis: Basis = Basis(Vector3.UP, _rng.randf() * TAU) \
			* Basis(Vector3.RIGHT, _rng.randf_range(-0.55, 0.55)) \
			* Basis.from_scale(Vector3(size, size * _rng.randf_range(0.55, 0.85),
			size * _rng.randf_range(0.65, 1.0)))
	return Transform3D(basis, Vector3(at.x, stone_top, at.y))


func _tint() -> Color:
	var v: float = _rng.randf_range(0.8, 1.1)
	var warm: float = _rng.randf_range(-0.04, 0.05)
	return Color(v + warm, v, v - warm)


# One MultiMesh a stone shape, under a node named [param title].
func _add(title: String, spots: Array[Transform3D], tints: PackedColorArray,
		stone_material: Material, seed_base: int, kind: Dictionary) -> void:
	var group: Node3D = Node3D.new()
	group.name = title
	add_child(group)
	for k: int in SHAPES:
		var picked: PackedInt32Array = PackedInt32Array()
		for i: int in range(k, spots.size(), SHAPES):
			picked.append(i)
		if picked.is_empty():
			continue
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = StoneMesh.build(seed_base + k, kind)
		multi.instance_count = picked.size()
		for n: int in picked.size():
			multi.set_instance_transform(n, spots[picked[n]])
			multi.set_instance_custom_data(n, tints[picked[n]])
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = "%s%d" % [title, k]
		instance.multimesh = multi
		instance.material_override = stone_material
		group.add_child(instance)


# The ground's height at [param at], worked out between the terrain's own
# points (half a metre apart): asked anywhere else, the terrain answers with
# a point's height, which on a steep bank is far from the surface there.
func _height(at: Vector2) -> float:
	var cell: Vector2 = (at / GRID).floor()
	var t: Vector2 = at / GRID - cell
	var x0: float = cell.x * GRID
	var z0: float = cell.y * GRID
	var a: float = _point(x0, z0)
	var b: float = _point(x0 + GRID, z0)
	var c: float = _point(x0, z0 + GRID)
	var d: float = _point(x0 + GRID, z0 + GRID)
	return lerpf(lerpf(a, b, t.x), lerpf(c, d, t.x), t.y)


func _point(x: float, z: float) -> float:
	if ground.is_valid():
		var h: float = ground.call(x, z)
		if not is_nan(h):
			return h
	return _shape.height_at(x, z)
