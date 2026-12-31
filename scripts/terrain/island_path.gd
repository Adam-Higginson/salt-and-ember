@tool
class_name IslandPath
extends IslandCurve
## One of the home island's paths (#330), a line you drag in the editor: the
## stone steps where it climbs, the stepping stones on its landings and the
## pebbles and tufts along its edges are drawn along it ([PathLine] works out
## the line's turns and climb from the points, the same way as ever; see
## [PathStones]). Dependants (grime, motes, the stream's fords, the grass)
## ask [IslandPaths] about every path at once.
##
## Fit ground carves the corridor to the line's own height profile, blends it
## into the hillside over [member bank_width] and paints it earth.

## The group every path is in.
const GROUP: StringName = &"island_path"
## What the path's stones are drawn with.
const STONE_MATERIAL: Material = preload("res://assets/placeholder/materials/path_stone.tres")
## The texture slot the corridor is painted: worn earth.
const EARTH: int = 5
## How steeply a bank cut for the path rises (rise over run), and the
## shoulder below it (see [member bank_width]).
const BANK: float = 0.64
const SHOULDER: float = 0.42
const SHOULDER_WIDTH: float = 1.2

## How wide the walkway is, in metres: the ground this far either side of the
## line is laid at the path's height.
@export_range(0.5, 4.0, 0.05) var width: float = 1.7:
	set(value):
		width = value
		_settings_changed()
## How far from the line the ground is still reshaped by Fit ground, fading
## out by here, in metres.
@export_range(1.0, 20.0, 0.5) var bank_width: float = 6.0
## Pebbles and tufts: how many a metre of path (they are drawn from the same
## seed, so the same every run).
@export_range(0.0, 3.0, 0.05) var edge_density: float = 0.55

var _line: PathLine = null


func _enter_tree() -> void:
	super._enter_tree()
	if not curve_changed.is_connected(_forget_line):
		curve_changed.connect(_forget_line)
	if not rebuilt.is_connected(IslandPaths.invalidate):
		rebuilt.connect(IslandPaths.invalidate)


func _exit_tree() -> void:
	_line = null
	IslandPaths.invalidate()


## The path as it is walked (cleared when a point moves). Null with fewer than
## two points.
func line() -> PathLine:
	if _line == null and curve != null and curve.point_count >= 2:
		_line = PathLine.from_controls(world_points(), seed_value)
	return _line


func _group() -> StringName:
	return GROUP


func _build() -> void:
	var walked: PathLine = line()
	if walked == null:
		return
	var terrain: Terrain3D = ground()
	var stones: PathStones = PathStones.new()
	stones.name = "PathStones"
	stones.seed_value = seed_value
	stones.step_width = width - 0.2
	stones.stepping_stones = _has_stepping_stones()
	stones.ground = func(x: float, z: float) -> float:
		return GroundSnap.height_or_sea(terrain, x, z)
	Unsaved.keep_in_world(self, stones)
	var lines: Array[PathLine] = [walked]
	stones.build(STONE_MATERIAL, lines)
	_edge_clutter(walked, terrain)
	if not Engine.is_editor_hint() and terrain != null and not walked.steps.is_empty():
		_support_steps(walked, terrain)


func _has_stepping_stones() -> bool:
	return true


# Terrain triangles sometimes cut under the ends of a flight at a bend.
# Fill only those shallow dips. Keep the middle and the high bank on terrain.
func _support_steps(walked: PathLine, terrain: Terrain3D) -> void:
	var faces: PackedVector3Array = PackedVector3Array()
	var points: PackedVector3Array = walked.points
	var half: float = width * 0.5
	for side: float in [-1.0, 1.0]:
		var previous: Vector3 = Vector3.ZERO
		var edge: Vector3 = Vector3.ZERO
		var gap: float = INF
		for i: int in points.size():
			var at: Vector3 = points[i]
			var along: Vector3 = points[mini(i + 4, points.size() - 1)] - points[maxi(i - 4, 0)]
			var across: Vector3 = along.cross(Vector3.UP).normalized() * side
			var outer: Vector3 = at + across * (half + 0.25) - Vector3.UP * 0.13
			var ground_y: float = GroundSnap.height_at(terrain, outer.x, outer.z)
			var centre_y: float = GroundSnap.height_at(terrain, at.x, at.z)
			var depth: float = INF
			if ground_y > 0.0 and centre_y > 0.0 and absf(centre_y - at.y) <= 0.2:
				depth = outer.y - ground_y
			var deeper: float = maxf(depth, gap)
			if i > 0 and deeper > 0.0 and deeper < 0.72 and _near_step(walked, at):
				if side < 0.0:
					faces.append_array([previous, edge, outer, previous, outer, at])
				else:
					faces.append_array([previous, outer, edge, previous, at, outer])
			previous = at
			edge = outer
			gap = depth
	if faces.is_empty():
		return
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	var support: StaticBody3D = StaticBody3D.new()
	support.name = "StepSupport"
	support.add_child(collider)
	Unsaved.keep_in_world(self, support)


func _near_step(walked: PathLine, at: Vector3) -> bool:
	for step: Vector4 in walked.steps:
		if at.distance_squared_to(Vector3(step.x, step.y, step.z)) < 0.64:
			return true
	return false


func _fit_band() -> Rect2:
	var box: Rect2 = Rect2()
	var first: bool = true
	for at: Vector3 in world_points():
		var here: Rect2 = Rect2(at.x, at.z, 0.0, 0.0)
		box = here if first else box.expand(Vector2(at.x, at.z)).merge(here)
		first = false
	return box.grow(bank_width)


func _fit(data: Terrain3DData) -> void:
	var walked: PathLine = line()
	var terrain: Terrain3D = ground()
	if walked == null or terrain == null:
		return
	var half: float = width * 0.5
	for at: Vector2 in vertices_in(terrain, _fit_band()):
		var near: Vector2 = _nearest_on(walked, at)
		if near.x > bank_width:
			continue
		var here: float = data.get_height(Vector3(at.x, 0.0, at.y))
		if is_nan(here):
			continue
		var out: float = maxf(near.x - half, 0.0)
		var highest: float = near.y + BANK * out
		var drop: float = SHOULDER * minf(out, SHOULDER_WIDTH) \
				+ 3.0 * maxf(out - SHOULDER_WIDTH, 0.0)
		var lowest: float = near.y - drop
		var laid: float = clampf(here, lowest, highest) if lowest <= highest else near.y
		if near.x <= half:
			laid = near.y
		var weight: float = 1.0 - smoothstep(bank_width - 2.5, bank_width, near.x)
		data.set_height(Vector3(at.x, 0.0, at.y), lerpf(here, laid, weight))
		if near.x <= half + 0.35:
			paint(data, at.x, at.y, EARTH)


func _off_ground_report() -> PackedStringArray:
	var report: PackedStringArray = PackedStringArray()
	var terrain: Terrain3D = ground()
	var walked: PathLine = line()
	if terrain == null or walked == null:
		return report
	var off: int = 0
	for at: Vector3 in walked.points:
		var height: float = GroundSnap.height_at(terrain, at.x, at.z)
		if not is_nan(height) and absf(at.y - height) > OFF_GROUND:
			off += 1
	if off > 0:
		report.append(("%d places on the path are more than %.1f m off the ground. Press "
				+ "Fit ground, or move the points.") % [off, OFF_GROUND])
	return report


func _forget_line() -> void:
	_line = null
	IslandPaths.invalidate()


func _settings_changed() -> void:
	_line = null
	super._settings_changed()


## The nearest the walked line comes to [param at]: distance, and its height.
func _nearest_on(walked: PathLine, at: Vector2) -> Vector2:
	var best: Vector2 = Vector2(INF, 0.0)
	for i: int in walked.points.size() - 1:
		var a3: Vector3 = walked.points[i]
		var b3: Vector3 = walked.points[i + 1]
		var a: Vector2 = Vector2(a3.x, a3.z)
		var ab: Vector2 = Vector2(b3.x, b3.z) - a
		var t: float = clampf((at - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
		var d: float = at.distance_to(a + ab * t)
		if d < best.x:
			best = Vector2(d, lerpf(a3.y, b3.y, t))
	return best


## Pebbles and tufts of grass along both edges, every metre or so, from the
## same seed.
func _edge_clutter(walked: PathLine, terrain: Terrain3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	var spots: Array[IslandSpot] = []
	var benches: Array[Node] = get_tree().get_nodes_in_group(&"path_bench")
	var landings: Array[Node] = get_tree().get_nodes_in_group(&"path_landing")
	var at_every: float = 1.0 / maxf(edge_density, 0.01)
	var next: float = rng.randf_range(0.0, at_every)
	var run: float = 0.0
	for i: int in walked.points.size() - 1:
		var a: Vector3 = walked.points[i]
		var b: Vector3 = walked.points[i + 1]
		var flat: Vector2 = Vector2(b.x - a.x, b.z - a.z)
		var length: float = flat.length()
		if length < 0.001:
			continue
		var along: Vector2 = flat / length
		while next < run + length:
			var share: float = (next - run) / length
			next += at_every * rng.randf_range(0.5, 1.4)
			var side: float = 1.0 if rng.randf() < 0.5 else -1.0
			var out: float = width * 0.5 + rng.randf_range(0.2, 0.75)
			var pebble: bool = rng.randf() < 0.4
			var size: float = rng.randf()
			var base: Vector2 = Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), share)
			var spot_at: Vector2 = base + along.orthogonal() * side * out
			var height: float = GroundSnap.height_at(terrain, spot_at.x, spot_at.y) \
					if terrain != null else lerpf(a.y, b.y, share)
			if is_nan(height) or absf(height - lerpf(a.y, b.y, share)) > 0.25:
				continue
			var spot: IslandSpot = IslandSpot.new()
			spot.yaw = rng.randf() * TAU
			spot.lean = Vector2(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08))
			spot.position = Vector3(spot_at.x, height, spot_at.y)
			if pebble:
				spot.kind = IslandSpot.Kind.PEBBLE
				spot.model = IslandModels.PATH_PEBBLES[rng.randi() % IslandModels.PATH_PEBBLES.size()]
				spot.size = lerpf(0.1, 0.2, size)
			else:
				spot.kind = IslandSpot.Kind.TUFT
				spot.model = IslandModels.TUFTS[rng.randi() % IslandModels.TUFTS.size()]
				spot.size = lerpf(0.45, 0.8, size) if spot.model.contains("Tall") \
						else lerpf(0.3, 0.55, size)
			# Reject after the last random draw so later tufts and stones stay put.
			if not _under_bench(spot.position, benches) \
					and not PathStones.on_landing(spot.position, landings, spot.size * 0.5):
				spots.append(spot)
		run += length
	if spots.is_empty():
		return
	var plants: IslandPlants = IslandPlants.new()
	plants.name = "Edges"
	Unsaved.keep_in_world(self, plants)
	plants.populate(spots)


# The worn patch runs from just behind the seat to the end of the foot space.
# The front of a bench is its local +Z. Leave the bank above it undisturbed.
func _under_bench(at: Vector3, benches: Array[Node]) -> bool:
	for node: Node in benches:
		var bench: Node3D = node as Node3D
		if bench == null:
			continue
		var local: Vector3 = bench.to_local(at)
		if absf(local.y) < 0.45 and absf(local.x) < 1.18 and local.z > -0.42 and local.z < 1.0:
			return true
	return false
