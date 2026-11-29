class_name IslandGrass
extends Node3D
## The near grass carpet on the home island (#281): dense short blades and
## clumps of wildflowers on the grass, thickest round the camera and thinning
## out to nothing by [member fade_gone] metres, swaying in the shared wind
## ([code]shaders/grass_blade.gdshader[/code]). From the sea the terrain's
## painted grass is enough; close up, this is what makes it a meadow.
##
## How it works: the island is cut into [constant CHUNK]-metre squares. Each
## square near the camera gets its tufts once (where, how big, which way they
## face, all from the square's own seed, so the same square always grows the
## same grass) and draws them as two [MultiMesh]es, blades and flowers. How
## thick the grass is anywhere comes from [IslandGrassMap], baked with the
## terrain: none on the paths, rock, shingle or steep ground, round the doors,
## the washing line or the lamps. Squares that fall out of reach are freed.
##
## Every tuft has its own number from 0 to 1 (its "rank"), and a square's
## tufts are stored lowest rank first. Further out the carpet is thinner: a
## square draws only the tufts whose rank is below how thick the carpet is at
## its nearest corner ([member MultiMesh.visible_instance_count]), and the
## shader hides the rest tuft by tuft as the exact distance grows, shrinking
## each into the ground as it goes, so the carpet fades instead of ending at a
## line.

## A square's side, in metres.
const CHUNK: float = 8.0
## The seed every square's own seed is made from.
const SEED: int = 281
## How many squares are grown in one frame, at most.
const GROW_PER_FRAME: int = 4
## The most tufts drawn at once, anywhere: the carpet's budget.
const BUDGET: int = 70000
## How many rank steps a square's tufts are sorted into.
const RANKS: int = 16

## Where the ground's heights and colours are read from.
@export var terrain: Terrain3D = null
## Whether the carpet grows at all.
@export var enabled: bool = true
## Metres from the camera: a full carpet out to [member fade_full], none from
## [member fade_gone].
@export var fade_full: float = 16.0
@export var fade_gone: float = 38.0
## For a far layer, beyond the near carpet (#281): none nearer than the first
## (metres), full from the second. (0, 0) for the near carpet.
@export var fade_in: Vector2 = Vector2.ZERO
## One tuft (or flower clump) at most in every cell this many metres across.
@export var spacing: float = 0.2
@export_group("Look")
## How many blades a tuft has.
@export var tuft_blades: int = 12
## The blades' colour at the root and the tip, before the ground's own tint.
@export var root_color: Color = Color(0.4, 0.43, 0.22)
@export var tip_color: Color = Color(0.86, 0.8, 0.46)
## A blade's height in metres (before each tuft's own size) and width.
@export var blade_height: float = 0.4
@export var blade_width: float = 0.028
## The chance a cell grows a flower clump rather than grass, outside and
## inside a patch of flowers.
@export var flower_chance: Vector2 = Vector2(0.01, 0.2)
## The flowers' colours: cream, pink, white, buttercup, thrift and lilac.
@export var flower_colors: PackedColorArray = PackedColorArray([
	Color(0.84, 0.79, 0.63), Color(0.73, 0.51, 0.51), Color(0.9, 0.88, 0.82),
	Color(0.86, 0.72, 0.3), Color(0.8, 0.5, 0.62), Color(0.62, 0.52, 0.74),
])

## The squares grown so far, by their place on the grid.
var chunks: Dictionary[Vector2i, Chunk] = {}

var _map: IslandGrassMap = null
var _blade_mesh: ArrayMesh = null
var _flower_mesh: ArrayMesh = null
var _blade_material: ShaderMaterial = null
var _flower_material: ShaderMaterial = null


## One square of the carpet.
class Chunk extends RefCounted:
	var cell: Vector2i = Vector2i.ZERO
	var blades: MultiMeshInstance3D = null
	var flowers: MultiMeshInstance3D = null
	## How many of the square's tufts (and clumps) have a rank below each step
	## (k / [constant IslandGrass.RANKS]), so a thinner square draws the first
	## so many.
	var blade_marks: PackedInt32Array = PackedInt32Array()
	var flower_marks: PackedInt32Array = PackedInt32Array()


## What grows in one square, before it is drawn: per tuft its place and turn
## and size, its rank and the ground's tint there, lowest rank first.
class Growth extends RefCounted:
	var blades: Array[Transform3D] = []
	var blade_ranks: PackedFloat32Array = PackedFloat32Array()
	var blade_tints: PackedColorArray = PackedColorArray()
	## How green each tuft's tips are (0 dry gold, 1 green).
	var blade_greens: PackedFloat32Array = PackedFloat32Array()
	var flowers: Array[Transform3D] = []
	var flower_ranks: PackedFloat32Array = PackedFloat32Array()
	var flower_tints: PackedColorArray = PackedColorArray()


func _ready() -> void:
	_map = IslandGrassMap.load_baked()
	_blade_mesh = tuft_mesh(tuft_blades, blade_height, blade_width, false)
	_flower_mesh = tuft_mesh(6, blade_height * 1.1, blade_width * 0.7, true)
	_blade_material = _material(false)
	_flower_material = _material(true)


func _process(_delta: float) -> void:
	if not enabled or _map == null or terrain == null:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		update(camera.global_position, GROW_PER_FRAME)


## Grows the squares in reach of [param at] (at most [param most] new ones,
## the nearest first; -1 grows them all), frees those out of reach, and sets
## how much of each square is drawn.
func update(at: Vector3, most: int = -1) -> void:
	var wanted: Array[Vector2i] = squares_near(at)
	var gone: Array[Vector2i] = []
	for cell: Vector2i in chunks:
		var near: float = _nearest(cell, at)
		if near > fade_gone + CHUNK * 0.5 or near + CHUNK * sqrt(2.0) < fade_in.x - CHUNK * 0.5:
			gone.append(cell)
	for cell: Vector2i in gone:
		_free_chunk(chunks[cell])
		chunks.erase(cell)
	var grown: int = 0
	for cell: Vector2i in wanted:
		if chunks.has(cell):
			continue
		if most >= 0 and grown >= most:
			break
		chunks[cell] = _grow(cell)
		grown += 1
	for cell: Vector2i in chunks:
		_thin(chunks[cell], at)


## The squares within [member fade_gone] of [param at] that have any grass,
## the nearest first.
func squares_near(at: Vector3) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if _map == null:
		return found
	var reach: int = ceili(fade_gone / CHUNK)
	var middle: Vector2i = Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK))
	for j: int in range(-reach, reach + 1):
		for i: int in range(-reach, reach + 1):
			var cell: Vector2i = middle + Vector2i(i, j)
			var near: float = _nearest(cell, at)
			if near > fade_gone or near + CHUNK * sqrt(2.0) < fade_in.x:
				continue
			if _map.most_in(Rect2(Vector2(cell) * CHUNK, Vector2.ONE * CHUNK)) <= 0.0:
				continue
			found.append(cell)
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _nearest(a, at) < _nearest(b, at))
	return found


## How thick the carpet is [param distance] metres from the camera, 0 to 1:
## the same curve the shader thins it by.
func thickness_at(distance: float) -> float:
	var thick: float = 1.0 - smoothstep(fade_full, fade_gone, distance)
	if fade_in.y > 0.0:
		thick *= smoothstep(fade_in.x, fade_in.y, distance)
	return thick


## How many tufts and clumps are drawn now, in all the squares.
func drawn() -> int:
	var total: int = 0
	for cell: Vector2i in chunks:
		var chunk: Chunk = chunks[cell]
		if chunk.blades != null:
			total += chunk.blades.multimesh.visible_instance_count
		if chunk.flowers != null:
			total += chunk.flowers.multimesh.visible_instance_count
	return total


## What grows in the square at [param cell]: every [constant CELL] metres a
## tuft is tried, kept by the map's density there, jittered, turned and sized
## from the square's own seed.
func growth(cell: Vector2i) -> Growth:
	var grown: Growth = Growth.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cell.x, cell.y, SEED))
	var per_side: int = roundi(CHUNK / spacing)
	var corner: Vector2 = Vector2(cell) * CHUNK
	for j: int in per_side:
		for i: int in per_side:
			# Every draw is made whether the tuft is kept or not, so a square's
			# grass never depends on anything but its own seed.
			var jitter: Vector2 = Vector2(rng.randf(), rng.randf())
			var keep: float = rng.randf()
			var rank: float = rng.randf()
			var turn: float = rng.randf() * TAU
			var size: float = rng.randf()
			var pick: float = rng.randf()
			var hue: int = rng.randi()
			var at: Vector2 = corner + (Vector2(i, j) + jitter) * spacing
			var thick: float = _map.density(at.x, at.y)
			if keep >= thick:
				continue
			var ground: float = terrain.data.get_height(Vector3(at.x, 0.0, at.y))
			if is_nan(ground):
				continue
			var tall: float = lerpf(0.7, 1.3, size) * lerpf(0.75, 1.0, thick) * _lushness(at)
			var basis: Basis = Basis(Vector3.UP, turn).scaled(Vector3(lerpf(0.85, 1.2, size), tall,
					lerpf(0.85, 1.2, size)))
			var place: Transform3D = Transform3D(basis, Vector3(at.x, ground - 0.02, at.y))
			if pick < _flower_odds(at):
				grown.flowers.append(place)
				grown.flower_ranks.append(rank)
				grown.flower_tints.append(flower_colors[hue % flower_colors.size()])
			else:
				grown.blades.append(place)
				grown.blade_ranks.append(rank)
				grown.blade_tints.append(_tint(at))
				grown.blade_greens.append(_greenness(at))
	_by_rank(grown, false)
	_by_rank(grown, true)
	return grown


## A tuft: [param count] blades fanning out from a point, each a tapering
## strip that bends over towards its tip ([GrassPatch]'s shape, finer). UV.y
## runs from the root (0) to the tip (1); with [param heads], each blade is a
## stem with a little flower head on top (UV.x 1 on the head).
static func tuft_mesh(count: int, tall: float, wide: float, heads: bool) -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2810 + count
	for blade: int in count:
		var turn: float = TAU * float(blade) / float(count) + rng.randf_range(-0.4, 0.4)
		var out: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		var side: Vector3 = Vector3(-out.z, 0.0, out.x)
		var height: float = tall * rng.randf_range(0.55, 1.0)
		var lean: float = height * rng.randf_range(0.15, 0.5) * (0.4 if heads else 1.0)
		var root: Vector3 = out * rng.randf_range(0.0, 0.06)
		var middle: Vector3 = root + out * lean * 0.3 + Vector3.UP * height * 0.6
		var tip: Vector3 = root + out * lean + Vector3.UP * height
		var corners: Array[Vector3] = [
			root - side * wide, root + side * wide,
			middle - side * wide * 0.75, middle + side * wide * 0.75,
			tip + (side * wide * 0.4 if heads else Vector3.ZERO),
			tip - (side * wide * 0.4 if heads else Vector3.ZERO),
		]
		var heights: Array[float] = [0.0, 0.0, 0.6, 0.6, 1.0, 1.0]
		var order: Array[int] = [0, 1, 2, 1, 3, 2, 2, 3, 4]
		if heads:
			order.append_array([2, 4, 5])
		for corner: int in order:
			points.append(corners[corner])
			# Lit as if it were the ground it grows from: soft, never black.
			normals.append(Vector3.UP)
			uvs.append(Vector2(0.5, heights[corner]))
		if heads:
			# The flower: a little five-petalled star facing up, tipped a little
			# towards where its stem leans, and a smaller one across it, so it
			# reads as a round bloom from any side.
			var petal: float = rng.randf_range(0.028, 0.042)
			var tilt: Basis = Basis(side.normalized(), rng.randf_range(0.2, 0.6))
			for layer: int in 2:
				var size: float = petal * (1.0 if layer == 0 else 0.6)
				var face: Basis = tilt if layer == 0 else tilt * Basis(out, PI * 0.5)
				var middle_of: Vector3 = tip + Vector3.UP * petal * 0.3
				for k: int in 10:
					var a: float = TAU * k / 10.0
					var b: float = TAU * (k + 1) / 10.0
					# Petal tips stick out, the gaps between them come in.
					var reach_a: float = size * (1.0 if k % 2 == 0 else 0.55)
					var reach_b: float = size * (1.0 if (k + 1) % 2 == 0 else 0.55)
					for corner: Vector3 in [Vector3.ZERO, Vector3(cos(a), 0.0, sin(a)) * reach_a,
							Vector3(cos(b), 0.0, sin(b)) * reach_b]:
						points.append(middle_of + face * corner)
						normals.append(Vector3.UP)
						uvs.append(Vector2(1.0, 1.0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Puts [param grown]'s tufts (or, with [param flowers], its flower clumps)
## in order of rank step, lowest first: a counting sort, so within a step they
## keep the order they grew in.
static func _by_rank(grown: Growth, flowers: bool) -> void:
	var places: Array[Transform3D] = grown.flowers if flowers else grown.blades
	var ranks: PackedFloat32Array = grown.flower_ranks if flowers else grown.blade_ranks
	var tints: PackedColorArray = grown.flower_tints if flowers else grown.blade_tints
	var greens: PackedFloat32Array = PackedFloat32Array() if flowers else grown.blade_greens
	var count: int = places.size()
	var starts: PackedInt32Array = PackedInt32Array()
	starts.resize(RANKS + 1)
	var steps: PackedInt32Array = PackedInt32Array()
	steps.resize(count)
	for i: int in count:
		steps[i] = mini(int(ranks[i] * RANKS), RANKS - 1)
		starts[steps[i] + 1] += 1
	for k: int in RANKS:
		starts[k + 1] += starts[k]
	var sorted_places: Array[Transform3D] = []
	sorted_places.resize(count)
	var sorted_ranks: PackedFloat32Array = PackedFloat32Array()
	sorted_ranks.resize(count)
	var sorted_tints: PackedColorArray = PackedColorArray()
	sorted_tints.resize(count)
	var sorted_greens: PackedFloat32Array = PackedFloat32Array()
	sorted_greens.resize(greens.size())
	for i: int in count:
		var to: int = starts[steps[i]]
		starts[steps[i]] += 1
		sorted_places[to] = places[i]
		sorted_ranks[to] = ranks[i]
		sorted_tints[to] = tints[i]
		if not greens.is_empty():
			sorted_greens[to] = greens[i]
	if flowers:
		grown.flowers = sorted_places
		grown.flower_ranks = sorted_ranks
		grown.flower_tints = sorted_tints
	else:
		grown.blades = sorted_places
		grown.blade_ranks = sorted_ranks
		grown.blade_tints = sorted_tints
		grown.blade_greens = sorted_greens


func _grow(cell: Vector2i) -> Chunk:
	var chunk: Chunk = Chunk.new()
	chunk.cell = cell
	var grown: Growth = growth(cell)
	if not grown.blades.is_empty():
		chunk.blades = _draw(grown.blades, grown.blade_ranks, grown.blade_tints, grown.blade_greens,
				_blade_mesh, _blade_material, "Blades_%d_%d" % [cell.x, cell.y])
		chunk.blade_marks = _marks(grown.blade_ranks)
	if not grown.flowers.is_empty():
		chunk.flowers = _draw(grown.flowers, grown.flower_ranks, grown.flower_tints,
				PackedFloat32Array(), _flower_mesh, _flower_material, "Flowers_%d_%d" % [cell.x, cell.y])
		chunk.flower_marks = _marks(grown.flower_ranks)
	return chunk


func _draw(places: Array[Transform3D], ranks: PackedFloat32Array, tints: PackedColorArray,
		greens: PackedFloat32Array, mesh: Mesh, material: Material, title: String) -> MultiMeshInstance3D:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i: int in places.size():
		multi.set_instance_transform(i, places[i])
		multi.set_instance_color(i, tints[i])
		var green: float = greens[i] if i < greens.size() else 0.0
		multi.set_instance_custom_data(i, Color(ranks[i], green, 0.0, 0.0))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## For each rank step k, how many of [param ranks] (sorted) are below
## (k + 1) / RANKS.
func _marks(ranks: PackedFloat32Array) -> PackedInt32Array:
	var marks: PackedInt32Array = PackedInt32Array()
	marks.resize(RANKS + 1)
	var index: int = 0
	for k: int in RANKS + 1:
		var limit: float = float(k) / RANKS
		while index < ranks.size() and ranks[index] < limit:
			index += 1
		marks[k] = index
	marks[RANKS] = ranks.size()
	return marks


## Draws only as many of the square's tufts as the carpet is thick at its
## nearest point to [param at] (the shader thins the rest by exact distance).
func _thin(chunk: Chunk, at: Vector3) -> void:
	var near: float = _nearest(chunk.cell, at)
	var thick: float = thickness_at(near)
	if fade_in.y > 0.0:
		# A far layer is thickest at fade_in.y, which may lie inside the square.
		var far: float = near + CHUNK * sqrt(2.0)
		thick = maxf(thick, thickness_at(clampf(fade_in.y, near, far)))
	var step: int = clampi(ceili(thick * RANKS), 0, RANKS)
	if chunk.blades != null:
		chunk.blades.multimesh.visible_instance_count = chunk.blade_marks[step]
	if chunk.flowers != null:
		chunk.flowers.multimesh.visible_instance_count = chunk.flower_marks[step]


func _free_chunk(chunk: Chunk) -> void:
	if chunk.blades != null:
		chunk.blades.queue_free()
	if chunk.flowers != null:
		chunk.flowers.queue_free()


## How far the nearest point of the square at [param cell] is from
## [param at], across the ground (x, z).
func _nearest(cell: Vector2i, at: Vector3) -> float:
	var low: Vector2 = Vector2(cell) * CHUNK
	var near: Vector2 = Vector2(clampf(at.x, low.x, low.x + CHUNK), clampf(at.z, low.y, low.y + CHUNK))
	return near.distance_to(Vector2(at.x, at.z))


## The ground's own tint at (x, z) (the terrain's colour map), so the blades
## take on the warm and cool patches the ground is painted with.
func _tint(at: Vector2) -> Color:
	var tint: Color = terrain.data.get_pixel(Terrain3DRegion.TYPE_COLOR, Vector3(at.x, 0.0, at.y))
	if is_nan(tint.r):
		return Color.WHITE
	return Color(tint.r, tint.g, tint.b, 1.0)


## How likely a cell is to grow flowers rather than grass: in patches, from
## a slow noise over the island.
func _flower_odds(at: Vector2) -> float:
	var patch: float = smoothstep(0.55, 0.85, _noise(at * 0.22))
	return lerpf(flower_chance.x, flower_chance.y, patch)


## How green a tuft's tips are, 0 (dry gold) to 1: in broad patches, greener
## higher up the island, where the headlands' salt wind doesn't reach.
func _greenness(at: Vector2) -> float:
	var patch: float = smoothstep(0.25, 0.75, _noise(at * 0.07 + Vector2(-13.0, 52.0)))
	var away: float = smoothstep(45.0, 25.0, at.distance_to(HomeIslandShape.CENTRE))
	return clampf(patch * 0.7 + away * 0.3, 0.0, 1.0)


## Some stretches grow longer grass than others, in broad patches.
func _lushness(at: Vector2) -> float:
	return lerpf(0.8, 1.35, smoothstep(0.3, 0.8, _noise(at * 0.09 + Vector2(31.0, 17.0))))


## A smooth value noise over the ground, 0 to 1.
static func _noise(p: Vector2) -> float:
	var i: Vector2 = p.floor()
	var f: Vector2 = p - i
	var u: Vector2 = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var a: float = _hash2(i)
	var b: float = _hash2(i + Vector2(1.0, 0.0))
	var c: float = _hash2(i + Vector2(0.0, 1.0))
	var d: float = _hash2(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


static func _hash2(p: Vector2) -> float:
	var value: float = sin(p.x * 127.1 + p.y * 311.7) * 43758.5453
	return value - floorf(value)


func _material(heads: bool) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = preload("res://shaders/grass_blade.gdshader")
	material.set_shader_parameter(&"root_color", root_color)
	material.set_shader_parameter(&"tip_color", tip_color)
	material.set_shader_parameter(&"sway", 0.08)
	material.set_shader_parameter(&"glow_through", 0.3)
	material.set_shader_parameter(&"fade_full", fade_full)
	material.set_shader_parameter(&"fade_gone", fade_gone)
	material.set_shader_parameter(&"fade_in_from", fade_in.x)
	material.set_shader_parameter(&"fade_in_to", fade_in.y)
	material.set_shader_parameter(&"tint_from_instance", not heads)
	material.set_shader_parameter(&"flower_heads", heads)
	material.set_shader_parameter(&"lit_as_ground", true)
	return material
