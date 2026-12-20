@tool
class_name IslandGrass
extends Node3D
## The near grass carpet on the home island (#281): dense short blades and
## clumps of wildflowers on the grass, thickest round the camera and thinning
## out to nothing by [member fade_gone] metres, swaying in the shared wind.
## From the sea the terrain's painted grass is enough; close up, this is what
## makes it a meadow.
##
## Since #319 it is drawn blade by blade ([code]shaders/meadow_grass.gdshader[/code]):
## each tuft is a small patch of ground with [member tuft_blades] blades whose
## roots are scattered across it, and the shader shapes every blade on the
## GPU (clumps, curve, wind, the player pushing through, light and colour).
## The CPU only places the patches, as before.
##
## How it works: the island is cut into [constant CHUNK]-metre squares. Each
## square near the camera gets its tufts once (where, how big, which way they
## face, all from the square's own seed, so the same square always grows the
## same grass) and draws them as two [MultiMesh]es, blades and flowers. How
## thick the grass is anywhere comes from the painted ground (#330): grass or meadow only; none on the
## paths, rock, shingle or steep ground, nor round the cottages or the lamps. Squares that fall out of reach are freed.
##
## Every tuft has its own number from 0 to 1 (its "rank"), and a square's
## tufts are stored lowest rank first. Further out the carpet is thinner: a
## square draws only the tufts whose rank is below how thick the carpet is at
## its nearest corner ([member MultiMesh.visible_instance_count]), and the
## shader hides the rest tuft by tuft as the exact distance grows, shrinking
## each into the ground as it goes, so the carpet fades instead of ending at a
## line.
##
## Growing a square is slow (#669): every spot is weighed against the painted
## ground, the paths, the clearings and the trees' shade. So the camera's
## [method _process] grows squares a row at a time, within
## [constant GROW_BUDGET_USEC] a frame, nearest first, and remembers what each
## grew. Only a square that would show thick grass straight away (after a cut,
## or on arriving) is grown at once. Walking, new squares come in at the far
## edge, where the carpet has faded to nothing, so the budget keeps ahead.

## A square's side, in metres.
const CHUNK: float = 8.0
## The group every [IslandGrass] is in, so a [GrassPath] or [GrassClearing]
## can tell it to grow again when it changes.
const GROUP: StringName = &"island_grass"
## The seed every square's own seed is made from.
const SEED: int = 281
## How long the camera's carpet may spend growing squares in one frame, in
## microseconds (a row can run over it by one row's worth).
const GROW_BUDGET_USEC: int = 1500
## A missing square at least this thick at its nearest point is grown at once,
## whatever the budget: it would otherwise show as a bare patch.
const URGENT: float = 0.5
## How far the camera can move, across the ground, before the squares wanted
## and how thick each is are worked out again (metres).
const STILL: float = 0.25
## The most tufts drawn at once, anywhere: the carpet's budget.
const BUDGET: int = 70000
## How many rank steps a square's tufts are sorted into.
const RANKS: int = 16
## How far past its patch a blade can reach, in metres (tall, leaning over in
## a gale): the patch mesh's bounds, so it isn't culled while it shows.
const REACH: float = 0.9
## The group of what pushes the grass aside: the player ([constant Player3D.GROUP],
## kept as its own name here so tools that load the island alone don't need
## the player's script; a test keeps them the same).
const PUSHER_GROUP: StringName = &"player"
## The texture slots grass grows on: the grass itself, and the meadow (which
## looks the same, and is where plants are scattered, #330).
const GRASS: int = 0
const MEADOW: int = 7
## The groups whose members grass keeps clear of.
const LAMP_GROUP: StringName = &"lamp"
const LANDING_GROUP: StringName = &"jetty_landing"
const BED_GROUP: StringName = &"herb_bed"
const COTTAGE_GROUP: StringName = &"cottage"
## Where the carpet is thick: ground steeper than SLOPE.x degrees thins and
## is bare by SLOPE.y; below SEA_CLEAR.x metres it's bare, full by .y.
const SLOPE: Vector2 = Vector2(40.0, 56.0)
const SEA_CLEAR: Vector2 = Vector2(1.0, 1.4)
## What a pressed-grass path's blades are tinted towards: pale and cool.
const PALE_TIP: Color = Color(0.82, 0.9, 0.78)
## What blades under tree crowns are tinted towards: deep and cool (#655).
const SHADE_TIP: Color = Color(0.2, 0.3, 0.22)
## Distance from the path centre where a tuft reaches its untrimmed height.
const FULL_VERGE: float = 2.45
## How far grass keeps from a path's middle (bare to full), a lamp's post and
## a cottage's middle, in metres.
const PATH_CLEAR: Vector2 = Vector2(1.0, 1.45)
const LAMP_CLEAR: Vector2 = Vector2(0.75, 1.1)
const COTTAGE_CLEAR: Vector2 = Vector2(3.6, 4.6)
## How far past a clearer's fade a yard's grass is still softened, in metres.
const YARD_REACH: float = 1.85

## Where the ground's heights and colours are read from.
@export var terrain: Terrain3D = null
## Whether the carpet grows at all.
@export var enabled: bool = true
## The middle of the island (x, z): the grass is greener the nearer it.
@export var centre: Vector2 = Vector2(0.0, 70.0)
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
## How many blades a tuft (a patch of ground [member spacing] across) has.
@export var tuft_blades: int = 30
## How many pieces a blade is bent from: more is smoother, 1 is a triangle.
@export var blade_segments: int = 4
## The blades' colours, before the ground's own tint: deep at the root, the
## body, and the tips, which drift between lush and dry in broad patches;
## [member sheen_color] is the tips under a gust.
@export var root_color: Color = Color(0.2, 0.26, 0.09)
@export var body_color: Color = Color(0.42, 0.52, 0.18)
@export var tip_lush: Color = Color(0.72, 0.78, 0.3)
@export var tip_dry: Color = Color(0.9, 0.78, 0.38)
@export var sheen_color: Color = Color(0.86, 0.85, 0.55)
## A blade's height in metres (before each tuft's own size) and half its
## width at the root.
@export var blade_height: float = 0.4
@export var blade_width: float = 0.017
## How far a tip leans over, as a share of the blade's height.
@export var blade_bend: float = 0.35
## The clumps blades grow in, in metres across.
@export var clump_size: float = 0.7
## How far from the player blades lean aside, in metres (0: they don't).
@export var push_radius: float = 0.8
## The chance a cell grows a flower clump rather than grass, outside and
## inside a patch of flowers.
@export var flower_chance: Vector2 = Vector2(0.01, 0.2)
## The flowers' colours: cream, pink, white, buttercup, thrift and lilac.
@export var flower_colors: PackedColorArray = PackedColorArray([
	Color(0.84, 0.79, 0.63), Color(0.73, 0.51, 0.51), Color(0.9, 0.88, 0.82),
	Color(0.86, 0.72, 0.3), Color(0.8, 0.5, 0.62), Color(0.62, 0.52, 0.74),
])

@export_group("Under trees")
## How much of the grass is gone, how much shorter it is and how far it is
## tinted deep and cool, at full shade under a tree's crown (#655). Out in the
## open, none of these apply.
@export_range(0.0, 1.0, 0.01) var shade_thins: float = 0.6
@export_range(0.0, 1.0, 0.01) var shade_shortens: float = 0.5
@export_range(0.0, 1.0, 0.01) var shade_darkens: float = 0.6
@export_group("")

## Whether the grass grows round the camera by itself, every frame. Tests
## turn it off (#333): it cost about 40 ms a frame with nothing drawn, in
## every test on the home island. The grass's own tests call [method update]
## themselves.
static var grows_by_itself: bool = true
## The squares grown so far, by their place on the grid.
var chunks: Dictionary[Vector2i, Chunk] = {}

var _clearers: PackedVector4Array = PackedVector4Array()
var _fields: Array[Rect2] = []
var _clearers_built: bool = false
var _paths: Array[GrassPath] = []
var _shades: Array[Node] = []
var _clearings: Array[GrassClearing] = []
var _modifiers_built: bool = false
var _blade_mesh: ArrayMesh = null
var _flower_mesh: ArrayMesh = null
var _blade_material: ShaderMaterial = null
var _flower_material: ShaderMaterial = null
var _pusher: Node3D = null
var _trail: Vector3 = Vector3.INF
## What each square grew, by its place, so walking back costs nothing.
var _grown: Dictionary[Vector2i, Growth] = {}
## Whether each square has any grass at all (the painted ground never changes
## while the game runs).
var _has_grass: Dictionary[Vector2i, bool] = {}
## The square being grown a row at a time, if any.
var _sprout: Sprout = null
## The squares wanted round where the camera last moved to, nearest first.
var _wanted: Array[Vector2i] = []
## Where the camera was when [member _wanted] was worked out.
var _tended_at: Vector3 = Vector3.INF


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


## A square part grown: the rows grown so far and where its seed has got to.
class Sprout extends RefCounted:
	var cell: Vector2i = Vector2i.ZERO
	var rng: RandomNumberGenerator = null
	var grown: Growth = null
	var row: int = 0
	var per_side: int = 0
	var nearby: Nearby = null


## The things that can change the grass in one square, found once for it, so
## each spot asks only those (#669). Leaving out the rest changes nothing.
class Nearby extends RefCounted:
	var clearers: PackedVector4Array = PackedVector4Array()
	var fields: Array[Rect2] = []
	var paths: Array[GrassPath] = []
	var clearings: Array[GrassClearing] = []


## What grows in one square, before it is drawn: per tuft its place and turn
## and size, its rank and the ground's tint there, lowest rank first.
class Growth extends RefCounted:
	var blades: Array[Transform3D] = []
	var blade_ranks: PackedFloat32Array = PackedFloat32Array()
	var blade_tints: PackedColorArray = PackedColorArray()
	## How green each tuft's tips are (0 dry gold, 1 green).
	var blade_greens: PackedFloat32Array = PackedFloat32Array()
	## The ground's slope under each tuft: its rise per metre along x and z.
	var blade_slopes: PackedVector2Array = PackedVector2Array()
	var flowers: Array[Transform3D] = []
	var flower_ranks: PackedFloat32Array = PackedFloat32Array()
	var flower_tints: PackedColorArray = PackedColorArray()
	var flower_slopes: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	# It grows round the camera: the capture tool keeps nodes in this group
	# running while it freezes the game (tools/capture/capture.gd).
	add_to_group(&"follows_camera")
	add_to_group(GROUP)
	_blade_mesh = patch_mesh(tuft_blades, spacing * 2.2, blade_segments, false)
	_flower_mesh = patch_mesh(4, spacing * 0.8, 3, true)
	_blade_material = _material(false)
	_flower_material = _material(true)


func _process(delta: float) -> void:
	if not enabled or not grows_by_itself or terrain == null:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		tend(camera.global_position, GROW_BUDGET_USEC)
	if _pusher == null or not is_instance_valid(_pusher):
		_pusher = get_tree().get_first_node_in_group(PUSHER_GROUP) as Node3D
	if _pusher == null or not _pusher.is_visible_in_tree():
		if _trail.is_finite():
			push_from(Vector3.DOWN * 10000.0)
			_trail = Vector3.INF
		return
	var at: Vector3 = _pusher.global_position
	if _trail.distance_squared_to(at) > 4.0:
		_trail = at
	var tail: Vector3 = (_trail - at).limit_length(0.85) * exp(-6.0 * delta)
	_trail = at + tail
	push_from(at, tail)


## Has the blades lean away from [param at] (a foot on the ground), within
## [member push_radius] metres.
func push_from(at: Vector3, tail: Vector3 = Vector3.ZERO) -> void:
	for material: ShaderMaterial in [_blade_material, _flower_material]:
		material.set_shader_parameter(&"push_at", at)
		material.set_shader_parameter(&"push_tail", tail)


## Grows the squares in reach of [param at] (at most [param most] new ones,
## the nearest first; -1 grows them all), frees those out of reach, and sets
## how much of each square is drawn.
func update(at: Vector3, most: int = -1) -> void:
	# The camera's carpet works out its squares afresh after this.
	_tended_at = Vector3.INF
	var wanted: Array[Vector2i] = squares_near(at)
	_free_out_of_reach(at)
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


## What the camera's carpet does each frame: works out the squares wanted
## round [param at] once the camera has moved [constant STILL] metres, grows
## at once any missing square thick enough to show, then grows the rest a
## row at a time, nearest first, for up to [param budget_usec] microseconds
## (at least one row a call).
## Squares grown before come back from memory.
func tend(at: Vector3, budget_usec: int) -> void:
	var deadline: int = Time.get_ticks_usec() + budget_usec
	var flat: Vector2 = Vector2(at.x, at.z)
	var moved: bool = not _tended_at.is_finite() \
			or flat.distance_to(Vector2(_tended_at.x, _tended_at.z)) >= STILL
	if moved:
		_tended_at = at
		_wanted = squares_near(at)
		_free_out_of_reach(at)
		if _sprout != null and not _wanted.has(_sprout.cell):
			_sprout = null
		for cell: Vector2i in chunks:
			_thin(chunks[cell], at, STILL)
		for cell: Vector2i in _wanted:
			if not chunks.has(cell) and _square_thickness(cell, at, STILL) >= URGENT:
				_settle(cell, at)
	# At least one step a call, so a slow machine still gets there.
	while true:
		if _sprout == null:
			var next: Vector2i = Vector2i.ZERO
			var found: bool = false
			for cell: Vector2i in _wanted:
				if not chunks.has(cell):
					next = cell
					found = true
					break
			if not found:
				return
			if _grown.has(next):
				_settle(next, at)
			else:
				_sprout = _sprout_at(next)
		elif _grow_row(_sprout):
			_grown[_sprout.cell] = _ripen(_sprout)
			_settle(_sprout.cell, at)
		if Time.get_ticks_usec() >= deadline:
			return


## The squares within [member fade_gone] of [param at] that have any grass,
## the nearest first.
func squares_near(at: Vector3) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if terrain == null:
		return found
	var reach: int = ceili(fade_gone / CHUNK)
	var middle: Vector2i = Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK))
	for j: int in range(-reach, reach + 1):
		for i: int in range(-reach, reach + 1):
			var cell: Vector2i = middle + Vector2i(i, j)
			var near: float = _nearest(cell, at)
			if near > fade_gone or near + CHUNK * sqrt(2.0) < fade_in.x:
				continue
			if not _has_grass.has(cell):
				_has_grass[cell] = _any_grass(Rect2(Vector2(cell) * CHUNK, Vector2.ONE * CHUNK))
			if not _has_grass[cell]:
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
	var sprout: Sprout = _sprout_at(cell)
	while not _grow_row(sprout):
		pass
	return _ripen(sprout)


## A square ready to grow from its first row.
func _sprout_at(cell: Vector2i) -> Sprout:
	var sprout: Sprout = Sprout.new()
	sprout.cell = cell
	sprout.grown = Growth.new()
	sprout.rng = RandomNumberGenerator.new()
	sprout.rng.seed = hash(Vector3i(cell.x, cell.y, SEED))
	sprout.per_side = roundi(CHUNK / spacing)
	# A square's spots reach per_side * spacing, a little past CHUNK when the
	# spacing doesn't divide it.
	var across: float = maxf(CHUNK, sprout.per_side * spacing)
	sprout.nearby = _nearby(Rect2(Vector2(cell) * CHUNK, Vector2.ONE * across))
	return sprout


## Grows [param sprout]'s next row of spots; true once it has grown them all.
func _grow_row(sprout: Sprout) -> bool:
	if sprout.row >= sprout.per_side:
		return true
	var grown: Growth = sprout.grown
	var rng: RandomNumberGenerator = sprout.rng
	var nearby: Nearby = sprout.nearby
	var corner: Vector2 = Vector2(sprout.cell) * CHUNK
	var j: int = sprout.row
	for i: int in sprout.per_side:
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
		# Each factor below can only thin the grass, so a spot the draw has
		# already left bare is left before the slower questions (#669).
		var cover: Vector2 = _cover(at.x, at.y, keep, nearby)
		if keep >= cover.x:
			continue
		# Pressed-grass paths (#643): less, shorter, paler grass, and its flowers.
		var pressed: Vector4 = _pressed(at, float(hue & 1023) / 1024.0, nearby)
		# Under a tree's crown (#655): thinner, shorter and cooler.
		var shaded: float = _shade(at)
		var thick: float = cover.x * pressed.x * (1.0 - shaded * shade_thins)
		if keep >= thick:
			continue
		var ground: float = GroundSnap.height_at(terrain, at.x, at.y)
		if is_nan(ground):
			continue
		var tall: float = lerpf(0.7, 1.3, size) * lerpf(0.75, 1.0, thick) * _lushness(at)
		# Leave variation between tufts, even across a well-used verge.
		tall *= cover.y * pressed.y * (1.0 - shaded * shade_shortens)
		var tuft_basis: Basis = Basis(Vector3.UP, turn).scaled(
				Vector3(lerpf(0.85, 1.2, size), tall,
				lerpf(0.85, 1.2, size)))
		var place: Transform3D = Transform3D(tuft_basis, Vector3(at.x, ground - 0.02, at.y))
		var slope: Vector2 = _slope(at)
		if pick < _flower_odds(at) * pressed.z:
			grown.flowers.append(place)
			grown.flower_ranks.append(rank)
			grown.flower_tints.append(flower_colors[hue % flower_colors.size()])
			grown.flower_slopes.append(slope)
		else:
			grown.blades.append(place)
			grown.blade_ranks.append(rank)
			grown.blade_tints.append(_tint(at).lerp(PALE_TIP, pressed.w).lerp(
					SHADE_TIP, shaded * shade_darkens))
			grown.blade_greens.append(_greenness(at))
			grown.blade_slopes.append(slope)
	sprout.row += 1
	return sprout.row >= sprout.per_side


## [param sprout]'s growth once every row is grown, in rank order.
func _ripen(sprout: Sprout) -> Growth:
	var grown: Growth = sprout.grown
	_by_rank(grown, false)
	_by_rank(grown, true)
	return grown


## A patch of ground [param across] metres wide with [param count] blades
## whose roots are scattered over it, each [param segments] pieces long
## (meadow_grass.gdshader shapes them). With [param heads], each blade is a
## stem with a round bloom on top. Per vertex, CUSTOM0 is (side -1 to 1, how
## far up 0 to 1, root x, root z); a bloom's vertices have UV2.x 1 and their
## place on the bloom in (UV.x, UV2.y, UV.y) metres. The vertices themselves
## only rough out where the blades stand: the mesh's own bounds are set to
## cover a tall blade leaning over in a gale, so a patch at the edge of the
## screen isn't culled while its blades still show.
static func patch_mesh(count: int, across: float, segments: int, heads: bool) -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array()
	var customs: PackedFloat32Array = PackedFloat32Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2s: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3190 + count * 7 + segments + (1 if heads else 0)
	var pieces: int = maxi(segments, 1)
	for blade: int in count:
		var root: Vector2 = Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * across
		var first: int = points.size()
		# Two vertices (either side) at each height but the tip, a point.
		for k: int in pieces:
			var up: float = pow(float(k) / pieces, 0.85)
			for side: float in [-1.0, 1.0]:
				_add_vertex(points, customs, uvs, uv2s, root, Vector4(side, up, 0.0, 0.0))
		_add_vertex(points, customs, uvs, uv2s, root, Vector4(0.0, 1.0, 0.0, 0.0))
		for k: int in pieces - 1:
			var low: int = first + k * 2
			indices.append_array([low, low + 1, low + 2, low + 1, low + 3, low + 2])
		var last: int = first + (pieces - 1) * 2
		indices.append_array([last, last + 1, last + 2])
		if heads:
			_add_bloom(points, customs, uvs, uv2s, indices, root, rng)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = customs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	var format: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	var reach: float = across * 0.5 + REACH
	mesh.custom_aabb = AABB(Vector3(-reach, -REACH, -reach), Vector3(reach * 2.0, REACH * 3.0, reach * 2.0))
	return mesh


## A round bloom at a stem's tip: a little dome of petals round a raised
## middle, 5 to 7 centimetres across.
static func _add_bloom(points: PackedVector3Array, customs: PackedFloat32Array,
		uvs: PackedVector2Array, uv2s: PackedVector2Array, indices: PackedInt32Array,
		root: Vector2, rng: RandomNumberGenerator) -> void:
	var radius: float = rng.randf_range(0.026, 0.036)
	var middle: int = points.size()
	var rim: int = 10
	var places: Array[Vector3] = [Vector3(0.0, radius * 0.45, 0.0)]
	for k: int in rim:
		var angle: float = TAU * k / rim
		# Petals: the rim goes in and out a little.
		var out: float = radius * (1.0 if k % 2 == 0 else 0.8)
		places.append(Vector3(cos(angle) * out, -radius * 0.1, sin(angle) * out))
	for place: Vector3 in places:
		_add_vertex(points, customs, uvs, uv2s, root, Vector4(0.0, 1.0, 1.0, 0.0), place)
	for k: int in rim:
		indices.append_array([middle, middle + 1 + k, middle + 1 + (k + 1) % rim])


## One vertex of a patch: [param at] is (side, how far up, 1 for a bloom, 0)
## and [param bloom] its place on a bloom.
static func _add_vertex(points: PackedVector3Array, customs: PackedFloat32Array,
		uvs: PackedVector2Array, uv2s: PackedVector2Array, root: Vector2, at: Vector4,
		bloom: Vector3 = Vector3.ZERO) -> void:
	points.append(Vector3(root.x, at.y * 0.4, root.y))
	customs.append_array([at.x, at.y, root.x, root.y])
	uvs.append(Vector2(bloom.x, bloom.z))
	uv2s.append(Vector2(at.z, bloom.y))


## Puts [param grown]'s tufts (or, with [param flowers], its flower clumps)
## in order of rank step, lowest first: a counting sort, so within a step they
## keep the order they grew in.
static func _by_rank(grown: Growth, flowers: bool) -> void:
	var places: Array[Transform3D] = grown.flowers if flowers else grown.blades
	var ranks: PackedFloat32Array = grown.flower_ranks if flowers else grown.blade_ranks
	var tints: PackedColorArray = grown.flower_tints if flowers else grown.blade_tints
	var greens: PackedFloat32Array = PackedFloat32Array() if flowers else grown.blade_greens
	var slopes: PackedVector2Array = grown.flower_slopes if flowers else grown.blade_slopes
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
	var sorted_slopes: PackedVector2Array = PackedVector2Array()
	sorted_slopes.resize(slopes.size())
	for i: int in count:
		var to: int = starts[steps[i]]
		starts[steps[i]] += 1
		sorted_places[to] = places[i]
		sorted_ranks[to] = ranks[i]
		sorted_tints[to] = tints[i]
		if not greens.is_empty():
			sorted_greens[to] = greens[i]
		if not slopes.is_empty():
			sorted_slopes[to] = slopes[i]
	if flowers:
		grown.flowers = sorted_places
		grown.flower_ranks = sorted_ranks
		grown.flower_tints = sorted_tints
		grown.flower_slopes = sorted_slopes
	else:
		grown.blades = sorted_places
		grown.blade_ranks = sorted_ranks
		grown.blade_tints = sorted_tints
		grown.blade_greens = sorted_greens
		grown.blade_slopes = sorted_slopes


func _grow(cell: Vector2i) -> Chunk:
	var chunk: Chunk = Chunk.new()
	chunk.cell = cell
	if not _grown.has(cell):
		_grown[cell] = growth(cell)
	var grown: Growth = _grown[cell]
	if not grown.blades.is_empty():
		chunk.blades = _draw(grown.blades, grown.blade_ranks, grown.blade_tints, grown.blade_greens,
				grown.blade_slopes, _blade_mesh, _blade_material, "Blades_%d_%d" % [cell.x, cell.y])
		chunk.blade_marks = _marks(grown.blade_ranks)
	if not grown.flowers.is_empty():
		chunk.flowers = _draw(grown.flowers, grown.flower_ranks, grown.flower_tints,
				PackedFloat32Array(), grown.flower_slopes, _flower_mesh, _flower_material,
				"Flowers_%d_%d" % [cell.x, cell.y])
		chunk.flower_marks = _marks(grown.flower_ranks)
	return chunk


func _draw(places: Array[Transform3D], ranks: PackedFloat32Array, tints: PackedColorArray,
		greens: PackedFloat32Array, slopes: PackedVector2Array, mesh: Mesh, material: Material,
		title: String) -> MultiMeshInstance3D:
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
		var slope: Vector2 = slopes[i] if i < slopes.size() else Vector2.ZERO
		multi.set_instance_custom_data(i, Color(ranks[i], green, slope.x, slope.y))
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
func _thin(chunk: Chunk, at: Vector3, slack: float = 0.0) -> void:
	var thick: float = _square_thickness(chunk.cell, at, slack)
	var step: int = clampi(ceili(thick * RANKS), 0, RANKS)
	if chunk.blades != null:
		chunk.blades.multimesh.visible_instance_count = chunk.blade_marks[step]
	if chunk.flowers != null:
		chunk.flowers.multimesh.visible_instance_count = chunk.flower_marks[step]


## How thick the carpet is anywhere in the square at [param cell], seen from
## [param at] or from anywhere up to [param slack] metres from it, so a camera
## that has crept nearer since never finds a square thinner than it should be.
func _square_thickness(cell: Vector2i, at: Vector3, slack: float = 0.0) -> float:
	var near: float = maxf(_nearest(cell, at) - slack, 0.0)
	var thick: float = thickness_at(near)
	if fade_in.y > 0.0:
		# A far layer is thickest at fade_in.y, which may lie inside the square.
		var far: float = near + CHUNK * sqrt(2.0) + slack * 2.0
		thick = maxf(thick, thickness_at(clampf(fade_in.y, near, far)))
	return thick


## Grows [param cell] now (from memory if it grew before), and draws it as
## thick as it is seen from [param at].
func _settle(cell: Vector2i, at: Vector3) -> void:
	if _sprout != null and _sprout.cell == cell:
		_sprout = null
	if chunks.has(cell):
		_free_chunk(chunks[cell])
	chunks[cell] = _grow(cell)
	_thin(chunks[cell], at, STILL)


## Frees the squares now out of reach of [param at].
func _free_out_of_reach(at: Vector3) -> void:
	var gone: Array[Vector2i] = []
	for cell: Vector2i in chunks:
		var near: float = _nearest(cell, at)
		if near > fade_gone + CHUNK * 0.5 or near + CHUNK * sqrt(2.0) < fade_in.x - CHUNK * 0.5:
			gone.append(cell)
	for cell: Vector2i in gone:
		_free_chunk(chunks[cell])
		chunks.erase(cell)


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


## How thick the carpet is at (x, z), 0 to 1, from the painted ground (#330):
## grass only where the ground's base texture is grass or meadow, fading out
## on steep ground and by the sea, and kept clear of the paths, the lamps and
## the cottages.
func density(x: float, z: float) -> float:
	return _cover(x, z).x


## Share of natural height beside a path. The tallest meadow plants
## return to full size farther from the track than the grass carpet.
static func verge_height(distance: float, full_at: float = FULL_VERGE) -> float:
	return lerpf(0.28, 1.0, smoothstep(1.35, full_at, distance))


# Density and relative height share the path lookup and the walk over the
# clearings. Both grass layers use the same ground distances.
# A spot whose thickness falls to [param keep] or below is bare: once it does,
# the rest is skipped (every later step only thins it). [param nearby] narrows
# the clearings to those near its square.
func _cover(x: float, z: float, keep: float = -1.0, nearby: Nearby = null) -> Vector2:
	if terrain == null:
		return Vector2.ZERO
	var at: Vector3 = Vector3(x, 0.0, z)
	var id: int = terrain.data.get_control_base_id(at)
	if id != GRASS and id != MEADOW:
		return Vector2.ZERO
	var height: float = GroundSnap.height_at(terrain, x, z)
	if is_nan(height):
		return Vector2.ZERO
	var thick: float = smoothstep(SEA_CLEAR.x, SEA_CLEAR.y, height)
	var normal: Vector3 = terrain.data.get_normal(at)
	if not is_nan(normal.x):
		thick *= 1.0 - smoothstep(SLOPE.x, SLOPE.y, rad_to_deg(acos(clampf(normal.y, -1.0, 1.0))))
	if thick <= 0.0 or thick <= keep:
		return Vector2.ZERO
	var verge: float = 1.0
	if is_inside_tree():
		var path: float = IslandPaths.capped_distance(get_tree(), x, z, FULL_VERGE)
		thick *= _clear(path, PATH_CLEAR)
		if thick <= 0.0 or thick <= keep:
			return Vector2.ZERO
		verge = verge_height(path)
	var edge: float = INF
	var ground: Vector2 = Vector2(x, z)
	for spot: Vector4 in (nearby.clearers if nearby != null else _clearing()):
		var distance: float = Vector2(spot.x, spot.y).distance_to(ground)
		thick *= smoothstep(spot.z, spot.z + spot.w, distance)
		edge = minf(edge, distance - spot.z - spot.w)
	for field: Rect2 in (nearby.fields if nearby != null else _fields):
		if field.has_point(ground):
			return Vector2.ZERO
	thick *= 1.0 - _cleared(ground, nearby)
	if thick <= 0.0 or thick <= keep:
		return Vector2.ZERO
	# A yard still has flowers and soft grass. Overlapping verges take
	# the shorter height once so the junction never becomes a bald patch.
	var yard: float = lerpf(0.42, 1.0, smoothstep(0.38, YARD_REACH, edge))
	return Vector2(clampf(thick, 0.0, 1.0), minf(verge, yard))


## Forgets the lamps, beds, landings and cottages found, so the next question looks again.
func refresh_clearers() -> void:
	_clearers_built = false
	_modifiers_built = false
	_forget_growth()


## Frees every square so it grows again from the current paths and clearings
## (a [GrassPath] or [GrassClearing] was changed or moved).
func regrow() -> void:
	_modifiers_built = false
	for cell: Vector2i in chunks.keys():
		_free_chunk(chunks[cell])
	chunks.clear()
	_forget_growth()


# What grew before was grown round the old paths and clearings.
func _forget_growth() -> void:
	_grown.clear()
	_sprout = null
	_tended_at = Vector3.INF


## What the pressed-grass paths do to a tuft at [param at]: x the share of the
## usual density, y of the height, z the flower multiplier, w how pale (the
## tint is moved that far towards [constant PALE_TIP]). [param luck] is the
## tuft's own 0 to 1 draw.
func _pressed(at: Vector2, luck: float, nearby: Nearby = null) -> Vector4:
	_find_modifiers()
	var kept: Vector4 = Vector4(1.0, 1.0, 1.0, 0.0)
	for path: GrassPath in (nearby.paths if nearby != null else _paths):
		var change: Vector4 = path.change_at(at, luck)
		# A path that doesn't reach here changes nothing (z is 1), so flower
		# boosts and cuts from different paths multiply.
		kept = Vector4(minf(kept.x, change.x), minf(kept.y, change.y), kept.z * change.z,
				maxf(kept.w, change.w))
	return kept


## How shaded the ground at [param at] is by the trees' crowns, 0 to 1: the
## deepest of the canopy shade maps ([CanopyShade]) in the world.
func _shade(at: Vector2) -> float:
	_find_modifiers()
	var deepest: float = 0.0
	for source: Node in _shades:
		if is_instance_valid(source):
			var here: float = source.call(&"shade_at", at)
			deepest = maxf(deepest, here)
	return deepest


## How much of the grass at [param at] a [GrassClearing] keeps off, 0 to 1.
func _cleared(at: Vector2, nearby: Nearby = null) -> float:
	_find_modifiers()
	var cleared: float = 0.0
	for clearing: GrassClearing in (nearby.clearings if nearby != null else _clearings):
		cleared = maxf(cleared, clearing.weight_at(at))
	return cleared


## The clearers, fields, paths and clearings that can reach [param rect]: a
## clearer's fade and the yard's softening reach [constant YARD_REACH] past
## its own ring, so one further off changes nothing.
func _nearby(rect: Rect2) -> Nearby:
	_find_modifiers()
	var found: Nearby = Nearby.new()
	for spot: Vector4 in _clearing():
		var middle: Vector2 = Vector2(spot.x, spot.y)
		var nearest: Vector2 = middle.clamp(rect.position, rect.end)
		if nearest.distance_to(middle) < spot.z + spot.w + YARD_REACH:
			found.clearers.append(spot)
	for field: Rect2 in _fields:
		if field.intersects(rect, true):
			found.fields.append(field)
	for path: GrassPath in _paths:
		if path.reaches(rect):
			found.paths.append(path)
	for clearing: GrassClearing in _clearings:
		if clearing.reaches(rect):
			found.clearings.append(clearing)
	return found


func _find_modifiers() -> void:
	if _modifiers_built or not is_inside_tree():
		return
	_paths.clear()
	_clearings.clear()
	_shades.clear()
	_shades.append_array(get_tree().get_nodes_in_group(CanopyShade.GROUP))
	for node: Node in get_tree().get_nodes_in_group(GrassPath.GROUP):
		if node is GrassPath:
			_paths.append(node as GrassPath)
		elif node is GrassClearing:
			_clearings.append(node as GrassClearing)
	_modifiers_built = true


## The smooth value noise over the ground (0 to 1), for others to wander by.
static func noise_at(p: Vector2) -> float:
	return _noise(p)


## The ground's rise per metre along x and z at (x, z), from its normal, so
## blades scattered across a tuft's patch sit on a bank. Ground steeper than
## 60 degrees (no grass grows there) counts as flat.
func _slope(at: Vector2) -> Vector2:
	var normal: Vector3 = terrain.data.get_normal(Vector3(at.x, 0.0, at.y))
	if is_nan(normal.x) or normal.y < 0.5:
		return Vector2.ZERO
	return Vector2(-normal.x / normal.y, -normal.z / normal.y)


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
	var away: float = smoothstep(45.0, 25.0, at.distance_to(centre))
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
	material.shader = preload("res://shaders/meadow_grass.gdshader")
	# Flowers: thin, straighter stems a little taller than the grass.
	material.set_shader_parameter(&"blade_height", blade_height * (1.3 if heads else 1.0))
	material.set_shader_parameter(&"blade_width", blade_width * (0.45 if heads else 1.0))
	material.set_shader_parameter(&"blade_bend", blade_bend * (0.4 if heads else 1.0))
	material.set_shader_parameter(&"height_jitter", 0.25)
	material.set_shader_parameter(&"clump_size", clump_size)
	material.set_shader_parameter(&"root_color", root_color)
	material.set_shader_parameter(&"body_color", body_color)
	material.set_shader_parameter(&"tip_lush", tip_lush)
	material.set_shader_parameter(&"tip_dry", tip_dry)
	material.set_shader_parameter(&"sheen_color", sheen_color)
	material.set_shader_parameter(&"push_radius", push_radius)
	material.set_shader_parameter(&"push_strength", 0.9 if push_radius > 0.0 else 0.0)
	material.set_shader_parameter(&"fade_full", fade_full)
	material.set_shader_parameter(&"fade_gone", fade_gone)
	material.set_shader_parameter(&"fade_in_from", fade_in.x)
	material.set_shader_parameter(&"fade_in_to", fade_in.y)
	material.set_shader_parameter(&"tint_from_instance", not heads)
	material.set_shader_parameter(&"flower_heads", heads)
	material.set_shader_parameter(&"head_scale", 1.1)
	return material


## 0 up to [param clear].x from something, rising to 1 by [param clear].y.
func _clear(distance: float, clear: Vector2) -> float:
	return smoothstep(clear.x, clear.y, distance)


## Whether anything grows in [param rect] (x, z): the painted ground there
## on a few points across it, without the clearances (a quick yes).
func _any_grass(rect: Rect2) -> bool:
	if terrain == null:
		return false
	for j: int in 5:
		for i: int in 5:
			var at: Vector3 = Vector3(rect.position.x + rect.size.x * i * 0.25, 0.0,
					rect.position.y + rect.size.y * j * 0.25)
			var id: int = terrain.data.get_control_base_id(at)
			if id == GRASS or id == MEADOW:
				return true
	return false


## The things grass keeps clear of, found by group: x, z, how far from their
## middle it is kept clear (z) and the width of the fade out (w).
func _clearing() -> PackedVector4Array:
	if _clearers_built or not is_inside_tree():
		return _clearers
	_clearers = PackedVector4Array()
	for node: Node in get_tree().get_nodes_in_group(LAMP_GROUP):
		var lamp: Node3D = node as Node3D
		if lamp != null:
			_clearers.append(Vector4(lamp.global_position.x, lamp.global_position.z,
					LAMP_CLEAR.x, LAMP_CLEAR.y - LAMP_CLEAR.x))
	for node: Node in get_tree().get_nodes_in_group(COTTAGE_GROUP):
		var cottage: Node3D = node as Node3D
		if cottage != null:
			_clearers.append(Vector4(cottage.global_position.x, cottage.global_position.z,
					COTTAGE_CLEAR.x, COTTAGE_CLEAR.y - COTTAGE_CLEAR.x))
	# Keep the edible leaves readable against soil. Cover the corners of
	# the 0.9 x 1.5 m beds and fade back to meadow beyond the rim.
	for node: Node in get_tree().get_nodes_in_group(BED_GROUP):
		var bed: Node3D = node as Node3D
		if bed != null:
			_clearers.append(Vector4(bed.global_position.x, bed.global_position.z, 0.88, 0.32))
	# Cover the corners of the 2.4 x 1.52 m landing. Fade out into the bank.
	for node: Node in get_tree().get_nodes_in_group(LANDING_GROUP):
		var landing: Node3D = node as Node3D
		if landing != null:
			_clearers.append(Vector4(landing.global_position.x, landing.global_position.z,
					1.43, 0.31))
	# The three level terraces share an east-west footprint, including the working aisle.
	_fields.clear()
	for node: Node in get_tree().get_nodes_in_group(&"crop_field"):
		var centre: Vector3 = (node as Node3D).global_position
		var half: Vector2 = Vector2(3.8, 2.8)
		_fields.append(Rect2(Vector2(centre.x, centre.z) - half, half * 2.0))
	for node: Node in get_tree().get_nodes_in_group(&"watermill"):
		var mill: Node3D = node as Node3D
		var axle: Vector2 = Vector2(mill.global_position.x, mill.global_position.z)
		_fields.append(Rect2(axle - Vector2(3.05, 1.97), Vector2(3.82, 3.74)))
	for node: Node in get_tree().get_nodes_in_group(&"apiary"):
		var yard: Vector3 = (node as Node3D).global_position
		_clearers.append(Vector4(yard.x, yard.z + 0.2, 1.25, 0.64))
	_fields.append_array(IslandMeadow.landing_clearings(get_tree()))
	_clearers_built = true
	return _clearers
