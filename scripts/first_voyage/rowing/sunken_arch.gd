extends Node3D
## The first reef outside the bay. Local -Z is the open sea. The broken gateway
## leans away from the beach so its face catches daylight from above.

const STONE := preload("res://shaders/sunken_arch.gdshader")
const SUN := preload("res://assets/placeholder/reef/caustics.png")

var _rng := RandomNumberGenerator.new()
var _batch: Dictionary[String, Array] = {}


func _ready() -> void:
	_rng.seed = 115461
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bank(surface)
	for i: int in range(-4, 5):
		_wedge(surface, i)
	var paint := ShaderMaterial.new()
	paint.shader = STONE
	paint.set_shader_parameter(&"light_net", SUN)
	paint.set_shader_parameter(&"brush", ReefKit.paint("rock_lump_c").get_shader_parameter(&"brush"))
	var stone := MeshInstance3D.new()
	stone.mesh = surface.commit()
	stone.material_override = paint
	stone.visibility_range_end = 80
	add_child(stone)
	_garden()
	_plant()
	_school()


# The ends of the shoal roll away underwater. A narrow lip on the seaward side
# catches the sun just before the bottom falls out.
func _floor(x: float, z: float) -> float:
	var lip := z + 7.0 + x * 0.32 + 0.66 * sin(x * 0.87) + 0.25 * sin(x * 2.8)
	var edge := Vector2(x * 0.89, z - 0.35).length() - 10.0 \
			+ sin(x * 1.73 + z * 0.6) * 0.56 + cos(z * 1.41 - x) * 0.31
	return -3.02 + 0.15 * sin(x * 1.6 + z * 0.9) - 0.15 * cos(z * 2.2) \
			+ 0.55 * exp(-lip * lip) - 13.0 * smoothstep(0.0, 2.3, -lip) \
			- 13.0 * smoothstep(0.0, 3.65, edge)


func _bank(surface: SurfaceTool) -> void:
	var row := PackedVector3Array()
	for j: int in 63:
		var z: float = j * 0.45 - 14.0
		var next := PackedVector3Array()
		for i: int in 73:
			var x: float = i * 0.42 - 15.12
			next.append(Vector3(x, _floor(x, z), z))
			if i > 0 and j > 0:
				_face(surface, row[i - 1], row[i], next[i], next[i - 1], Vector2.ZERO)
		row = next


# Each stone is a tapered block with a proud chamfer. The larger central
# keystone carries an eight-petalled sun, and the others a repeating wave.
func _wedge(surface: SurfaceTool, index: int) -> void:
	var crown := index == 0
	var radius := 3.12 + (0.23 if crown else _rng.randf_range(-0.1, 0.07))
	var turn: float = PI / 9.0
	var centre: float = index * turn
	var front := 0.46 + (0.08 if crown else _rng.randf_range(-0.025, 0.04))
	var glow := _rng.randf_range(0.86, 1.07)
	var last := PackedVector3Array()
	for layer: int in 4:
		var trim: float = [0.07, 0.0, 0.0, 0.075][layer]
		var z: float = [-0.48, -0.39, front - 0.08, front][layer]
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
			var a: float = centre + corner.x * (turn * 0.49 - trim * 0.48)
			var r: float = radius - trim if corner.y > 0 else 1.96 + trim
			r += _rng.randf_range(-0.043, 0.043)
			var p := Vector3(sin(a) * r, cos(a) * r, z + _rng.randf_range(-0.03, 0.03))
			ring.append(p.rotated(Vector3.RIGHT, -0.91) + Vector3(0, -3.15, 0.44))
		if layer == 0:
			_face(surface, ring[0], ring[1], ring[2], ring[3], Vector2(1, 0.7))
		else:
			for k: int in 4:
				var n: int = (k + 1) % 4
				var tint: float = glow * (1.51 if layer == 3 else 0.47)
				_face(surface, last[n], last[k], ring[k], ring[n], Vector2(1, tint))
		last = ring
	_face(surface, last[3], last[2], last[1], last[0], Vector2(3 if crown else 2, glow))


func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Vector2) -> void:
	var corners: Array[Vector3] = [a, b, c, d]
	var coords: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	surface.set_uv2(paint)
	surface.set_normal((d - a).cross(b - a).normalized())
	for i: int in [0, 1, 2, 0, 2, 3]:
		surface.set_uv(coords[i])
		surface.add_vertex(corners[i])


func _piece(kind: String, spot: Vector2, size: Vector3, yaw: float, tilt: float = 0.0) -> void:
	var p := Vector3(spot.x, _floor(spot.x, spot.y), spot.y)
	var frame := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	if not _batch.has(kind):
		_batch[kind] = []
	_batch[kind].append(Transform3D(frame * Basis.from_scale(size), p))


func _garden() -> void:
	_piece("pillar_broken", Vector2(3.86, 0.14), Vector3(1.07, 0.63, 1.07), -0.4)
	_piece("pillar_broken", Vector2(-2.4, 1.8), Vector3.ONE * 0.75, -0.65, 1.43)
	_piece("wall_block", Vector2(2.05, 2.1), Vector3(0.46, 0.5, 0.59), -0.51)
	_piece("pillar_broken", Vector2(-3.4, -1.3), Vector3(1.06, 0.68, 1.06), 0.42, 0.15)
	_piece("pillar_broken", Vector2(3.25, -2.68), Vector3(0.9, 0.56, 0.9), 1.21, -0.37)
	_piece("pillar_broken", Vector2(4.66, -1.37), Vector3(0.84, 0.52, 0.84), -0.8)
	_piece("pillar_broken", Vector2(-1.8, 4.02), Vector3.ONE * 0.97, 1.37, 1.45)
	for k: int in 32:
		var rim := Vector2.from_angle(k * TAU / 32.0) * 9.65
		rim.x *= 1.13
		if rim.y > -6.0:
			_piece("rock_lump_c", rim, Vector3(1.23, 1.28, 1.22), k * 1.24)
	for i: int in 58:
		var p := Vector2(_rng.randf_range(-10.9, 10.9), _rng.randf_range(-5.9, 9.3))
		if i < 21:
			p.x = i - 10.0
			p.y = -6.45 - p.x * 0.32 - 0.66 * sin(p.x * 0.87)
		elif i < 27:
			p = Vector2((3.4 if i % 2 else -3.4) + _rng.randf_range(-0.7, 0.7), i % 3 - 1.0)
		elif absf(p.x) < 3.7 and absf(p.y) < 4.5:
			continue
		var rock: String = ["rock_lump_a", "rock_lump_c"][i % 2]
		_piece(rock, p, Vector3(1.12, _rng.randf_range(0.42, 0.97), 0.85), i * 1.63)
		for j: int in 7:
			var q: Vector2 = p + Vector2.from_angle(j * 2.4 + i) * _rng.randf_range(0.78, 1.53)
			var kind: String = ["ribbon_weed", "coral_antler", "coral_ruffle", "kelp_low",
					"eelgrass", "coral_fan", "coral_brain"][(i + j) % 7]
			_piece(kind, q, Vector3.ONE * _rng.randf_range(0.56, 1.15), j + i * 1.31, -0.36)
	for side: float in [-1.0, 1.0]:
		_piece("coral_fan", Vector2(2.8 * side, 1.58), Vector3.ONE * 1.28, -0.22 * side, -0.81)
		_piece("kelp_tall", Vector2(4.13 * side, -0.51), Vector3(0.38, 0.44, 0.33), side, -0.73)
		_piece("kelp_tall", Vector2(2.96 * side, -2.24), Vector3(0.29, 0.48, 0.32), side, -0.96)
		_piece("coral_fan", Vector2(1.63 * side, 1.26), Vector3.ONE * 0.95, -0.77 * side, -0.62)
		_piece("coral_fan", Vector2(3.89 * side, 1.99), Vector3.ONE * 1.44, 0.44 * side, -0.81)


func _plant() -> void:
	for kind: String in _batch:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = ReefKit.mesh(kind)
		many.instance_count = _batch[kind].size()
		for i: int in many.instance_count:
			var pose: Transform3D = _batch[kind][i]
			many.set_instance_transform(i, pose)
		var reef := MultiMeshInstance3D.new()
		reef.multimesh = many
		var material := ReefKit.paint(kind).duplicate() as ShaderMaterial
		material.set_shader_parameter(&"shade", 1.96 if kind == "coral_fan" else 0.58)
		reef.material_override = material
		reef.visibility_range_end = 47.0
		reef.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(reef)
	_batch.clear()


func _school() -> void:
	var plan := ReefSchoolPlan.new()
	plan.species = "res://assets/placeholder/reef/fish_silver.glb"
	plan.home = to_global(Vector3(0, -2.25, 0))
	for p: Vector3 in [Vector3(0, -2.28, 0), Vector3(-0.2, -2.02, -3.1),
			Vector3(3.8, -1.76, -4.4), Vector3(5.0, -1.43, 0), Vector3(3.9, -1.51, 3.6),
			Vector3(0.3, -1.78, 2.7)]:
		plan.route.append(to_global(p))
	plan.band = Vector2(-2.65, -0.96)
	plan.count = 36
	plan.spread = 0.67
	plan.size = 1.69
	plan.cruise = 1.39
	var school := ReefSchool.new()
	school.plan = plan
	add_child(school)
