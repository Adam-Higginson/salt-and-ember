@tool
class_name IslandStream
extends IslandCurve
## The home island's stream (#330), a line you drag in the editor from its
## spring to the sea. The points are only the course (x, z; their heights are
## ignored): the line is rounded [member rounding_passes] times, and the
## water then follows the ground: pools where it levels, falls where it
## drops, plunge pools at their feet ([StreamWater]). Where a walked path
## crosses it there is a ford of stepping stones ([IslandPaths]).
##
## Fit ground digs the bed [member deep] below the banks along the course and
## paints it stream bed (wet rock where it is steep).

## The group the stream is in.
const GROUP: StringName = &"island_stream"
## The texture slots the bed is painted: stream bed, and wet rock.
const STREAM_BED: int = 6
const WET_ROCK: int = 2
## A bed steeper than this (rise over run) is painted wet rock.
const STEEP: float = 0.6

## Half the width of the flat bed, how far its banks reach beyond that, and
## how far the bed lies below the ground it runs through, in metres.
@export_range(0.2, 4.0, 0.05) var bed: float = 1.0:
	set(value):
		bed = value
		_settings_changed()
@export_range(0.2, 6.0, 0.1) var bank: float = 1.5
@export_range(0.1, 2.0, 0.05) var deep: float = 0.55
## How much the width swells and narrows along the way (a share of it).
@export_range(0.0, 1.0, 0.05) var swell: float = 0.45:
	set(value):
		swell = value
		_settings_changed()
## How far from its end it runs over a beach, spread thin, in metres (0: it falls straight
## into the sea).
@export_range(0.0, 10.0, 0.1) var runnel: float = 0.0:
	set(value):
		runnel = value
		_settings_changed()
## How loud the tallest waterfall is, in decibels; the lower ones follow it.
@export_range(-40.0, 6.0, 0.5) var falls_db: float = -4.0:
	set(value):
		falls_db = value
		_settings_changed()
## How loud the water running between the falls is, in decibels.
@export_range(-40.0, 6.0, 0.5) var running_db: float = -4.0:
	set(value):
		running_db = value
		_settings_changed()
## How many times the line's corners are cut to round them.
@export_range(0, 4) var rounding_passes: int = 2:
	set(value):
		rounding_passes = value
		_settings_changed()

var water: StreamWater = null


func _enter_tree() -> void:
	super._enter_tree()
	# A path that moves changes where the fords are.
	if is_inside_tree() and not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _ready() -> void:
	for node: Node in get_tree().get_nodes_in_group(IslandPath.GROUP):
		_follow(node as IslandPath)
	super._ready()


func _group() -> StringName:
	return GROUP


## The course, rounded: x, z from the spring down.
func course() -> PackedVector2Array:
	var line: PackedVector2Array = PackedVector2Array()
	for at: Vector3 in world_points():
		line.append(Vector2(at.x, at.z))
	for pass_index: int in rounding_passes:
		if line.size() < 3:
			break
		var rounded: PackedVector2Array = PackedVector2Array([line[0]])
		for i: int in line.size() - 1:
			rounded.append(line[i].lerp(line[i + 1], 0.25))
			rounded.append(line[i].lerp(line[i + 1], 0.75))
		rounded.append(line[line.size() - 1])
		line = rounded
	return line


func _build() -> void:
	var terrain: Terrain3D = ground()
	if terrain == null:
		return
	var tree: SceneTree = get_tree()
	water = StreamWater.new()
	water.name = "StreamWater"
	water.course = course()
	water.bed = bed
	water.swell_amount = swell
	water.runnel = runnel
	water.falls_db = falls_db
	water.running_db = running_db
	water.seed_value = seed_value
	water.ground = func(x: float, z: float) -> float:
		return GroundSnap.height_at(terrain, x, z)
	water.ground_over = func(x: float, z: float) -> float:
		return GroundSnap.height_over(terrain, x, z)
	water.path_distance = func(x: float, z: float) -> float:
		return IslandPaths.nearest(tree, x, z).x
	var walked: Array[PackedVector3Array] = IslandPaths.walked(tree, StreamWater.STEPPING_EVERY)
	water.walked_paths = walked
	Unsaved.keep_in_world(self, water)
	water.build(IslandPath.STONE_MATERIAL)
	_settle_in()


func _take(other: IslandCurve) -> void:
	water = (other as IslandStream).water
	(other as IslandStream).water = null


func _settle_in() -> void:
	var terrain: Terrain3D = ground()
	if terrain != null and not Engine.is_editor_hint():
		terrain.render_layers |= Waterfall.WET_LAYER


func _fit_band() -> Rect2:
	var line: PackedVector2Array = course()
	if line.is_empty():
		return Rect2()
	var box: Rect2 = Rect2(line[0], Vector2.ZERO)
	for at: Vector2 in line:
		box = box.expand(at)
	return box.grow(bed * 1.6 + bank + 1.0)


func _fit(data: Terrain3DData) -> void:
	var terrain: Terrain3D = ground()
	var line: PackedVector2Array = course()
	if terrain == null or line.size() < 2:
		return
	# The bed under the course, every half metre: the lowest the ground has
	# been upstream, less its depth, so the water never runs uphill.
	var samples: PackedVector4Array = PackedVector4Array()
	var level: float = INF
	var far: float = 0.0
	for i: int in line.size() - 1:
		var piece: float = line[i].distance_to(line[i + 1])
		var at: float = 0.0
		while at < piece:
			var point: Vector2 = line[i].lerp(line[i + 1], at / maxf(piece, 0.0001))
			# Read from the banks, past where the bed is cut, so fitting again
			# digs no deeper.
			var ground_here: float = _bank_height(terrain, line, i, point)
			if not is_nan(ground_here):
				level = minf(level, ground_here)
				samples.append(Vector4(point.x, point.y, level - deep, far + at))
			at += 0.5
		far += piece
	if samples.is_empty():
		return
	var carved: Dictionary[Vector2i, float] = {}
	for at: Vector2 in vertices_in(terrain, _fit_band()):
		var best: float = INF
		var floor_here: float = 0.0
		var along: float = 0.0
		for s: Vector4 in samples:
			var d: float = at.distance_to(Vector2(s.x, s.y))
			if d < best:
				best = d
				floor_here = s.z
				along = s.w
		var half: float = bed * width_share(along)
		if best > half + bank:
			continue
		var here: float = data.get_height(Vector3(at.x, 0.0, at.y))
		if is_nan(here):
			continue
		var target: float = floor_here
		if best > half:
			target = lerpf(floor_here, here, smoothstep(0.0, 1.0, (best - half) / bank))
		var made: float = minf(here, target)
		data.set_height(Vector3(at.x, 0.0, at.y), made)
		if best <= half:
			carved[Vector2i(roundi(at.x / terrain.vertex_spacing),
					roundi(at.y / terrain.vertex_spacing))] = made
			paint(data, at.x, at.y, STREAM_BED)
	# Wet rock where the bed is steep: compare each carved vertex with its
	# neighbour one step downstream-ish (any carved neighbour a step away).
	var step: float = terrain.vertex_spacing
	for key: Vector2i in carved:
		var here_h: float = carved[key]
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: Vector2i = key + offset
			if carved.has(other) and absf(carved[other] - here_h) / step > STEEP:
				paint(data, key.x * step, key.y * step, WET_ROCK)
				paint(data, other.x * step, other.y * step, WET_ROCK)


## The ground's height on the banks either side of [param point], on piece
## [param index] of [param line], beyond the width the fit works in.
func _bank_height(terrain: Terrain3D, line: PackedVector2Array, index: int,
		point: Vector2) -> float:
	var along: Vector2 = (line[index + 1] - line[index]).normalized()
	var side: Vector2 = along.orthogonal() * (bed * 2.0 + bank + 0.5)
	var left: float = GroundSnap.height_at(terrain, point.x + side.x, point.y + side.y)
	var right: float = GroundSnap.height_at(terrain, point.x - side.x, point.y - side.y)
	if is_nan(left) or is_nan(right):
		return GroundSnap.height_at(terrain, point.x, point.y)
	return (left + right) * 0.5


## The width at [param far] metres along, as a multiple of [member bed].
func width_share(far: float) -> float:
	var shape: float = 0.5 + 0.5 * sin(far * 0.83 + 1.3) * sin(far * 0.31 + 0.4)
	var pool: float = 1.0 - smoothstep(0.0, 3.0, far)
	return 0.8 + swell * shape + 0.6 * pool


func _off_ground_report() -> PackedStringArray:
	var report: PackedStringArray = PackedStringArray()
	if curve != null and curve.point_count >= 2 and course().size() < 2:
		report.append("The course is too short to follow.")
	return report


func _on_node_added(node: Node) -> void:
	_follow(node as IslandPath)


## Rebuilds (after the usual wait) when [param path] does, since the fords
## are where the paths cross.
func _follow(path: IslandPath) -> void:
	if path != null and not path.rebuilt.is_connected(_on_curve_changed):
		path.rebuilt.connect(_on_curve_changed)
