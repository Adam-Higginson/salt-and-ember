class_name FogVisitors
extends Node3D
## Each sighting is placed once, in the water beyond the turning boat.
## The flash silhouettes it against a patch of sky, then leaves no trace.

const LIGHT: Shader = preload("res://shaders/fog_lightning.gdshader")
const BODY: Shader = preload("res://shaders/fog_visitors.gdshader")

var _sky: ShaderMaterial = ShaderMaterial.new()
var _ink: ShaderMaterial = ShaderMaterial.new()
var _shapes: Array[MeshInstance3D] = []
var _age: float = 0.0
var _kind: int = 0


func _ready() -> void:
	visible = false
	_sky.shader = LIGHT
	_sky.render_priority = -3
	_ink.shader = BODY
	var glow: QuadMesh = QuadMesh.new()
	glow.size = Vector2(108, 72)
	_mesh(glow, _sky).position = Vector3(0, 5, -9)
	for kind: int in 3:
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		match kind:
			0: _wader(tool)
			1: _crown(tool)
			2: _back(tool)
		_shapes.append(_mesh(tool.commit(), _ink))


func show_at(view: Camera3D, kind: int, mist: Color) -> void:
	_ink.set_shader_parameter(&"mist", mist)
	_kind = kind
	_sky.set_shader_parameter(&"strike", float(kind))
	_age = 0.0
	var heading: Vector3 = -view.global_basis.z
	heading.y = 0.0
	var distances: Array[float] = [36.0, 25.0, 31.0]
	global_position = view.global_position + heading.normalized() * distances[kind]
	global_position.y = 0.0
	look_at(global_position + heading.normalized())
	for i: int in _shapes.size():
		_shapes[i].visible = i == kind
	visible = true
	_illuminate(1.0)


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	var duration: float = 1.9 if _kind == 2 else 1.4
	var pulse: float = Lightning.brightness_at(_age, duration)
	_illuminate(pulse)
	_ink.set_shader_parameter(&"elapsed", _age)
	var shape: MeshInstance3D = _shapes[_kind]
	shape.position.x = (_age - 0.6) * (-5.0 if _kind == 2 else 0.75)
	shape.rotation.z = sin(_age * 1.8) * 0.035
	if _age >= duration:
		visible = false


func _illuminate(power: float) -> void:
	_sky.set_shader_parameter(&"flash", power)
	_ink.set_shader_parameter(&"flash", sqrt(power))


func _mesh(geometry: Mesh, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = geometry
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _wader(tool: SurfaceTool) -> void:
	_tube(tool, [Vector3(-6, 19, 0), Vector3(0, 16, 0), Vector3(6, 18, 0)], [1.0, 5.2, 1.4])
	for i: int in 8:
		var x: float = i - 3.5
		var reach: float = x * 3.3
		var depth: float = 2.0 * sin(i * 3.7)
		_tube(tool, [Vector3(x, 16, 0), Vector3(reach, 12 + cos(i * 4.0) * 4, depth),
				Vector3(reach * 0.72, 5, depth), Vector3(reach * 1.25, -3, depth)],
				[1.15, 0.67, 0.32, 0.12])
	for i: int in 13:
		var x: float = i * 0.48 - 3.0
		_tube(tool, [Vector3(x, 14, 1), Vector3(x, 10, 2),
				Vector3(x + 0.8, 7.0 + sin(i * 5.1) * 3.4, 2)], [0.38, 0.17, 0.01])


func _crown(tool: SurfaceTool) -> void:
	_tube(tool, [Vector3(-9, -2, 0), Vector3(0, 1, 0), Vector3(9, -2, 0)], [1.0, 4.2, 1.0])
	for i: int in 9:
		var x: float = (i - 4) * 1.9
		var h: float = 9.0 + 5.4 * sin(2.8 * i)
		var curl: float = 2.2 * cos(i * 4.0)
		_tube(tool, [Vector3(x * 0.55, -2, 0), Vector3(x, h * 0.38, 1),
				Vector3(x + curl, h * 0.82, 0), Vector3(x * 1.42, h, -1),
				Vector3(x * 1.45 - curl, h - 1, 0)], [1.65, 0.95, 0.55, 0.22, 0.01])


func _back(tool: SurfaceTool) -> void:
	_tube(tool, [Vector3(-38, -9, 0), Vector3(-16, -1, 0), Vector3(1, 1, 0),
			Vector3(17, -2, 0), Vector3(36, -9, 0)], [1.0, 6.0, 8.0, 5.0, 2.0])
	for i: int in 28:
		var x: float = i * 1.6 - 22
		var h: float = 8.7 - x * x * 0.014
		_tube(tool, [Vector3(x, h - 3, 0), Vector3(x + 0.5, h, 0),
				Vector3(x + 3.2, h + 2.7 + 2.3 * sin(i * 3.7), 0)], [1.5, 0.96, 0.02])


# Tapered cross sections along a curved spine. UV carries bend weight and phase.
func _tube(tool: SurfaceTool, points: Array[Vector3], widths: Array[float]) -> void:
	var curve: Curve3D = Curve3D.new()
	for i: int in points.size():
		var a: Vector3 = points[maxi(0, i - 1)]
		var b: Vector3 = points[mini(points.size() - 1, i + 1)]
		curve.add_point(points[i], (a - b) / 6.0, (b - a) / 6.0)
	var previous: PackedVector3Array = PackedVector3Array()
	var steps: int = (points.size() - 1) * 6
	for j: int in steps + 1:
		var u: float = j / 6.0
		var index: int = mini(int(u), points.size() - 2)
		var radius: float = lerpf(widths[index], widths[index + 1], u - index)
		var centre: Vector3 = curve.samplef(u)
		var axis: Vector3 = curve.samplef(maxf(0, u - 0.01)).direction_to(
				curve.samplef(minf(u + 0.01, points.size() - 1)))
		var side: Vector3 = axis.cross(Vector3.BACK).normalized()
		var ring: PackedVector3Array = PackedVector3Array()
		for k: int in 10:
			ring.append(centre + side.rotated(axis, TAU * k / 10.0) * radius)
		if j > 0:
			for k: int in 10:
				var n: int = (k + 1) % 10
				for id: int in [k, n, k + 10, n, n + 10, k + 10]:
					var row: int = j if id >= 10 else j - 1
					tool.set_uv(Vector2(float(row) / steps, points[0].x))
					tool.add_vertex(ring[id - 10] if id >= 10 else previous[id])
		previous = ring
