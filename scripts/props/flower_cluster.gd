@tool
class_name FlowerCluster
extends Node3D
## A clump of wild flowers all of one colour: heather purple, foxglove pink or
## daisy white. Real flowers grow in patches, so a village looks loved when a
## few clear colour clumps sit by a door or along a wall, not when every
## flower is a different colour scattered evenly. Place a few of these, give
## each a colour, and make some tall and loose, some low and thick.
##
## The whole clump is one draw call (a MultiMesh) with no textures: petals,
## bells and leaves are modelled here, and shaders/flower_cluster.gdshader
## paints them, moves them in the island's shared wind and lights them softly. The flowers
## stand on the ground wherever the clump is, once the terrain has loaded.

enum Kind { HEATHER, FOXGLOVE, DAISY }

## Which flower the clump is.
@export var kind: Kind = Kind.HEATHER:
	set(value):
		kind = value
		_rebuild()
## How many flowers.
@export_range(1, 300) var count: int = 50:
	set(value):
		count = value
		_rebuild()
## How wide the clump is, in metres: thick at the middle, ragged at the edge.
@export_range(0.1, 5.0, 0.05) var radius: float = 1.0:
	set(value):
		radius = value
		_rebuild()
## How tall the flowers are, in metres (a heather is low, a foxglove tall).
@export_range(0.1, 2.0, 0.01) var height: float = 0.5:
	set(value):
		height = value
		_rebuild()
## Makes this clump's flowers its own.
@export var seed_value: int = 1:
	set(value):
		seed_value = value
		_rebuild()
## Stand each flower on the ground (the island's Terrain3D) rather than on this
## node's own height.
@export var follow_ground: bool = true:
	set(value):
		follow_ground = value
		_rebuild()
## How much of the island's wind they take, 1 follows it.
@export_range(0.0, 2.5, 0.05) var wind_strength: float = 1.0:
	set(value):
		wind_strength = value
		_apply_look()
## Overrides the usual colour of the petals, if you want a different flower
## altogether (white by default for daisies; leave blank to use the kind's own).
@export var petal_colour: Color = Color(0, 0, 0, 0):
	set(value):
		petal_colour = value
		_apply_look()

## How far round the stalk each bell is from the one below, as plants grow.
const GOLDEN_TURN: float = 2.39996
## How far a flower's plain version strays from it, in metres of a flower one
## metre tall: Godot draws it once that is under a pixel.
const PLAIN_ERROR: float = 0.015
const SHADER: Shader = preload("res://shaders/flower_cluster.gdshader")
## Each kind's petals, shadow side, and (for daisies) eye.
const PETALS: Array[Color] = [Color(0.68, 0.36, 0.76), Color(0.9, 0.42, 0.62),
		Color(0.95, 0.92, 0.85)]
const DEEPS: Array[Color] = [Color(0.42, 0.17, 0.52), Color(0.62, 0.18, 0.4),
		Color(0.6, 0.56, 0.6)]

## The flowers it draws: a child that is not saved with the scene (it is
## rebuilt from the settings above).
var drawn: MultiMeshInstance3D = null
var _material: ShaderMaterial = null
var _regrounding: bool = false


func _ready() -> void:
	# So the flowers can settle onto the new ground when the clump is moved.
	set_notify_transform(true)
	_rebuild()
	if follow_ground:
		# Deferred, so the terrain has loaded wherever it is in the tree.
		_rebuild.call_deferred()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var terrain: Terrain3D = null
	if follow_ground:
		terrain = get_tree().get_first_node_in_group(GroundSnap.GROUND_GROUP) as Terrain3D
	var made: MultiMesh = MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = true
	made.mesh = _flower_mesh()
	made.instance_count = count
	for i: int in count:
		# A clump is thick at its middle and ragged at its edge.
		var distance: float = radius * pow(rng.randf(), 0.7)
		var angle: float = rng.randf() * TAU
		var local: Vector3 = Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		if terrain != null:
			var world: Vector3 = global_transform * local
			var ground: float = GroundSnap.height_at(terrain, world.x, world.z)
			if not is_nan(ground):
				local.y = (global_transform.affine_inverse() * Vector3(world.x, ground, world.z)).y
		# Taller at the middle, shorter at the edge, each its own height.
		var tall: float = height * rng.randf_range(0.75, 1.2) * lerpf(1.0, 0.7, distance / radius)
		var orient: Basis = Basis(Vector3.UP, rng.randf() * TAU)
		orient = orient * Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), 0.0,
				rng.randf_range(-0.12, 0.12)))
		orient = orient.scaled(Vector3(tall, tall, tall))
		made.set_instance_transform(i, Transform3D(orient, local))
		made.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0.0, 0.0))
	_drawing().multimesh = made
	_apply_look()


func _apply_look() -> void:
	if drawn == null or drawn.multimesh == null:
		return
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	var petals: Color = PETALS[kind] if petal_colour.a < 0.01 else petal_colour
	_material.set_shader_parameter("head_colour", petals)
	_material.set_shader_parameter("head_deep", DEEPS[kind])
	_material.set_shader_parameter("wind_scale", wind_strength)
	drawn.material_override = _material


## One flower, one metre tall (each instance is scaled to its own height), and
## a plain version of it (#714's way) that Godot draws once it is too far off
## to tell. Vertex colour: red is the part (0 green, 0.5 a daisy's eye, 1 a
## petal) and green is how deep in the shade of the flower the point is.
func _flower_mesh() -> ArrayMesh:
	var shape: Shape = Shape.new()
	match kind:
		Kind.HEATHER:
			_heather(shape)
		Kind.FOXGLOVE:
			_foxglove(shape)
		Kind.DAISY:
			_daisy(shape)
	return shape.mesh()


# Three woody sprigs fanning out from one tuft, thick with little bells.
func _heather(shape: Shape) -> void:
	var tops: PackedVector3Array = [Vector3(-0.24, 0.88, 0.1), Vector3(0.03, 1.0, -0.2),
			Vector3(0.26, 0.8, 0.12)]
	for sprig: int in tops.size():
		var top: Vector3 = tops[sprig]
		shape.stem(Vector3.ZERO, top, 0.018)
		for i: int in 11:
			var up: float = i / 10.0
			var around: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * GOLDEN_TURN + sprig)
			var size: float = lerpf(0.125, 0.065, up)
			shape.bud(top * lerpf(0.36, 1.0, up) + around * size * 0.2,
					(around + Vector3.UP * 0.7).normalized(), size, up)
		shape.spindle(top * 0.3, top * 1.04, 0.1)


# A tall spire: bells hanging all round it, big at the foot, buds at the tip.
func _foxglove(shape: Shape) -> void:
	shape.stem(Vector3.ZERO, Vector3(0.0, 0.98, 0.0), 0.017)
	for i: int in 4:
		shape.leaf(Vector3.ZERO, i * TAU / 4.0 + 0.3, 0.24, 0.05)
	for i: int in 13:
		var up: float = i / 12.0
		var around: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * GOLDEN_TURN)
		var at: Vector3 = Vector3(0.0, lerpf(0.36, 0.95, up), 0.0)
		if i < 10:
			shape.bell(at, (around + Vector3.DOWN * 0.75).normalized(), lerpf(0.125, 0.065, up))
		else:
			shape.bud(at + around * 0.018, around, 0.04, 0.7)
	shape.spindle(Vector3(0.0, 0.28, 0.0), Vector3(0.0, 1.0, 0.0), 0.12)


# One face of cupped petals round a domed eye, tipped to be seen from a path.
func _daisy(shape: Shape) -> void:
	var neck: Vector3 = Vector3(0.03, 0.9, 0.0)
	shape.stem(Vector3.ZERO, neck, 0.014)
	for i: int in 3:
		shape.leaf(Vector3.ZERO, i * TAU / 3.0, 0.16, 0.035)
	shape.face(neck, Basis(Vector3.FORWARD, 0.65), 0.17, 10)


## Gathers one flower's triangles: the whole flower, and its plain version.
class Shape:
	## A bell's rings, from its neck to its mouth: how far out, how wide.
	const LONG: PackedFloat32Array = [0.05, 0.55, 1.0]
	const WIDE: PackedFloat32Array = [0.14, 0.3, 0.42]

	var _points: PackedVector3Array = PackedVector3Array()
	var _normals: PackedVector3Array = PackedVector3Array()
	var _colours: PackedColorArray = PackedColorArray()
	var _whole: PackedInt32Array = PackedInt32Array()
	var _plain: PackedInt32Array = PackedInt32Array()

	func mesh() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colours
		arrays[Mesh.ARRAY_INDEX] = _whole
		var made: ArrayMesh = ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {PLAIN_ERROR: _plain})
		return made

	## A three-sided stalk, narrowing to its top. Near and far.
	func stem(foot: Vector3, top: Vector3, half: float) -> void:
		var ring: int = _points.size()
		for i: int in 3:
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
			_point(foot + out * half, out, 0.0, 0.6)
		var tip: int = _point(top, Vector3.UP, 0.0, 0.0)
		for i: int in 3:
			_both(ring + i, ring + (i + 1) % 3, tip)

	## A leaf lying out from the foot, folded a little along its middle.
	func leaf(foot: Vector3, turn: float, long: float, half: float) -> void:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn)
		var across: Vector3 = out.cross(Vector3.UP)
		var middle: Vector3 = foot + out * long * 0.5 + Vector3.UP * long * 0.5
		var root: int = _point(foot, Vector3.UP, 0.0, 0.8)
		var left: int = _point(middle - across * half, Vector3.UP - across * 0.5, 0.0, 0.3)
		var right: int = _point(middle + across * half, Vector3.UP + across * 0.5, 0.0, 0.3)
		var tip: int = _point(foot + out * long + Vector3.UP * long * 0.45, Vector3.UP, 0.0, 0.0)
		_near(root, left, tip)
		_near(root, tip, right)

	## A small closed bud or floret, paler at its outer end.
	func bud(at: Vector3, out: Vector3, size: float, up: float) -> void:
		var side: Vector3 = out.cross(Vector3.FORWARD).normalized()
		var foot: int = _point(at, -out, 1.0, 0.7 - up * 0.3)
		var ring: int = _points.size()
		for i: int in 4:
			var to: Vector3 = side.rotated(out, TAU * i / 4.0)
			_point(at + (out * 0.45 + to * 0.42) * size, to + out * 0.3, 1.0, 0.25 - up * 0.2)
		var tip: int = _point(at + out * size, out, 1.0, 0.0)
		for i: int in 4:
			_near(ring + i, ring + (i + 1) % 4, foot)
			_near(ring + i, ring + (i + 1) % 4, tip)

	## A foxglove's bell from [param at] along [param out], its mouth flared
	## and dark inside.
	func bell(at: Vector3, out: Vector3, long: float) -> void:
		var side: Vector3 = out.cross(Vector3.UP).normalized()
		var ring: int = _points.size()
		for r: int in 3:
			var far: float = LONG[r]
			var wide: float = WIDE[r]
			for i: int in 5:
				var to: Vector3 = side.rotated(out, TAU * i / 5.0)
				_point(at + (out * far + to * wide) * long, to, 1.0, 0.5 - r * 0.25)
		var throat: int = _point(at + out * long * 0.55, out, 1.0, 1.0)
		for i: int in 5:
			var next: int = (i + 1) % 5
			for low: int in [ring, ring + 5]:
				_near(low + i, low + next, low + 5 + i)
				_near(low + next, low + 5 + next, low + 5 + i)
			_near(ring + 10 + i, ring + 10 + next, throat)

	## A daisy's face: [param petals] petals and a domed eye.
	func face(at: Vector3, tip_by: Basis, half: float, petals: int) -> void:
		var up: Vector3 = tip_by * Vector3.UP
		var heart: int = _point(at, up, 1.0, 0.9)
		for i: int in petals:
			var turn: float = TAU * i / petals
			var wide: float = TAU / petals * 0.52
			# Every other petal sits a little higher, so they read as petals.
			var lift: float = 0.012 if i % 2 == 0 else 0.03
			var left: int = _point(at + tip_by * _rim(turn - wide, half * 0.72, lift), up, 1.0, 0.3)
			var right: int = _point(at + tip_by * _rim(turn + wide, half * 0.72, lift), up, 1.0, 0.3)
			var end: int = _point(at + tip_by * _rim(turn, half, lift - 0.008), up, 1.0, 0.0)
			_both(heart, left, right)
			_near(left, end, right)
		var ring: int = _points.size()
		for i: int in 6:
			var to: Vector3 = tip_by * _rim(TAU * i / 6.0, 0.055, 0.02)
			_point(at + to, to.normalized() + up, 0.5, 0.5)
		var crown: int = _point(at + up * 0.055, up, 0.5, 0.0)
		for i: int in 6:
			_both(ring + i, ring + (i + 1) % 6, crown)

	## The far version of a flowering spike: one four-sided spindle.
	func spindle(foot: Vector3, top: Vector3, half: float) -> void:
		var low: int = _point(foot, Vector3.UP, 1.0, 0.8)
		var ring: int = _points.size()
		for i: int in 4:
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0)
			_point(foot.lerp(top, 0.35) + out * half, out, 1.0, 0.35)
		var high: int = _point(top, Vector3.UP, 1.0, 0.0)
		for i: int in 4:
			var next: int = ring + (i + 1) % 4
			_plain.append_array([low, ring + i, next, ring + i, high, next])

	func _rim(turn: float, far: float, lift: float) -> Vector3:
		return Vector3(cos(turn) * far, lift, sin(turn) * far)

	func _point(at: Vector3, normal: Vector3, part: float, deep: float) -> int:
		_points.append(at)
		_normals.append(normal.normalized())
		_colours.append(Color(part, deep, 0.0))
		return _points.size() - 1

	func _near(a: int, b: int, c: int) -> void:
		_whole.append_array([a, b, c])

	func _both(a: int, b: int, c: int) -> void:
		_near(a, b, c)
		_plain.append_array([a, b, c])


func _drawing() -> MultiMeshInstance3D:
	if drawn == null:
		drawn = MultiMeshInstance3D.new()
		drawn.name = "Drawn"
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# No owner: it is drawn fresh each time and never saved.
		add_child(drawn)
	return drawn


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and follow_ground and not _regrounding:
		# One rebuild after a drag or a move, not one for every step of it.
		_regrounding = true
		_reground.call_deferred()


func _reground() -> void:
	_regrounding = false
	_rebuild()
