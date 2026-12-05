class_name Moths
extends MultiMeshInstance3D
## A few moths flitting round each lit lamp (#258). One [MultiMesh] draws them
## all (each a pair of tiny wing quads), and each moth's wander is a sum of
## sines of the time, so it's the same for a given seed and needs no physics.
## A lantern that's put out loses its moths.

## How many moths go round each lamp.
@export var per_lamp: int = 3
## The same seed makes the same moths.
@export var seed_value: int = 258
## How far below a lantern's hook its flame is, in metres.
@export var flame_drop: float = 0.35
## The widest a moth strays from its flame, in metres.
@export var max_stray: float = 0.9

## The lanterns the moths go round.
var lanterns: Array[Node3D] = []

var _phases: Array[Vector3] = []
var _rates: Array[Vector3] = []
var _strays: Array[float] = []
var _time: float = 0.0


func _ready() -> void:
	# The moths are placed afresh every drawn frame, so there's nothing for
	# Godot to smooth between physics ticks (and it warns if asked to).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _wing_pair()
	set_lanterns(lanterns)


func _process(delta: float) -> void:
	_time += delta
	_place()


## Sets the lanterns and rolls each moth's wander from the seed.
func set_lanterns(from: Array[Node3D]) -> void:
	lanterns = from
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	_phases.clear()
	_rates.clear()
	_strays.clear()
	for i: int in lanterns.size() * per_lamp:
		_phases.append(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		_rates.append(Vector3(rng.randf_range(1.1, 2.4), rng.randf_range(1.4, 2.8),
				rng.randf_range(1.0, 2.2)))
		_strays.append(rng.randf_range(0.4, 1.0) * max_stray * 0.7)
	if multimesh != null:
		multimesh.instance_count = lanterns.size() * per_lamp
	_place()


## How many moths there are.
func count() -> int:
	return lanterns.size() * per_lamp


## Where moth [param index] is from its flame at [param time] seconds: a loose
## loop with some bobbing and a flutter on top, never further than
## [member max_stray].
func offset_at(index: int, time: float) -> Vector3:
	var phase: Vector3 = _phases[index]
	var rate: Vector3 = _rates[index]
	var stray: float = _strays[index]
	var flutter: float = 0.06 * sin(time * 11.0 + phase.x)
	return Vector3(
			stray * sin(time * rate.x + phase.x) + flutter,
			0.2 * sin(time * rate.y + phase.y) + 0.08,
			stray * cos(time * rate.z + phase.z) + flutter)


## Whether the lantern [param index] hangs from is burning.
func is_lit(lantern: Node3D) -> bool:
	var lamp: Lantern = lantern as Lantern
	return lamp == null or lamp.lit


@warning_ignore("integer_division")
func _place() -> void:
	if multimesh == null:
		return
	for i: int in multimesh.instance_count:
		@warning_ignore("integer_division")
		var lantern: Node3D = lanterns[i / per_lamp]
		var flame: Vector3 = lantern.global_position + Vector3(0.0, -flame_drop, 0.0)
		var at: Vector3 = flame + offset_at(i, _time)
		var flap: float = 0.35 + 0.65 * absf(sin(_time * 26.0 + _phases[i].z))
		var turn: Basis = Basis(Vector3.UP, _time * _rates[i].x + _phases[i].x)
		var scaled: Basis = turn.scaled(Vector3(flap, 1.0, 1.0))
		if not is_lit(lantern):
			scaled = Basis.from_scale(Vector3.ZERO)
		multimesh.set_instance_transform(i, Transform3D(scaled, at))


## Two small wing quads in a shallow V, in a warm cream that the lamplight
## warms further.
func _wing_pair() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var lift: float = 0.04
		var corners: Array[Vector3] = [
			Vector3(0.0, 0.0, -0.045), Vector3(0.08 * side, lift, -0.05),
			Vector3(0.08 * side, lift, 0.05), Vector3(0.0, 0.0, 0.045),
		]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(corners[corner])
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.86, 0.8, 0.66)
	material.emission_enabled = true
	material.emission = Color(0.55, 0.48, 0.3)
	material.emission_energy_multiplier = 0.35
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	surface.set_material(material)
	return surface.commit()
