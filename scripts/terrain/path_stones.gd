@tool
class_name PathStones
extends Node3D
## The stones of the home island's paths (#306), so they have real depth up
## close rather than only a painted texture: the steps, each one to three
## irregular stones across, some sunk at one end; flat stepping stones half
## sunk in the worn earth of the landings and ramps; and pebbles and grit
## along the edges and over the track. One MultiMesh a kind, the stones built
## by [StoneMesh] and drawn by [code]path_stone.gdshader[/code]. Everything is
## placed from the walked paths ([PathLine], from an [IslandPath]) and the
## ground's heights, the same every run (seeded).

## How many stone shapes there are of each kind, to choose between.
const SHAPES: int = 6
## How much wider than the walkway a step's stones may reach, and the gap
## between two stones of one step, in metres.
const STEP_GAP: float = 0.04
## How deep a step's stones go below its top (past the step below).
const STEP_DEPTH: float = 0.4
## Stepping stones: how often one is tried along the path (metres), how
## likely, their size (metres across) and how far they stand proud.
const STEPPING_EVERY: float = 0.55
const STEPPING_CHANCE: float = 0.55
const STEPPING_SIZE: Vector2 = Vector2(0.22, 0.55)
const STEPPING_PROUD: float = 0.025
## Pebbles and grit: how many a metre of path, their size, and where across
## the path they go (out to past its edge).
const PEBBLES_PER_METRE: float = 7.0
const PEBBLE_SIZE: Vector2 = Vector2(0.03, 0.14)
const PEBBLE_OUT: float = 1.3
## A pebble lies only where the ground is within this of the path's own
## height there (#316): none down the bank below the path or up the one
## above it, where it hung in the air or stuck to a wall.
const PEBBLE_LEVEL: float = 0.2

## The walkway's width the steps span, and how far a step stands proud of
## the ramp under it, in metres.
const STEP_WIDTH: float = 1.5
const STEP_PROUD: float = 0.1

## What the stones are seeded from, and how wide a step is.
var seed_value: int = 306
## Whether flat stones are laid along the track where there are no steps.
var stepping_stones: bool = true
var step_width: float = STEP_WIDTH
## Where the ground's height is read from: x, z to height.
var ground: Callable = Callable()

## Where every stone went, by kind ("Steps", "SteppingStones", "Pebbles"): so
## tests can measure them (a headless MultiMesh keeps no transforms).
var placed: Dictionary[String, Array] = {}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _cells: Dictionary[Vector2i, Array] = {}


class Slab:
	var mesh: TriangleMesh
	var spot: Transform3D
	var inverse: Transform3D


## Highest visible slab near the floor. The same shape is shared by all its instances.
static func top_at(tree: SceneTree, point: Vector3, across: Vector3 = Vector3.ZERO) -> float:
	var top: float = -INF
	var points: PackedVector3Array = [point]
	if not across.is_zero_approx():
		points = [point, point - across, point + across]
	for node: Node in tree.get_nodes_in_group(&"path_slabs"):
		var stones: PathStones = node as PathStones
		if stones == null:
			continue
		for at: Vector3 in points:
			# Hardly anywhere has stones, so that's asked before anything dearer (#1215).
			if stones._cells.has(Vector2i(floori(at.x), floori(at.z))) \
					and stones.is_visible_in_tree():
				top = maxf(top, stones._height_at(at))
	return top


## The bridge landings cover the gravel beneath them. Work in each ramp's
## local space so the clearance follows its angle and width.
static func on_landing(point: Vector3, landings: Array[Node], radius: float) -> bool:
	for node: Node in landings:
		var landing: CollisionShape3D = node as CollisionShape3D
		var box: BoxShape3D = landing.shape as BoxShape3D
		var local: Vector3 = landing.to_local(point).abs()
		var half: Vector3 = box.size * 0.5
		if local.y < half.y + 0.45 and local.x < half.x + radius and local.z < half.z + radius:
			return true
	return false


## Builds every stone along [param lines]. [param stone_material] draws them.
func build(stone_material: Material, lines: Array[PathLine]) -> void:
	_cells.clear()
	if not Engine.is_editor_hint():
		add_to_group(&"path_slabs")
	_rng.seed = seed_value
	var step_spots: Array[Transform3D] = []
	var step_tints: PackedColorArray = PackedColorArray()
	var flat_spots: Array[Transform3D] = []
	var flat_tints: PackedColorArray = PackedColorArray()
	var pebble_spots: Array[Transform3D] = []
	var pebble_tints: PackedColorArray = PackedColorArray()
	for line: PathLine in lines:
		_steps(line, step_spots, step_tints)
		_on_the_track(line, flat_spots, flat_tints, pebble_spots, pebble_tints)
	_add("Steps", step_spots, step_tints, stone_material, 0, StoneMesh.SLAB)
	_add("SteppingStones", flat_spots, flat_tints, stone_material, 100, StoneMesh.SLAB)
	_add("Pebbles", pebble_spots, pebble_tints, stone_material, 200, StoneMesh.PEBBLE)


func _height_at(point: Vector3) -> float:
	var cell: Vector2i = Vector2i(Vector2(point.x, point.z).floor())
	if not _cells.has(cell):
		return -INF
	var top: float = -INF
	for slab: Slab in _cells[cell]:
		var start: Vector3 = slab.inverse * (point + Vector3.UP * 0.45)
		var down: Vector3 = slab.inverse.basis * Vector3.DOWN
		var hit: Dictionary = slab.mesh.intersect_ray(start, down.normalized())
		if not hit.is_empty():
			var local: Vector3 = hit.position
			var height: float = (slab.spot * local).y
			if local.y > -0.1 and absf(height - point.y) <= 0.4:
				top = maxf(top, height)
	return top


func _index_slab(mesh: TriangleMesh, spot: Transform3D, box: AABB) -> void:
	var slab: Slab = Slab.new()
	slab.mesh = mesh
	slab.spot = spot
	slab.inverse = spot.affine_inverse()
	var bounds: AABB = spot * box
	for x: int in range(floori(bounds.position.x), floori(bounds.end.x) + 1):
		for z: int in range(floori(bounds.position.z), floori(bounds.end.z) + 1):
			var cell: Vector2i = Vector2i(x, z)
			if not _cells.has(cell):
				_cells[cell] = []
			_cells[cell].append(slab)


## Each step as one to three stones side by side across the walkway.
func _steps(line: PathLine, spots: Array[Transform3D], tints: PackedColorArray) -> void:
	for i: int in line.steps.size():
		var step: Vector4 = line.steps[i]
		var size: Vector2 = line.step_sizes[i]
		var pieces: int = 1
		var roll: float = _rng.randf()
		if roll < 0.45:
			pieces = 2
		elif roll < 0.55:
			pieces = 3
		var width: float = step_width + _rng.randf_range(-0.1, 0.15)
		# Where the stones split, a little off the even share.
		var cuts: PackedFloat32Array = PackedFloat32Array([0.0])
		for k: int in range(1, pieces):
			cuts.append(float(k) / pieces + _rng.randf_range(-0.12, 0.12) / pieces)
		cuts.append(1.0)
		var turn: Basis = Basis(Vector3.UP, step.w)
		var across: Vector3 = turn * Vector3.RIGHT
		var forward: Vector3 = turn * Vector3.BACK
		for k: int in pieces:
			var from: float = (cuts[k] - 0.5) * width
			var to: float = (cuts[k + 1] - 0.5) * width
			var wide: float = to - from - STEP_GAP
			var deep: float = size.y + _rng.randf_range(0.0, 0.08)
			var thick: float = size.x + STEP_DEPTH
			var middle: Vector3 = Vector3(step.x, step.y + STEP_PROUD, step.z) \
					+ across * (from + to) * 0.5 + forward * _rng.randf_range(-0.03, 0.03)
			# Each stone turned and tipped a little; the odd one sunk at one end.
			var sunk: float = _rng.randf_range(0.02, 0.05) if _rng.randf() < 0.25 else 0.0
			var stone_basis: Basis = turn * Basis(Vector3.UP, _rng.randf_range(-0.06, 0.06)) \
					* Basis(Vector3.FORWARD, _rng.randf_range(-0.02, 0.02) + sunk / maxf(wide, 0.2) \
					* (1.0 if _rng.randf() < 0.5 else -1.0)) \
					* Basis.from_scale(Vector3(wide, thick, deep))
			middle.y += _rng.randf_range(-0.012, 0.012) - sunk * 0.5
			spots.append(Transform3D(stone_basis, middle))
			tints.append(_tint())


## Stepping stones and pebbles over the track and along its edges, where
## there are no steps.
func _on_the_track(line: PathLine, flats: Array[Transform3D], flat_tints: PackedColorArray,
		pebbles: Array[Transform3D], pebble_tints: PackedColorArray) -> void:
	var since: float = 0.0
	for i: int in range(1, line.points.size()):
		var a: Vector3 = line.points[i - 1]
		var b: Vector3 = line.points[i]
		var run: float = Vector2(b.x - a.x, b.z - a.z).length()
		if run < 0.001:
			continue
		var along: Vector2 = Vector2(b.x - a.x, b.z - a.z) / run
		var side: Vector2 = along.orthogonal()
		var on_steps: bool = _near_a_step(line, Vector2(b.x, b.z))
		since += run
		if since >= STEPPING_EVERY:
			since = 0.0
			if not on_steps and _rng.randf() < STEPPING_CHANCE:
				var at: Vector2 = Vector2(b.x, b.z) + side * _rng.randf_range(-0.55, 0.55)
				var size: float = _rng.randf_range(STEPPING_SIZE.x, STEPPING_SIZE.y)
				var thick: float = size * _rng.randf_range(0.25, 0.4)
				var height: float = _height(at, b.y)
				var stone_basis: Basis = Basis(Vector3.UP, _rng.randf() * TAU) \
						* Basis(Vector3.RIGHT, _rng.randf_range(-0.05, 0.05)) \
						* Basis.from_scale(Vector3(size, thick, size * _rng.randf_range(0.6, 1.0)))
				var tint: Color = _tint()
				if stepping_stones:
					flats.append(Transform3D(stone_basis,
							Vector3(at.x, height + STEPPING_PROUD, at.y)))
					flat_tints.append(tint)
		# Pebbles and grit, thicker along the edges than in the middle.
		var count: int = _poisson(PEBBLES_PER_METRE * run)
		for k: int in count:
			var out: float = _rng.randf_range(-PEBBLE_OUT, PEBBLE_OUT)
			# Kicked to the sides: more of them past the walkway's edge.
			if absf(out) < 0.5 and _rng.randf() < 0.6:
				out = signf(out + 0.001) * _rng.randf_range(0.6, PEBBLE_OUT)
			if on_steps and absf(out) < step_width * 0.5:
				continue
			var share: float = _rng.randf()
			var at: Vector2 = Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), share) + side * out
			var size: float = lerpf(PEBBLE_SIZE.x, PEBBLE_SIZE.y, pow(_rng.randf(), 2.5))
			var height: float = _height(at, lerpf(a.y, b.y, share))
			if absf(height - lerpf(a.y, b.y, share)) > PEBBLE_LEVEL:
				continue
			var stone_basis: Basis = Basis(Vector3.UP, _rng.randf() * TAU) \
					* Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3)) \
					* Basis.from_scale(Vector3(size, size * _rng.randf_range(0.5, 0.9),
					size * _rng.randf_range(0.6, 1.0)))
			pebbles.append(Transform3D(stone_basis, Vector3(at.x, height + size * 0.35, at.y)))
			pebble_tints.append(_tint())


func _near_a_step(line: PathLine, at: Vector2) -> bool:
	for step: Vector4 in line.steps:
		if Vector2(step.x, step.z).distance_squared_to(at) < 0.36:
			return true
	return false


## The ground's height at [param at]; without a ground, [param fallback] (the
## path's own height there).
func _height(at: Vector2, fallback: float) -> float:
	if ground.is_valid():
		var h: float = ground.call(at.x, at.y)
		if not is_nan(h):
			return h
	return fallback


func _tint() -> Color:
	var v: float = _rng.randf_range(0.85, 1.12)
	var warm: float = _rng.randf_range(-0.04, 0.05)
	return Color(v + warm, v, v - warm)


func _poisson(mean: float) -> int:
	var count: int = int(mean)
	if _rng.randf() < mean - count:
		count += 1
	return count


## One MultiMesh of [param spots], each one of the shapes of [param kind]
## ([constant StoneMesh.SLAB] or [constant StoneMesh.PEBBLE]):
## a MultiMesh a shape, under a node named [param title].
func _add(title: String, spots: Array[Transform3D], tints: PackedColorArray,
		stone_material: Material, seed_base: int, kind: Dictionary) -> void:
	# Filter after all random draws, retaining the original shape index for
	# each remaining stone. Changing a bridge must not reshuffle the trail.
	var landings: Array[Node] = []
	if is_inside_tree() and title != "Steps":
		landings = get_tree().get_nodes_in_group(&"path_landing")
	placed[title] = []
	var group: Node3D = Node3D.new()
	group.name = title
	add_child(group)
	var by_shape: Array[Array] = []
	for k: int in SHAPES:
		by_shape.append([])
	for i: int in spots.size():
		if on_landing(spots[i].origin, landings, 0.3):
			continue
		placed[title].append(spots[i])
		(by_shape[i % SHAPES] as Array).append(i)
	for k: int in SHAPES:
		var picked: Array = by_shape[k]
		if picked.is_empty():
			continue
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = StoneMesh.build(seed_base + k, kind)
		multi.instance_count = picked.size()
		var slab: TriangleMesh = null
		if kind == StoneMesh.SLAB and not Engine.is_editor_hint():
			slab = multi.mesh.generate_triangle_mesh()
		for n: int in picked.size():
			var index: int = picked[n]
			multi.set_instance_transform(n, spots[index])
			if slab != null:
				_index_slab(slab, spots[index], multi.mesh.get_aabb())
			multi.set_instance_custom_data(n, tints[index])
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.name = "%s%d" % [title, k]
		instance.multimesh = multi
		instance.material_override = stone_material
		# The pebbles and stepping stones are small enough that the player
		# may do without their shadows (#714).
		if title != "Steps":
			instance.add_to_group(PictureDetail.SMALL_STONES_GROUP)
			instance.cast_shadow = PictureDetail.stone_casting()
		PictureDetail.draw_stones(instance, StoneMesh.size_of(kind))
		group.add_child(instance)
