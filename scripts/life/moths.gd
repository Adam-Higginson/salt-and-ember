class_name Moths
extends MultiMeshInstance3D
## A few moths flitting round each lit lamp (#258). One [MultiMesh] draws them
## all (each a pair of hinged wings), and each moth's wander is a sum of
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
	var angle: float = phase.x + time * rate.x + 0.38 * sin(time * rate.z + phase.z)
	var reach: float = 0.5 + 0.5 * sin(time * rate.y + phase.y)
	# Stay outside the glass even at the closest approach.
	var radius: float = lerpf(0.22, 0.32 + 0.54 * stray, reach)
	var lift: float = 0.09 + 0.21 * sin(time * rate.y * 1.37 + phase.z)
	lift += 0.032 * sin(time * 9.0 + phase.x)
	return Vector3(radius * sin(angle), lift, radius * cos(angle)).limit_length(max_stray)


## Whether the lantern [param index] hangs from is burning.
func is_lit(lantern: Node3D) -> bool:
	var lamp: Lantern = lantern as Lantern
	return lamp == null or lamp.lit


func _place() -> void:
	if multimesh == null:
		return
	for i: int in multimesh.instance_count:
		@warning_ignore("integer_division")
		var lantern: Node3D = lanterns[i / per_lamp]
		var flame: Vector3 = lantern.global_position + Vector3.DOWN * flame_drop
		var offset: Vector3 = offset_at(i, _time)
		var forward: Vector3 = offset_at(i, _time + 0.055) - offset
		var turn: Basis = Basis.IDENTITY
		if not is_lit(lantern):
			turn = Basis.from_scale(Vector3.ZERO)
		elif Vector2(forward.x, forward.z).length_squared() > 0.0000001:
			turn = Basis.looking_at(forward).rotated(forward.normalized(), 0.31)
		var pose: Transform3D = Transform3D(turn, flame + offset)
		multimesh.set_instance_transform(i, global_transform.affine_inverse() * pose)


## Forewings and scalloped hindwings share a hinge along the thorax.
func _wing_pair() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var rim: Array[Vector2] = [
			Vector2(0, -22), Vector2(39, -41), Vector2(63, -43), Vector2(71, -34),
			Vector2(61, -9), Vector2(38, 4), Vector2(47, 11), Vector2(39, 27),
			Vector2(26, 32), Vector2(12, 27), Vector2(0, 13),
		]
		for j: int in range(1, rim.size() - 1):
			for k: int in [0, j, j + 1]:
				var v: Vector2 = rim[k] * 0.001
				surface.set_normal(Vector3.UP)
				surface.set_uv(Vector2(v.x, v.y))
				surface.add_vertex(Vector3(v.x * side, 0.0, v.y))
		var body: Array[Vector3] = [
			Vector3(0, 0.003, -0.03), Vector3(0.007 * side, 0, -0.012),
			Vector3(0, 0.002, 0.032),
		]
		for point: Vector3 in body:
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(-1, 0))
			surface.add_vertex(point)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = preload("res://shaders/lamp_moth.gdshader")
	surface.set_material(material)
	return surface.commit()
