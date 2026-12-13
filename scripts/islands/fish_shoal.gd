class_name FishShoal
extends MultiMeshInstance3D
## A shoal of small fish in the shallows, cruising a lazy figure of eight
## over the drop-off. Come too close and they dart away. Looks only: they
## can't be caught (yet).
##
## The fish are one [MultiMesh] (a little low-poly fish, made here in code,
## drawn many times). Every frame each fish is put at its place on the
## shoal's path, a little behind the one in front, so they follow one
## another round like a real school.

## Emitted when something comes too close and the shoal darts off.
signal startled

## How long a startled shoal keeps darting, in seconds.
const DART_SECONDS: float = 1.6
## How many times faster a darting shoal swims.
const DART_SPEED: float = 3.6

## The lie of the land (and the seabed) they swim over.
@export var shape: IslandShape
## Where along the beach the shoal lives (its X).
@export var home_x: float = 0.0
## How far out from the waterline it lives, in metres.
@export var out_by: float = 7.5
## How far it roams from home: along the beach, and in and out.
@export var roam: Vector2 = Vector2(7.0, 2.2)
## How many fish.
@export var count: int = 26
## Which shoal you get: where each fish swims in it.
@export var shoal_seed: int = 1
## How fast it cruises, in metres a second.
@export var speed: float = 0.9
## How long a fish is, in metres.
@export var fish_length: float = 0.3
## How far below the surface they swim, where the water's deep enough.
@export var swim_depth: float = 0.7
## Who they dart away from (the player).
@export var wary_of: Node3D
## How close that may come before they dart, in metres.
@export var startle_within: float = 3.5

var _phase: float = 0.0
var _dart_left: float = 0.0
# For each fish: how far behind the leader it swims (as phase), and its own
# place in the shoal (sideways, up and down).
var _lags: PackedFloat32Array = PackedFloat32Array()
var _places: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	# The fish are placed afresh every drawn frame, so there's nothing for
	# Godot to smooth between physics ticks.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = shoal_seed
	_phase = random.randf_range(0.0, TAU)
	_lags.resize(count)
	_places.resize(count)
	for index: int in count:
		_lags[index] = random.randf_range(0.0, 0.5)
		_places[index] = Vector3(
			random.randf_range(-0.7, 0.7),
			random.randf_range(-0.22, 0.22),
			random.randf_range(-0.7, 0.7)
		)
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = fish_mesh()
	many.instance_count = count
	multimesh = many
	# The fish wander well away from this node's own spot.
	custom_aabb = AABB(Vector3(-200.0, -20.0, -200.0), Vector3(400.0, 40.0, 400.0))
	_place_fish()


func _process(delta: float) -> void:
	if shape == null:
		return
	if _dart_left > 0.0:
		_dart_left = maxf(0.0, _dart_left - delta)
	elif _too_close():
		startle()
	var swimming: float = speed * (DART_SPEED if is_darting() else 1.0)
	_phase = fmod(_phase + swimming / maxf(roam.x, 0.1) * delta, TAU)
	_place_fish()


## Whether the shoal is darting away from something right now.
func is_darting() -> bool:
	return _dart_left > 0.0


## Makes the shoal dart off, as if something had come too close.
func startle() -> void:
	_dart_left = DART_SECONDS
	startled.emit()


## Where the middle of the shoal is at [param phase] of its round (0 to TAU):
## a figure of eight about its home, in the water.
func centre_at(phase: float) -> Vector3:
	var x: float = home_x + sin(phase) * roam.x
	var z: float = shape.shore_line(x) + out_by + sin(phase * 2.0) * roam.y
	return Vector3(x, _swim_height(x, z, 0.0), z)


## Where the middle of the shoal is now.
func centre() -> Vector3:
	return centre_at(_phase)


## Where fish number [param index] is now.
func fish_position(index: int) -> Vector3:
	return _fish_transform(index).origin


## One herring facing -Z. Each section describes distance from the nose,
## half-width and half-height. The shader paints the flank in body coordinates.
static func fish_mesh() -> ArrayMesh:
	var sections: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0), Vector3(0.09, 0.049, 0.057),
		Vector3(0.21, 0.068, 0.096), Vector3(0.36, 0.073, 0.108),
		Vector3(0.53, 0.059, 0.09), Vector3(0.68, 0.036, 0.052),
		Vector3(0.79, 0.017, 0.026), Vector3(0.86, 0.0, 0.0),
	]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in range(1, sections.size()):
		var front: Vector3 = sections[ring - 1]
		var rear: Vector3 = sections[ring]
		for side: int in 10:
			var a: Vector2 = Vector2.from_angle(TAU * side / 10.0)
			var b: Vector2 = Vector2.from_angle(TAU * ((side + 1) % 10) / 10.0)
			var fa: Vector3 = Vector3(a.x * front.y, a.y * front.z, front.x - 0.5)
			var fb: Vector3 = Vector3(b.x * front.y, b.y * front.z, front.x - 0.5)
			var ra: Vector3 = Vector3(a.x * rear.y, a.y * rear.z, rear.x - 0.5)
			var rb: Vector3 = Vector3(b.x * rear.y, b.y * rear.z, rear.x - 0.5)
			if front.y > 0.0:
				_triangle(tool, fa, ra, fb)
			if rear.y > 0.0:
				_triangle(tool, fb, ra, rb)
	# Keep the mirrored fin normals separate where the tail lobes meet.
	tool.set_smooth_group(-1)
	# Forked tail, a short dorsal and paired swept pectorals.
	for sign_x: float in [-1.0, 1.0]:
		_triangle(tool, Vector3(0, 0, 0.27), Vector3(0, 0, 0.40),
				Vector3(0, sign_x * 0.14, 0.5))
		_triangle(tool, Vector3(0, 0, 0.27), Vector3(0, sign_x * 0.14, 0.5),
				Vector3(0, sign_x * 0.078, 0.355))
		_triangle(tool, Vector3(sign_x * 0.055, 0.0, -0.27),
				Vector3(sign_x * 0.063, -0.044, -0.17),
				Vector3(sign_x * 0.138, -0.063, -0.07))
	_triangle(tool, Vector3(0, 0.087, -0.13), Vector3(0, 0.164, 0.02),
			Vector3(0, 0.064, 0.10))
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for point: Vector3 in [a, b, c]:
		tool.set_uv(Vector2(point.z + 0.5, point.y + 0.5))
		tool.add_vertex(point)


func _place_fish() -> void:
	if shape == null or multimesh == null:
		return
	for index: int in count:
		multimesh.set_instance_transform(index, _fish_transform(index))


func _fish_transform(index: int) -> Transform3D:
	var phase: float = _phase - _lags[index]
	var here: Vector3 = centre_at(phase)
	var ahead: Vector3 = centre_at(phase + 0.05)
	var heading: Vector3 = ahead - here
	heading.y = 0.0
	if heading.length() < 0.0001:
		heading = Vector3.RIGHT
	heading = heading.normalized()
	var side: Vector3 = Vector3(-heading.z, 0.0, heading.x)
	var place: Vector3 = _places[index]
	# A darting shoal strings out along its path.
	var spread: float = 1.6 if is_darting() else 1.0
	var spot: Vector3 = here + side * place.x + heading * place.z * spread
	spot.y = _swim_height(spot.x, spot.z, place.y)
	var facing: Basis = Basis.looking_at(heading, Vector3.UP).scaled(Vector3.ONE * fish_length)
	return Transform3D(facing, spot)


# The height a fish swims at over a spot: [member swim_depth] down, but never
# closer to the seabed than a hand's width, and never out of the water.
func _swim_height(x: float, z: float, offset: float) -> float:
	var seabed: float = shape.height_at(x, z)
	return minf(maxf(-swim_depth + offset, seabed + 0.12), -maxf(0.06, fish_length * 0.20))


func _too_close() -> bool:
	if wary_of == null or not is_instance_valid(wary_of):
		return false
	var away: Vector3 = wary_of.global_position - centre()
	away.y = 0.0
	return away.length() < startle_within
