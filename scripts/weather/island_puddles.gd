class_name IslandPuddles
extends Node3D
## Puddles on the home island's lanes (#747). While the storm rains they
## spread from the lowest dips in the ground outwards, darker than the lane and
## nearly a mirror, with a damp rim, rain rings in them, and the lamps' light
## lying in them as long wobbling streaks; after the rain they shrink slowly.
##
## Where: on gentle stretches of the walked paths ([IslandPath]), within
## [member reach] of a lamp (that's where they're seen at night), never under a
## roof, and [member spacing] apart, chosen in the same places every time. The
## ground is smooth, with no closed hollows, so a puddle is a small patch laid
## on the ground that fills from its own low spots (each corner of the patch
## knows how far below its neighbours it lies), not water standing to a level.
## All of them are one mesh, built as the island loads.

const SHADER: Shader = preload("res://shaders/puddle.gdshader")
const WET_SHADER: Shader = preload("res://shaders/wet_ground.gdshader")
## Corners across each lane's wet ribbon, and how far apart along it, in metres.
const LANE_ACROSS: int = 5
const LANE_STEP: float = 0.6
## The most lamps the water mirrors (the shader's LAMP_LIMIT).
const LAMP_LIMIT: int = 16
## Corners along each side of a patch.
const GRID: int = 10
## How far round a corner the ground is felt for its dip, in metres.
const FEEL: float = 0.8
## How far apart the places tried along a path are, in metres.
const STEP: float = 1.5
## How high above the ground the patch lies, in metres, so it doesn't flicker
## into it.
const LIFT: float = 0.012

## The storm whose rain fills them, and whose lamps they gather near.
@export var storm: IslandStorm
## How many puddles at most.
@export_range(0, 80) var count: int = 28
## The least distance between two puddles, in metres.
@export var spacing: float = 3.5
## How far from a lamp a puddle may lie, in metres.
@export var reach: float = 14.0
## How wide a puddle's patch is, in metres (each one a little different).
@export var size: float = 2.6
## The most the ground may rise across a patch, in metres: steeper and the
## water would run off.
@export var steepest: float = 0.3
## How many seconds of a downpour fill them, and of dry weather empty them.
@export var fill_seconds: float = 25.0
@export var drain_seconds: float = 180.0
## Which puddles, of the places that would do.
@export var seed_value: int = 747
## How far past the path's walkway either side the earth darkens with the
## rain, in metres.
@export var lane_margin: float = 0.9

## How full they are now: 0 dry, 1 as full as they get.
var fill: float = 0.0
## Where each puddle is (its middle, on the ground).
var spots: PackedVector3Array = PackedVector3Array()

var _material: ShaderMaterial = null
var _mesh: MeshInstance3D = null
var _lanterns: Array[Lantern] = []
var _lane_material: ShaderMaterial = null
var _lanes: MeshInstance3D = null


## How wet the lanes' earth is when the puddles are [param full]: wet through
## long before the puddles fill, and dry only as they empty.
static func lanes_wet(full: float) -> float:
	return clampf(full * 3.0, 0.0, 1.0)


## How full the puddles are after [param delta] seconds of rain at
## [param rain] (0 to 1), from [param now]: they rise towards the rain in
## [param rise] seconds and fall in [param fall], never past it.
static func next_fill(now: float, rain: float, delta: float, rise: float, fall: float) -> float:
	var target: float = clampf(rain, 0.0, 1.0)
	if now < target:
		return minf(now + delta / maxf(rise, 0.001), target)
	return maxf(now - delta / maxf(fall, 0.001), target)


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if storm != null:
		# A scene that starts in the rain, or a skipped cutscene, finds them full.
		fill = clampf(storm.rain, 0.0, 1.0)
		storm.settled.connect(_settle)
	# The paths build their lines as they enter the tree; wait for them.
	_build.call_deferred()


func _process(delta: float) -> void:
	var rain: float = storm.rain if storm != null else 0.0
	var was: float = fill
	fill = next_fill(fill, rain, delta, fill_seconds, drain_seconds)
	if _material != null:
		if fill != was:
			_material.set_shader_parameter(&"fill", fill)
		_material.set_shader_parameter(&"rain", rain)
	if _mesh != null:
		_mesh.visible = fill > 0.0
		if _mesh.visible:
			_mirror_the_lamps()
	if _lanes != null:
		_lanes.visible = fill > 0.0
		if fill != was:
			_lane_material.set_shader_parameter(&"wet", lanes_wet(fill))


## Puts down the puddles (again), in the places [method choose] gives.
func rebuild() -> void:
	_build()


## The places for puddles: on the walked lines of [param paths], gentle,
## near one of [param lamps], out of the [param tree]'s shelters, spaced
## apart, at most [member count]. [param height] gives the ground's height at
## (x, z), NAN where there's none.
func choose(paths: Array[PathLine], lamps: PackedVector3Array, height: Callable,
		tree: SceneTree) -> PackedVector3Array:
	var tried: Array[Vector4] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for line: PathLine in paths:
		var along: float = 0.0
		for i: int in range(1, line.points.size()):
			var from: Vector3 = line.points[i - 1]
			var to: Vector3 = line.points[i]
			along += Vector2(to.x - from.x, to.z - from.z).length()
			if along < STEP:
				continue
			along = 0.0
			var jitter: Vector2 = Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
			var at: Vector2 = Vector2(to.x, to.z) + jitter
			var ground: float = height.call(at.x, at.y)
			if is_nan(ground) or ground <= 0.05:
				continue
			if _nearest(lamps, at) > reach:
				continue
			var low: float = INF
			var high: float = -INF
			var ring: float = 0.0
			for k: int in 8:
				var turn: float = TAU * float(k) / 8.0
				var here: float = height.call(at.x + cos(turn) * size * 0.5, at.y + sin(turn) * size * 0.5)
				if is_nan(here):
					high = INF
					break
				low = minf(low, here)
				high = maxf(high, here)
				ring += here / 8.0
			if high - low > steepest:
				continue
			var spot: Vector3 = Vector3(at.x, ground, at.y)
			if tree != null and ShelterZone.any_covers(tree, spot + Vector3.UP):
				continue
			# The lower the middle sits below the ground round it, the better.
			tried.append(Vector4(spot.x, spot.y, spot.z, ring - ground + rng.randf() * 0.01))
	tried.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w > b.w)
	var chosen: PackedVector3Array = PackedVector3Array()
	for place: Vector4 in tried:
		if chosen.size() >= count:
			break
		var spot: Vector3 = Vector3(place.x, place.y, place.z)
		var crowded: bool = false
		for other: Vector3 in chosen:
			if Vector2(other.x - spot.x, other.z - spot.z).length() < spacing:
				crowded = true
				break
		if not crowded:
			chosen.append(spot)
	return chosen


func _build() -> void:
	# Built a frame late: the island may already have been taken away.
	if not is_inside_tree():
		return
	var terrain: Terrain3D = GroundSnap.terrain_in(get_tree())
	if terrain == null:
		return
	var paths: Array[PathLine] = []
	var widths: PackedFloat32Array = PackedFloat32Array()
	for node: Node in get_tree().get_nodes_in_group(IslandPath.GROUP):
		var path: IslandPath = node as IslandPath
		if path != null and path.line() != null:
			paths.append(path.line())
			widths.append(path.width)
	var lamps: PackedVector3Array = PackedVector3Array()
	_lanterns.clear()
	if storm != null and storm.evening != null:
		for lamp: Lantern in storm.evening.lanterns():
			lamps.append(lamp.global_position)
			if _lanterns.size() < LAMP_LIMIT:
				_lanterns.append(lamp)
	var height: Callable = func(x: float, z: float) -> float:
		return GroundSnap.height_at(terrain, x, z)
	spots = choose(paths, lamps, height, get_tree())
	_lay_the_lanes(paths, widths, height)
	if _mesh != null:
		_mesh.queue_free()
		_mesh = null
	if spots.is_empty():
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"fill", fill)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Puddles"
	_mesh.top_level = true
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.mesh = _patches(height)
	_mesh.material_override = _material
	_mesh.visible = fill > 0.0
	add_child(_mesh)
	_mesh.global_transform = Transform3D.IDENTITY


# As full as the rain has them, at once.
func _settle() -> void:
	fill = clampf(storm.rain, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter(&"fill", fill)
	if _lane_material != null:
		_lane_material.set_shader_parameter(&"wet", lanes_wet(fill))


# A ribbon of wet earth along each of [param paths], [param widths] wide plus
# [member lane_margin] either side, its corners on the ground.
func _lay_the_lanes(paths: Array[PathLine], widths: PackedFloat32Array, height: Callable) -> void:
	if _lanes != null:
		_lanes.queue_free()
		_lanes = null
	var vertices: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	for p: int in paths.size():
		var half: float = widths[p] * 0.5 + lane_margin
		var along: PackedVector3Array = _spaced(paths[p].points, LANE_STEP)
		if along.size() < 2:
			continue
		var first: int = vertices.size()
		for i: int in along.size():
			var ahead: Vector3 = along[mini(i + 1, along.size() - 1)] - along[maxi(i - 1, 0)]
			var side: Vector2 = Vector2(-ahead.z, ahead.x).normalized()
			for k: int in LANE_ACROSS:
				var share: float = float(k) / float(LANE_ACROSS - 1) * 2.0 - 1.0
				var x: float = along[i].x + side.x * share * half
				var z: float = along[i].z + side.y * share * half
				var here: float = height.call(x, z)
				vertices.append(Vector3(x, (along[i].y if is_nan(here) else here) + LIFT, z))
				colours.append(Color(0.5, absf(share), 0.0))
		for i: int in along.size() - 1:
			for k: int in LANE_ACROSS - 1:
				var a: int = first + i * LANE_ACROSS + k
				indices.append_array([a, a + LANE_ACROSS, a + 1, a + 1, a + LANE_ACROSS, a + LANE_ACROSS + 1])
	if indices.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_lane_material = ShaderMaterial.new()
	_lane_material.shader = WET_SHADER
	_lane_material.set_shader_parameter(&"wet", lanes_wet(fill))
	_lanes = MeshInstance3D.new()
	_lanes.name = "WetLanes"
	_lanes.top_level = true
	_lanes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lanes.mesh = mesh
	_lanes.material_override = _lane_material
	_lanes.visible = fill > 0.0
	add_child(_lanes)
	_lanes.global_transform = Transform3D.IDENTITY


# [param points] thinned to about [param step] apart, the first and last kept.
func _spaced(points: PackedVector3Array, step: float) -> PackedVector3Array:
	var kept: PackedVector3Array = PackedVector3Array()
	for point: Vector3 in points:
		if kept.is_empty() or Vector2(point.x - kept[-1].x, point.z - kept[-1].z).length() >= step:
			kept.append(point)
	if points.size() > 1 and kept[-1] != points[-1]:
		kept.append(points[-1])
	return kept


# Every puddle's patch in one mesh, its corners on the ground. COLOR.r is how
# far a corner lies below the ground round it (0.5 level), COLOR.g how far it
# is from the patch's middle (0 to 1), COLOR.b a number of the puddle's own.
func _patches(height: Callable) -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	for spot: Vector3 in spots:
		var wide: float = size * rng.randf_range(0.75, 1.15)
		var turn: float = rng.randf() * TAU
		var own: float = rng.randf()
		var first: int = vertices.size()
		for row: int in GRID:
			for column: int in GRID:
				var u: float = float(column) / float(GRID - 1) - 0.5
				var v: float = float(row) / float(GRID - 1) - 0.5
				var offset: Vector2 = Vector2(u, v).rotated(turn) * wide
				var x: float = spot.x + offset.x
				var z: float = spot.z + offset.y
				var here: float = height.call(x, z)
				if is_nan(here):
					here = spot.y
				var round_here: float = 0.0
				for k: int in 6:
					var a: float = TAU * float(k) / 6.0
					var felt: float = height.call(x + cos(a) * FEEL, z + sin(a) * FEEL)
					round_here += (here if is_nan(felt) else felt) / 6.0
				vertices.append(Vector3(x, here + LIFT, z))
				colours.append(Color(clampf(0.5 + (round_here - here) * 5.0, 0.0, 1.0),
						clampf(Vector2(u, v).length() * 2.0, 0.0, 1.0), own))
		for row: int in GRID - 1:
			for column: int in GRID - 1:
				var a: int = first + row * GRID + column
				indices.append_array([a, a + 1, a + GRID, a + 1, a + GRID + 1, a + GRID])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# The lamps the water mirrors, each as bright as its flame burns now, so a
# lamp the fog drowns goes out in the puddles too.
func _mirror_the_lamps() -> void:
	var spots_now: PackedVector4Array = PackedVector4Array()
	var colours: PackedVector4Array = PackedVector4Array()
	for lamp: Lantern in _lanterns:
		if not is_instance_valid(lamp):
			continue
		var at: Vector3 = lamp.global_position
		spots_now.append(Vector4(at.x, at.y, at.z, lamp.flame_burning()))
		var colour: Color = lamp.light_colour
		colours.append(Vector4(colour.r, colour.g, colour.b, 1.0))
	while spots_now.size() < LAMP_LIMIT:
		spots_now.append(Vector4.ZERO)
		colours.append(Vector4.ZERO)
	_material.set_shader_parameter(&"lamp_spot", spots_now)
	_material.set_shader_parameter(&"lamp_colour", colours)


func _nearest(lamps: PackedVector3Array, at: Vector2) -> float:
	var near: float = INF
	for lamp: Vector3 in lamps:
		near = minf(near, Vector2(lamp.x - at.x, lamp.z - at.y).length())
	return near
