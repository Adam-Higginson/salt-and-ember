@tool
class_name StreamWater
extends Node3D
## The home island's stream (#316): its water, the stones along it and the
## stepping stones where it crosses a path.
## - The water is a ribbon laid along the stream's course
##   ([member course]) just above its bed, from the
##   spring to the shore, as wide as the stream is there, drawn by
##   [code]stream_water.gdshader[/code]. It never climbs: it lies level over
##   each pool and falls at the pool's head, where it is drawn as white water.
## - Round stones stand half sunk along both banks, with a few in the water.
## - Where it crosses a path the walkway dips into a shallow ford, and flat
##   stepping stones stand in it along the path.
## The same every run (seeded). It is looks only: you walk through it.

const SpillwayRocks = preload("res://scripts/terrain/spillway_rocks.gd")
const SHADER: Shader = preload("res://shaders/stream_water.gdshader")
## How far apart the ribbon's cross-pieces are, in metres.
const STEP: float = 0.125
## How many points across the ribbon has.
const ACROSS: int = 21
## How deep the water lies over the bed, and how far past the bed's edge the
## ribbon reaches (it thins to nothing where it meets the bank), in metres.
const DEPTH: float = 0.28
const PAST_BED: float = 0.45
## How deep it runs down a fall: thick, because steep ground is rough (the
## terrain's own triangles, and the stones it raises near the camera, stand
## well clear of the smooth height worked out for it), and thin water there
## showed only as a strip down the middle.
const FALL_DEPTH: float = 0.34
## An edge of the water lies no higher than this above the ground under it,
## so it always ends in the bank, never in the air.
const EDGE_OVER: float = -0.02
## The water ends where its bed is this high above the sea (it runs out over
## the wet shelf below the last cliff, and spills off the edge of that).
const SHORE: float = -0.1
## It fades in over this many metres from the spring.
const SPRING_FADE: float = 0.6
## Water falling this steeply (rise over run) is white water.
const FALL_SLOPE: Vector2 = Vector2(0.3, 1.1)
## Bank stones: how likely one stands on each side at each cross-piece, how
## big (metres across), and how far out from the bed's edge.
const BANK_CHANCE: float = 0.08
const BANK_SIZE: Vector2 = Vector2(0.16, 0.46)
const BANK_OUT: Vector2 = Vector2(0.1, 0.65)
## Rocks standing in the water: how likely at each cross-piece, and how big.
const ROCK_CHANCE: float = 0.01
const ROCK_SIZE: Vector2 = Vector2(0.3, 0.6)
## No stone within this of a path's middle (the stepping stones go there).
const PATH_CLEAR: float = 1.4
## Stepping stones: how far apart along the path, and how far from the
## stream's middle they reach past its bed.
const STEPPING_EVERY: float = 0.75
const STEPPING_PAST: float = 0.5
## Below a fall the water is churned white for this many metres.
const CHURN_REACH: float = 1.8
## A fall at least this tall (metres) gets rocks at its lip and foot, each
## lip rock this big; one taller than [constant CURTAIN_FROM] leaves the rock
## altogether, and is drawn by a [Waterfall].
const FALL_LEAST: float = 0.3
const LIP_SIZE: Vector2 = Vector2(0.5, 0.85)
const CURTAIN_FROM: float = 0.65
## How wide a fall is where it leaves its lip, as a share of the bed there.
const FALL_WIDTH: float = 0.95
## How many cross-pieces of pool lie in under a fall.
const UNDER_ROWS: int = 6
## Over how many cross-pieces before a lip the pool draws in to the width of
## the fall.
const DRAW_IN: int = 9
## How far the foam reaches where the stream meets the sea, and how far out
## from the water's end its middle is, in metres.
const MOUTH_FOAM: float = 4.2
const MOUTH_OUT: float = -0.3
## Over how much of its end the stream breaks white, in metres.
const MOUTH_BREAK: float = 2.6
## The last pool stands at least this high above the sea, in metres, so the
## swell doesn't come up through it, until it spills out.
const SEA_CLEAR: float = 0.42
## A pool stops where the ground under it lies further below its water than
## this, in metres, and a weir of piled boulders holds it in there: how many
## cross-pieces apart they lie, how big they are, how far each course is below
## the one above and how much further out it lies.
const DAM_BELOW: float = 0.5
const DAM_EVERY: int = 3
const DAM_SIZE: Vector2 = Vector2(0.5, 0.95)
const DAM_COURSE: float = 0.34
const DAM_COURSES: int = 40
const DAM_LEAN: float = 0.13
## No grass grows in the water: it is kept off in lengths of this many
## cross-pieces, and grows back over this many metres of bank.
const BARE_ROWS: int = 16
const BARE_MARGIN: float = 0.22
## Over a beach (see [member runnel]) it spreads thin: half its width, how deep, and how
## near the sea's height it runs before it's lost in it.
const RUNNEL_HALF: float = 0.36
const RUNNEL_DEPTH: float = 0.09
const RUNNEL_SHORE: float = 0.02
## The foam where it runs out over a beach into sheltered water: how far it reaches, in
## metres, and how much of the swell it rides.
const RUNNEL_FOAM: float = 0.8
const RUNNEL_SWELL: float = 0.06
## Over how much of its end it is lost in the sea, in metres.
const RUNNEL_LOST: float = 1.3
## How many stone shapes there are of each kind.
const SHAPES: int = 4

## Where the ground's height is read from: x, z to height.
var ground: Callable = Callable()
## The highest the ground can be at x, z ([method GroundSnap.height_over]):
## what the water is laid over, so it is never under the ground as drawn.
## Without it the water uses [member ground].
var ground_over: Callable = Callable()
## How long the water is (metres), its highest and lowest height, how many
## falls it has and how many stones were laid, for the tests.
var run: float = 0.0
var top: float = 0.0
var bottom: float = 0.0
var falls: int = 0
var stones: int = 0
## How low the boulders holding its pools in are piled (INF: none are), for the tests.
var dam_foot: float = INF
var stepping_stones: int = 0

## The course (x, z), from the spring down to the sea ([IslandStream] gives it).
var course: PackedVector2Array = PackedVector2Array()
## Half the width of the flat bed, and how much wider the plunge pool at a
## fall's foot is (as a share), in metres.
var bed: float = 1.0
## A pool outlet already has its own banks.
var spring_rocks: bool = true
var plunge_wider: float = 0.45
## How much the stream swells and narrows as it goes (a share of its width).
var swell_amount: float = 0.45
## How far from the end of the course it runs out over a beach as a shallow runnel, in
## metres. 0: it falls straight into the sea.
var runnel: float = 0.0
## Half as wide as that runnel is, and how much wider again it has fanned out by the sea.
var runnel_half: float = RUNNEL_HALF
var runnel_fan: float = 0.0
## How loud the tallest fall and the running water are, in decibels.
var falls_db: float = -4.0
var running_db: float = -4.0
## What the water's randomness is seeded from.
var seed_value: int = 317
## How far (x, z) is from the nearest path (none: no path).
var path_distance: Callable = Callable()
## The paths' walked points, for the fords.
var walked_paths: Array[PackedVector3Array] = []

var _along: PackedFloat32Array = PackedFloat32Array()
# The water as it was built, ACROSS points to a cross-piece.
var _drawn: PackedVector3Array = PackedVector3Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
# Each fall drawn by a [Waterfall]: the cross-pieces of its lip and its foot,
# and how far it drops in millimetres.
var _drops: Array[Vector3i] = []


## Lays the water and the stones. [param stone_material] draws the stones.
func build(stone_material: Material) -> void:
	add_to_group(Traces.WATERS)
	_rng.seed = seed_value
	# Where each cross-piece is, how far along, and the water's height there.
	_measure()
	if course.size() < 2:
		return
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
			BuildWatch.breathe()
			var point: Vector2 = a.lerp(b, at / piece)
			var bed_height: float = _over_near(point, (b - a).normalized())
			var beach: float = _beach(along + at)
			if bed_height < lerpf(SHORE, RUNNEL_SHORE, beach):
				# Carry the last fall into the sea instead of clipping it at the cliff.
				ended = true
				if not points.is_empty():
					var outflow: Vector2 = (b - a).normalized()
					for tail: int in 9:
						points.append(point + outflow * STEP * tail)
						surface.append(minf(level, 0.04))
						far.append(along + at + STEP * tail)
				break
			# Never uphill: no higher than the water just upstream.
			level = minf(level, bed_height + lerpf(DEPTH, RUNNEL_DEPTH, beach))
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
	var lifted: PackedFloat32Array = PackedFloat32Array()
	for i: int in rows:
		var spill: float = smoothstep(0.0, MOUTH_BREAK * 0.6, run - far[i])
		lifted.append(maxf(SEA_CLEAR - surface[i], 0.0) * spill if ended and runnel <= 0.0 else 0.0)
		surface[i] += lifted[i]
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
	# How steeply the water falls at each cross-piece, and how churned it is
	# (1 at a fall's foot, fading out downstream).
	var steeps: PackedFloat32Array = PackedFloat32Array()
	var churns: PackedFloat32Array = PackedFloat32Array()
	var since_fall: float = INF
	for i: int in rows:
		var ahead: int = mini(i + 1, rows - 1)
		var behind: int = maxi(i - 1, 0)
		var drop: float = (surface[behind] - surface[ahead]) / maxf(far[ahead] - far[behind], 0.01)
		var steep: float = smoothstep(FALL_SLOPE.x, FALL_SLOPE.y, drop)
		steeps.append(steep)
		since_fall = 0.0 if steep > 0.5 else since_fall + STEP
		churns.append(clampf(1.0 - since_fall / CHURN_REACH, 0.0, 1.0) * (1.0 - steep))
	var sheets: PackedFloat32Array = PackedFloat32Array()
	sheets.resize(rows)
	_drops.clear()
	_dress_the_falls(points, surface, steeps, bank_spots, bank_tints, sheets)
	# Churn starts at the new impact point, after the water has cleared the ledge.
	for row: int in range(1, rows):
		if sheets[row - 1] > 0.9 and sheets[row] == 0.0:
			for k: int in range(row, mini(rows, row + 13)):
				if sheets[k] > 0.0:
					break
				churns[k] = 1.0 - smoothstep(0.0, 1.6, (k - row) * STEP)
	# How far each cross-piece is below the last fall, and how tall that was.
	var landed: PackedVector2Array = _landings(far)
	var struck: PackedFloat32Array = PackedFloat32Array()
	var travel: float = 0.0
	var halves: PackedFloat32Array = PackedFloat32Array()
	for i: int in rows:
		halves.append(bed * width_at(far[i]) * (1.0 + plunge_wider * churns[i]) + PAST_BED)
	var held: PackedVector2Array = _held_in(points, surface, sheets, steeps, halves)
	if spring_rocks:
		_rocks_at_the_spring(points, surface, bank_spots, bank_tints)
	for i: int in rows:
		BuildWatch.breathe()
		var point: Vector2 = points[i]
		var ahead: int = mini(i + 1, rows - 1)
		var behind: int = maxi(i - 1, 0)
		var flow: Vector2 = (points[ahead] - points[behind]).normalized()
		var across: Vector2 = flow.orthogonal()
		var steep: float = steeps[i]
		if i > 0:
			travel += Vector2(STEP, surface[i - 1] - surface[i]).length()
		var bed_half: float = bed * width_at(far[i])
		# As wide as its bed all the way down a fall (narrower, the bed's
		# pebbles showed beside it), and wide in the plunge pool at its foot.
		var half: float = halves[i]
		var sheet: float = sheets[i]
		# It draws in to the width of the fall over the last of the pool.
		var lip: float = 0.0
		for ahead_row: int in range(i, mini(rows, i + DRAW_IN)):
			if sheets[ahead_row] > 0.0:
				lip = 1.0 - smoothstep(0.0, DRAW_IN, ahead_row - i)
				break
		var narrow: float = maxf(sheet, lip)
		half = lerpf(half, bed_half * FALL_WIDTH, narrow)
		var beach: float = _beach(far[i])
		var fanned: float = runnel_fan * smoothstep(runnel, 0.0, run - far[i])
		half = lerpf(half, runnel_half + fanned + 0.07 * sin(far[i] * 4.3), beach)
		var deep: float = lerpf(lerpf(DEPTH, FALL_DEPTH, steep), RUNNEL_DEPTH, beach)
		var shows: float = smoothstep(0.0, SPRING_FADE, far[i])
		if runnel > 0.0:
			# Lost in the sea, not cut off at it.
			shows *= smoothstep(0.0, RUNNEL_LOST, run - far[i])
		# It breaks white as it spills off its last shelf into the sea.
		var breaking: float = smoothstep(MOUTH_BREAK, MOUTH_BREAK * 0.4, run - far[i]) if ended and runnel <= 0.0 else 0.0
		# Several points across, each no higher over the ground under it than
		# the water is deep (and its two edges on the ground), so the water
		# hugs the bed and the banks: it never hangs out over a bank that
		# falls away, and a fall runs down the slope, not through it.
		for column: int in ACROSS:
			var wanted: float = column * 2.0 / (ACROSS - 1) - 1.0
			var side: float = clampf(wanted, -held[i].x, held[i].y)
			var spot: Vector2 = point + across * side * half
			# Deepest down the middle, thinning to nothing at the edges, so
			# where it reaches past the channel it lies in the bank, not on it.
			# On a fall it keeps its depth nearly to the edge.
			# Against a wall of rock it is as deep as ever.
			var walled: bool = (held[i].x if wanted < 0.0 else held[i].y) < 0.99
			var thin: float = 0.0 if walled else pow(absf(side), 6.0)
			var over: float = lerpf(deep, EDGE_OVER, thin)
			# In a pool the water lies level (never above the pool's own
			# height); down a fall it lies on the ground under it, all the way.
			var on_ground: float = _over_round(spot, flow, across * half / (ACROSS - 1)) + over \
					+ lifted[i] * (1.0 - thin)
			var in_pool: float = surface[i] + deep - lerpf(DEPTH, RUNNEL_DEPTH, beach)
			if not walled:
				in_pool = minf(in_pool, on_ground)
			# Clear the lip as a single curved sheet. Ridges travel with the flow.
			var ridge: float = 0.055 * sin(side * 15.0 + 0.3 * travel) + 0.04 * sin(side * 27.0)
			spot += flow * sheet * (ridge - 0.13 * thin)
			var y: float = lerpf(in_pool, surface[i] - thin * 0.08, maxf(sheet, lip * lip))
			vertices.append(Vector3(spot.x, y, spot.y))
			uvs.append(Vector2(side * 0.5 + 0.5, travel))
			colours.append(Color(steep, churns[i], sheet, shows))
			normals.append(Vector3.UP)
			tangents.append_array(PackedFloat32Array([across.x, 0.0, across.y, 1.0]))
			struck.append_array(PackedFloat32Array([side * half, landed[i].x, landed[i].y,
					1.0 + breaking]))
		# Where the water is in the air the [Waterfall] draws it.
		if i > 0 and sheets[i - 1] < 0.2:
			for column: int in ACROSS - 1:
				var base: int = (i - 1) * ACROSS + column
				indices.append_array(PackedInt32Array([base, base + 1, base + ACROSS,
						base + 1, base + ACROSS + 1, base + ACROSS]))
		# Stones along the banks and in the water, but not on a path.
		if _path_near(Vector2(point.x, point.y)) < PATH_CLEAR:
			continue
		# None on a fall or in its plunge pool: they heaped up there and hid
		# the water (the falls have their own rocks).
		if steep > 0.2 or churns[i] > 0.35 or beach > 0.0:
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

	_clear_banks(bank_spots, bank_tints)
	_drawn = vertices.duplicate()
	_dam_the_pools(vertices, surface, sheets, held, bank_spots, bank_tints)
	_keep_grass_out(vertices, rows)
	# The pool goes on in under each fall, to the rock behind it.
	for drop: Vector3i in _drops:
		var rim: int = drop.y * ACROSS
		var flow: Vector2 = (points[drop.y] - points[drop.x]).normalized()
		var back: float = points[drop.y].distance_to(points[drop.x]) * 0.8
		var first: int = vertices.size()
		for row: int in UNDER_ROWS:
			var behind: float = back * (UNDER_ROWS - 1 - row) / (UNDER_ROWS - 1)
			for column: int in ACROSS:
				var at: Vector3 = vertices[rim + column]
				# Narrower as it goes back, and thin at the sides, where there may
				# be no rock to hide its edge.
				var in_from: Vector3 = Vector3(points[drop.y].x, at.y, points[drop.y].y) - at
				var share: float = float(UNDER_ROWS - 1 - row) / (UNDER_ROWS - 1)
				vertices.append(at + in_from * 0.35 * share - Vector3(flow.x, 0.0, flow.y) * behind)
				uvs.append(uvs[rim + column] - Vector2(0.0, behind))
				var side: float = absf(column * 2.0 / (ACROSS - 1) - 1.0)
				colours.append(Color(0.0, 1.0, 0.0, 1.0 - share * smoothstep(0.5, 0.95, side)))
				normals.append(Vector3.UP)
				tangents.append_array(tangents.slice((rim + column) * 4, (rim + column) * 4 + 4))
				struck.append_array(PackedFloat32Array([struck[(rim + column) * 4], -behind,
						struck[(rim + column) * 4 + 2], 1.0]))
				if row > 0 and column > 0:
					var here: int = first + row * ACROSS + column
					indices.append_array(PackedInt32Array([here - ACROSS - 1, here - ACROSS, here - 1,
							here - ACROSS, here, here - 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _wakes(vertices, points, steeps, bank_spots)
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_CUSTOM0] = struck
	arrays[Mesh.ARRAY_INDEX] = indices
	var ribbon: ArrayMesh = ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var water: MeshInstance3D = MeshInstance3D.new()
	water.name = "Water"
	water.layers = Waterfall.WATER_LAYER
	water.mesh = ribbon
	var material: ShaderMaterial = running_water()
	# The falls and their mist lie over it, wherever you stand.
	material.render_priority = -1
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	_give_it_a_voice(points, surface, sheets, far)
	if ended:
		_add_mouth(points[rows - 1], (points[rows - 1] - points[maxi(rows - 4, 0)]).normalized())
	stones = bank_spots.size()
	_add("BankStones", bank_spots, bank_tints, stone_material, 500, StoneMesh.PEBBLE)
	_lay_stepping_stones(stone_material)
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		var drawn: GeometryInstance3D = node as GeometryInstance3D
		if drawn.layers != Waterfall.WATER_LAYER:
			drawn.layers |= Waterfall.WET_LAYER


# A sound at the foot of each fall, and one that goes along the rest with you.
func _give_it_a_voice(points: PackedVector2Array, surface: PackedFloat32Array,
		sheets: PackedFloat32Array, far: PackedFloat32Array) -> void:
	for child: Node in get_children():
		var fall: Waterfall = child as Waterfall
		if fall == null:
			continue
		var roar: WaterSound = WaterSound.new()
		roar.name = "%sSound" % fall.name
		roar.position = fall.foot()
		roar.fall(fall.height, falls_db)
		add_child(roar)
	var line: PackedVector3Array = PackedVector3Array()
	var beach: PackedFloat32Array = PackedFloat32Array()
	for row: int in points.size():
		if sheets[row] > 0.0:
			continue
		beach.append(_beach(far[row]))
		line.append(Vector3(points[row].x, surface[row], points[row].y))
	var running: WaterSound = WaterSound.new()
	running.name = "RunningSound"
	running.follow(line, beach, running_db)
	add_child(running)


## The stream's look, for anything it runs through (the mill's race as well).
static func running_water() -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"strands", Waterfall.STRANDS)
	material.set_shader_parameter(&"foam", Waterfall.FOAM)
	return material


# For each cross-piece at [param far] metres along: x how far it is below the
# foot of the last fall, y how much of a tall fall that was (0 with none).
func _landings(far: PackedFloat32Array) -> PackedVector2Array:
	var landed: PackedVector2Array = PackedVector2Array()
	var next: int = 0
	var foot: float = -INF
	var might: float = 0.0
	for row: int in far.size():
		if next < _drops.size() and row >= _drops[next].y:
			foot = far[row]
			might = clampf(_drops[next].z / 1000.0 / Waterfall.TALL, 0.0, 1.0)
			next += 1
		landed.append(Vector2(minf(far[row] - foot, 99.0), might))
	return landed


# Cull after placing so the rest of the seeded river stays unchanged.
func _clear_banks(spots: Array[Transform3D], tints: PackedColorArray) -> void:
	_clear_intakes(spots, tints)
	for i: int in range(spots.size() - 1, -1, -1):
		var at: Vector3 = spots[i].origin
		var radius: float = spots[i].basis.x.length() * 0.5
		# Reject pebbles projecting from a near-vertical face.
		for offset: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			var xy: Vector2 = Vector2(at.x, at.z)
			var edge: Vector2 = offset * radius
			if absf(_height(xy - edge) - _height(xy + edge)) > 2.6 * radius:
				spots.remove_at(i)
				tints.remove_at(i)
				break


# No stone stands in the mouth of the mill's race.
func _clear_intakes(spots: Array[Transform3D], tints: PackedColorArray) -> void:
	var intakes: PackedVector3Array = _intakes()
	for i: int in range(spots.size() - 1, -1, -1):
		var at: Vector3 = spots[i].origin
		var radius: float = spots[i].basis.x.length() * 0.5
		for inlet: Vector3 in intakes:
			if inlet.distance_to(at) < radius + 1.07:
				spots.remove_at(i)
				tints.remove_at(i)
				break


# How far each cross-piece of a pool may reach to its left (x) and right (y), as
# a share of its half width: all the way (1), or only to where the ground under
# it falls away. Falls and fords are left as they are.
func _held_in(points: PackedVector2Array, surface: PackedFloat32Array,
		sheets: PackedFloat32Array, steeps: PackedFloat32Array,
		halves: PackedFloat32Array) -> PackedVector2Array:
	var rows: int = points.size()
	var found: PackedVector2Array = PackedVector2Array()
	for row: int in rows:
		var reach: Vector2 = Vector2.ONE
		if sheets[row] == 0.0 and steeps[row] < 0.2 and _path_near(points[row]) > PATH_CLEAR:
			var flow: Vector2 = points[mini(row + 1, rows - 1)] - points[maxi(row - 1, 0)]
			var across: Vector2 = flow.normalized().orthogonal() * halves[row]
			for step: int in range(5, 11):
				var share: float = step / 10.0
				if reach.x == 1.0 and surface[row] - _height(points[row] - across * share) > DAM_BELOW:
					reach.x = share - 0.1
				if reach.y == 1.0 and surface[row] - _height(points[row] + across * share) > DAM_BELOW:
					reach.y = share - 0.1
		found.append(reach)
	# Eased along the stream, so the wall runs smoothly.
	var eased: PackedVector2Array = PackedVector2Array()
	for row: int in rows:
		var sum: Vector2 = Vector2.ZERO
		var count: int = 0
		for near: int in range(maxi(row - 2, 0), mini(row + 3, rows)):
			sum += found[near]
			count += 1
		var mean: Vector2 = sum / count
		eased.append(Vector2(minf(mean.x, found[row].x), minf(mean.y, found[row].y)))
	return eased


# Boulders piled from the ground up to the water wherever a pool was held in.
func _dam_the_pools(vertices: PackedVector3Array, surface: PackedFloat32Array,
		sheets: PackedFloat32Array, held: PackedVector2Array, spots: Array[Transform3D],
		tints: PackedColorArray) -> void:
	# Its own dice, so the rest of the seeded stream stays as it was.
	dam_foot = INF
	var before: RandomNumberGenerator = _rng
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed_value + 7
	var intakes: PackedVector3Array = _intakes()
	for row: int in range(0, surface.size(), DAM_EVERY):
		if sheets[maxi(row - 2, 0)] > 0.0 or sheets[row] > 0.0:
			continue
		for column: int in [0, ACROSS - 1]:
			if (held[row].x if column == 0 else held[row].y) > 0.95:
				continue
			var edge: Vector3 = vertices[row * ACROSS + column]
			var middle: Vector3 = vertices[row * ACROSS + ACROSS / 2]
			var out: Vector2 = Vector2(edge.x - middle.x, edge.z - middle.z).normalized()
			for course_down: int in DAM_COURSES:
				var size: float = _rng.randf_range(DAM_SIZE.x, DAM_SIZE.y)
				var at: Vector2 = Vector2(edge.x, edge.z) + out.orthogonal() * _rng.randf_range(-0.12, 0.12) \
						+ out * (0.04 + DAM_LEAN * course_down + _rng.randf_range(-0.08, 0.08))
				var stone_middle: float = surface[row] + 0.02 - DAM_COURSE * course_down \
						+ _rng.randf_range(-0.06, 0.06)
				# The last course is half sunk in the ground.
				if stone_middle + size * 0.3 < _height(at):
					break
				var stone_at: Vector3 = Vector3(at.x, stone_middle, at.y)
				if _blocks_a_race(stone_at, size * 0.5, intakes):
					continue
				dam_foot = minf(dam_foot, stone_middle)
				spots.append(_stone(at, stone_middle, size))
				tints.append(_tint() * lerpf(0.92, 0.7, minf(course_down / 4.0, 1.0)))
	_rng = before


# Whether a stone at [param at] would stand in the mouth of the mill's race
# (one below its floor doesn't).
func _blocks_a_race(at: Vector3, radius: float, intakes: PackedVector3Array) -> bool:
	for inlet: Vector3 in intakes:
		if at.y + radius * 0.7 > inlet.y - 0.3 \
				and Vector2(at.x - inlet.x, at.z - inlet.z).length() < radius + 0.75:
			return true
	return false


func _intakes() -> PackedVector3Array:
	var intakes: PackedVector3Array = PackedVector3Array()
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"stream_intake"):
			intakes.append((node as Node3D).global_position)
	return intakes


# Tells the grass where the water lies, a length of the stream at a time: from
# the outermost points on each side where it stands over the ground.
func _keep_grass_out(vertices: PackedVector3Array, rows: int) -> void:
	for start: int in range(0, rows - 1, BARE_ROWS):
		var left: PackedVector2Array = PackedVector2Array()
		var right: PackedVector2Array = PackedVector2Array()
		var last: int = mini(start + BARE_ROWS, rows - 1)
		for row: int in range(start, last + 1, 4):
			var first: int = 0
			var end: int = ACROSS - 1
			while first < ACROSS / 2 and _is_dry(vertices[row * ACROSS + first]):
				first += 1
			while end > ACROSS / 2 and _is_dry(vertices[row * ACROSS + end]):
				end -= 1
			var a: Vector3 = vertices[row * ACROSS + first]
			var b: Vector3 = vertices[row * ACROSS + end]
			left.append(Vector2(a.x, a.z))
			right.append(Vector2(b.x, b.z))
		if left.size() < 2:
			continue
		right.reverse()
		var bare: GrassClearing = GrassClearing.new()
		bare.name = "Bare%d" % (start / BARE_ROWS)
		bare.outline = left + right
		bare.margin = BARE_MARGIN
		add_child(bare)


func _is_dry(at: Vector3) -> bool:
	return at.y < _height(Vector2(at.x, at.z)) + 0.02


# Bake short, diverging wakes once. Never sample the terrain from the shader.
func _wakes(vertices: PackedVector3Array, points: PackedVector2Array,
		steeps: PackedFloat32Array, stones_at: Array[Transform3D]) -> PackedVector2Array:
	var bends: PackedVector2Array = PackedVector2Array()
	bends.resize(vertices.size())
	# The furthest one cross-piece is from the next, so rows too far off to
	# reach a stone are stepped over, not each asked (#964).
	var stride: float = 0.001
	for row: int in range(1, points.size()):
		stride = maxf(stride, points[row].distance_to(points[row - 1]))
	for rock: Transform3D in stones_at:
		var centre: Vector2 = Vector2(rock.origin.x, rock.origin.z)
		var radius: float = rock.basis.x.length() * 0.5
		var next: int = 1
		while next < points.size():
			var row: int = next
			next += 1
			var away: float = points[row].distance_squared_to(centre)
			if away > 5.0:
				# A little short of what it could skip, in case of rounding.
				next = row + maxi(floori((sqrt(away) - 2.24) / stride), 1)
				continue
			if steeps[row] > 0.1:
				continue
			var flow: Vector2 = (points[row] - points[row - 1]).normalized()
			for col: int in ACROSS:
				var index: int = row * ACROSS + col
				var point: Vector3 = vertices[index]
				if absf(point.y - rock.origin.y) > radius:
					continue
				var delta: Vector2 = Vector2(point.x, point.z) - centre
				var along: float = delta.dot(flow)
				var side: float = delta.dot(flow.orthogonal())
				var spread: float = radius + 0.23 * maxf(along, 0.0)
				var fade: float = 1.0 - smoothstep(0.0, 1.15, absf(along))
				var bend: float = (1.0 - smoothstep(0.0, spread + 0.26, absf(side)))
				var edge: float = 1.0 - smoothstep(0.0, 0.17, absf(absf(side) - spread))
				var wake: float = edge * fade * smoothstep(-0.05, 0.14, along)
				bends[index].x -= 0.08 * fade * bend * clampf(side / radius, -1.0, 1.0)
				bends[index].y = maxf(bends[index].y, wake)
	return bends


## Each fall of [constant FALL_LEAST] metres or more gets rocks: a big one
## either side of its lip, which the water pours between, and a few round
## its foot. One of [constant CURTAIN_FROM] or more is hung with water.
func _dress_the_falls(points: PackedVector2Array, surface: PackedFloat32Array,
		steeps: PackedFloat32Array, spots: Array[Transform3D], tints: PackedColorArray,
		sheets: PackedFloat32Array) -> void:
	var rows: int = points.size()
	var cliffs: SpillwayRocks = SpillwayRocks.new(seed_value)
	if is_inside_tree():
		for mill: Node in get_tree().get_nodes_in_group(&"watermill"):
			cliffs.reserve_race((mill as Node3D).global_transform)
	var i: int = 1
	while i < rows - 1:
		if steeps[i] <= 0.5:
			i += 1
			continue
		var first: int = i
		while i < rows - 1 and steeps[i] > 0.5:
			i += 1
		BuildWatch.breathe()
		var last: int = i
		var lip: int = maxi(first - 1, 0)
		var height: float = surface[lip] - surface[last]
		falls += 1
		if height < FALL_LEAST:
			continue
		var flow: Vector2 = (points[last] - points[lip]).normalized()
		var across: Vector2 = flow.orthogonal()
		if height > CURTAIN_FROM:
			# Use only the flat apron before the next drop. Let gravity steepen the arc.
			var foot: int = last
			while foot < mini(last + 6, rows - 1) and steeps[foot + 1] < 0.15:
				foot += 1
			for row: int in range(lip, foot + 1):
				var t: float = float(row - lip) / (foot - lip)
				surface[row] = surface[lip] - height * t * t
				sheets[row] = smoothstep(0.0, 0.22, t)
				steeps[row] = smoothstep(0.0, 0.46, t)
			# It has landed: the foot is the pool's first cross-piece.
			sheets[foot] = 0.0
			steeps[foot] = 0.0
			_drops.append(Vector3i(lip, foot, roundi(height * 1000.0)))
			var fall: Waterfall = Waterfall.new()
			fall.name = "Fall%d" % _drops.size()
			add_child(fall)
			fall.build(points.slice(lip, foot + 1), surface[lip], height,
					bed * width_at(lip * STEP) * FALL_WIDTH, seed_value + lip)
			last = foot
			i = foot + 1
			for side: float in [-1.0, 1.0]:
				var bank: Vector2 = points[lip] + across * side * (bed + 0.09)
				if _path_near(bank + flow * 0.45) > PATH_CLEAR:
					var start: Vector3 = Vector3(bank.x, surface[lip], bank.y)
					cliffs.bank(start, Vector3(flow.x, 0, flow.y), side, height,
							runnel > 0.0 and last > rows - 60)
		if _path_near(Vector2(points[lip].x, points[lip].y)) > PATH_CLEAR:
			for side: float in [-1.0, 1.0]:
				var size: float = _rng.randf_range(LIP_SIZE.x, LIP_SIZE.y)
				# A little back from the edge, standing on the ground there.
				var at: Vector2 = points[lip] + across * side * (size * 0.5 + 0.48) - flow * 0.36
				if absf(_height(at) - surface[lip]) > 0.65:
					continue
				spots.append(_stone(at, _height(at) + size * 0.6, size))
				tints.append(_tint())
		for k: int in _rng.randi_range(2, 3):
			var size: float = _rng.randf_range(0.28, 0.5)
			# To either side of the plunge pool, never in the fall's way.
			var side: float = -1.0 if k % 2 == 0 else 1.0
			var at: Vector2 = points[last] + across * side * _rng.randf_range(1.05, 1.5) \
					+ flow * _rng.randf_range(0.0, 0.9)
			if _path_near(Vector2(at.x, at.y)) < PATH_CLEAR:
				continue
			spots.append(_stone(at, _height(at) + size * 0.55, size))
			tints.append(_tint())

	cliffs.finish(self)
	for child: Node in get_children():
		if child is Waterfall:
			(child as Waterfall).break_on(cliffs.in_the_way())


## A few big rocks round the spring's head, which the water comes out from
## between.
func _rocks_at_the_spring(points: PackedVector2Array, surface: PackedFloat32Array,
		spots: Array[Transform3D], tints: PackedColorArray) -> void:
	var flow: Vector2 = (points[mini(3, points.size() - 1)] - points[0]).normalized()
	var across: Vector2 = flow.orthogonal()
	for offset: Vector2 in [Vector2(-0.75, -0.35), Vector2(0.7, -0.3), Vector2(0.0, -0.8),
			Vector2(-0.35, -0.6)]:
		var size: float = _rng.randf_range(0.7, 1.1)
		var at: Vector2 = points[0] + across * offset.x + flow * offset.y
		spots.append(_stone(at, maxf(surface[0], _height(at)) + size * 0.5, size))
		tints.append(_tint())


# Where the stream meets the sea: a round of foam on the swell at its foot.
func _add_mouth(at: Vector2, flow: Vector2) -> void:
	var mouth: StreamMouth = StreamMouth.new()
	mouth.name = "MouthFoam"
	var foot: Vector2 = at + flow * MOUTH_OUT
	mouth.position = Vector3(foot.x, 0.0, foot.y)
	add_child(mouth)
	if runnel > 0.0:
		mouth.build(RUNNEL_FOAM, RUNNEL_SWELL)
	else:
		mouth.build(MOUTH_FOAM)


## Flat stones along each path through the ford, standing in the water.
func _lay_stepping_stones(stone_material: Material) -> void:
	var spots: Array[Transform3D] = []
	var tints: PackedColorArray = PackedColorArray()
	for path: PackedVector3Array in _walked():
		for i: int in path.size():
			var here: Vector3 = path[i]
			var stream: Vector2 = stream_at(here.x, here.z)
			if stream.x == INF:
				continue
			var bed_half: float = bed * width_at(stream.y * _along[_along.size() - 1])
			if stream.x > bed_half + STEPPING_PAST:
				continue
			var next: Vector3 = path[mini(i + 1, path.size() - 1)]
			var before: Vector3 = path[maxi(i - 1, 0)]
			var yaw: float = atan2(next.x - before.x, next.z - before.z) + _rng.randf_range(-0.3, 0.3)
			var wide: float = _rng.randf_range(0.5, 0.68)
			var stone_basis: Basis = Basis(Vector3.UP, yaw) * Basis.from_scale(
					Vector3(wide, 0.34, wide * _rng.randf_range(0.75, 0.95)))
			# Its top at the walkway's own height: a dry step over the ford.
			spots.append(Transform3D(stone_basis, Vector3(here.x + _rng.randf_range(-0.08, 0.08),
					here.y + 0.03, here.z + _rng.randf_range(-0.08, 0.08))))
			tints.append(_tint())
	stepping_stones = spots.size()
	_add("SteppingStones", spots, tints, stone_material, 520, StoneMesh.SLAB)


# A round stone [param size] metres across at [param at], its top at
# [param stone_top]: turned and squashed a little, no two alike.
func _stone(at: Vector2, stone_top: float, size: float) -> Transform3D:
	var stone_basis: Basis = Basis(Vector3.UP, _rng.randf() * TAU) \
			* Basis(Vector3.RIGHT, _rng.randf_range(-0.55, 0.55)) \
			* Basis.from_scale(Vector3(size, size * _rng.randf_range(0.55, 0.85),
			size * _rng.randf_range(0.65, 1.0)))
	return Transform3D(stone_basis, Vector3(at.x, stone_top, at.y))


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
		PictureDetail.draw_stones(instance, StoneMesh.size_of(kind))
		group.add_child(instance)


# The highest the ground can be at [param at] or half a cross-piece up or
# down the stream from it: down a fall the ground is a staircase, and a knee
# of it between two cross-pieces stood out through the water laid straight
# from one to the next.
func _over_near(at: Vector2, flow: Vector2) -> float:
	return maxf(_over(at), maxf(_over(at + flow * STEP * 0.5), _over(at - flow * STEP * 0.5)))


# [method _over_near], and half way to the next point across the water on
# either side too ([param sideways]): a ridge of ground between two of its
# points stood out through it the same way.
func _over_round(at: Vector2, flow: Vector2, sideways: Vector2) -> float:
	return maxf(_over_near(at, flow), maxf(_over(at + sideways), _over(at - sideways)))


func _over(at: Vector2) -> float:
	if ground_over.is_valid():
		var h: float = ground_over.call(at.x, at.y)
		if not is_nan(h):
			return h
	return _height(at)


func _height(at: Vector2) -> float:
	if ground.is_valid():
		var h: float = ground.call(at.x, at.y)
		if not is_nan(h):
			return h
	return 0.0


## How wide the stream is [param far] metres along its course, as a multiple
## of [member bed]: it swells and narrows as it goes, and starts as a small
## pool at its spring.
func width_at(far: float) -> float:
	var swell: float = 0.5 + 0.5 * sin(far * 0.83 + 1.3) * sin(far * 0.31 + 0.4)
	var pool: float = 1.0 - smoothstep(0.0, 3.0, far)
	return 0.8 + swell_amount * swell + 0.6 * pool


## How far (x, z) is from the middle of the stream and how far along it the
## nearest point is (0 at the spring, 1 at the sea): x the distance (INF
## when there is no course), y the share.
func stream_at(x: float, z: float) -> Vector2:
	_measure()
	var p: Vector2 = Vector2(x, z)
	var best: Vector2 = Vector2(INF, 0.0)
	if _along.size() < 2:
		return best
	var total: float = _along[_along.size() - 1]
	for i: int in course.size() - 1:
		var a: Vector2 = course[i]
		var ab: Vector2 = course[i + 1] - a
		var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
		var d: float = p.distance_to(a + ab * t)
		if d < best.x:
			best = Vector2(d, (_along[i] + ab.length() * t) / maxf(total, 0.001))
	return best


## How high the water stands at [param at], or -INF out of the stream (#1210): as it was
## built, with its pools, falls and mouth.
func level_at(at: Vector3) -> float:
	var near: Vector2 = stream_at(at.x, at.z)
	if near.x > 4.0 or _drawn.is_empty():
		return -INF
	# The cross-pieces fan out round a bend, so look a little either side of this one.
	var row: int = roundi(near.y * _along[_along.size() - 1] / STEP)
	var last: int = _drawn.size() / ACROSS - 1
	var level: float = -INF
	var closest: float = STEP * STEP * 2.0
	for i: int in range(maxi(0, row - 4) * ACROSS, (mini(last, row + 4) + 1) * ACROSS):
		var off: float = Vector2(_drawn[i].x - at.x, _drawn[i].z - at.z).length_squared()
		if off < closest:
			closest = off
			level = _drawn[i].y
	return level


## The distance along the course of each of its points.
func _measure() -> void:
	if _along.size() == course.size():
		return
	_along = PackedFloat32Array([0.0])
	for i: int in range(1, course.size()):
		_along.append(_along[i - 1] + course[i - 1].distance_to(course[i]))


# How much of a runnel it is [param far] metres along (1: all of it).
func _beach(far: float) -> float:
	if runnel <= 0.0:
		return 0.0
	var from: float = _along[_along.size() - 1] - runnel
	return smoothstep(from - 0.4, from + 0.4, far)


func _path_near(at: Vector2) -> float:
	if path_distance.is_valid():
		return path_distance.call(at.x, at.y)
	return INF


func _walked() -> Array[PackedVector3Array]:
	return walked_paths
