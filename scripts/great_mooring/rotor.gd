@tool
extends "res://scripts/great_mooring/blockout.gd"
## Local Z runs along the axle. Both cheeks and every bucket share this pivot.

const Wheel = preload("res://scripts/great_mooring/wheel.gd")
const WHEEL: String = "res://assets/third_party/tripo/great_mooring/millwheel.glb"
const WORN_OAK: Shader = preload("res://shaders/great_mooring/worn_oak.gdshader")
const PADDLES: int = 32
const SPOKES: int = 12
const CHEEK_Z: float = 2.04
const RIM_STEPS: int = 96
# Section of the curved timber in radius and depth, including the dressed edges.
const PROFILE: Array[Vector2] = [
	Vector2(9.14, 0.19), Vector2(9.21, 0.26), Vector2(9.68, 0.26),
	Vector2(9.71, 0.23), Vector2(9.74, 0.26), Vector2(10.29, 0.26),
	Vector2(10.36, 0.19), Vector2(10.36, -0.19), Vector2(10.29, -0.26),
	Vector2(9.74, -0.26), Vector2(9.71, -0.23), Vector2(9.68, -0.26),
	Vector2(9.21, -0.26), Vector2(9.14, -0.19)
]


func build() -> void:
	drum(Vector3.ZERO, 0.82, 15.76, IRON, Vector3.BACK)
	# One great oak, cased where it shows and hooped with iron.
	for side: float in [-1.0, 1.0]:
		drum(Vector3.BACK * side * 4.1, 0.87, 3.3, OAK.darkened(0.42), Vector3.BACK)
		for i: int in 4:
			drum(Vector3.BACK * side * (2.7 + i * 0.95), 0.93, 0.2, IRON, Vector3.BACK)
	# The lift room has its own cradle clearances and keeps its existing wheel.
	var mill: Wheel = get_parent() as Wheel
	if mill and mill.hall_assembly:
		var rotor: Node3D = prop(WHEEL, Vector3.ZERO, Vector3.ONE * 20.82, -PI / 2.0)
		if rotor:
			_weather(rotor)
			return
	var rim: ArrayMesh = _turned_rim()
	var pins: SurfaceTool = SurfaceTool.new()
	pins.begin(Mesh.PRIMITIVE_TRIANGLES)
	pins.set_material(Finish.surface(GOLD, false))
	for side: float in [-1.0, 1.0]:
		var outward: Vector3 = Vector3.BACK * side
		var face: Vector3 = outward * CHEEK_Z
		var cheek: MeshInstance3D = MeshInstance3D.new()
		cheek.mesh = rim
		cheek.position = face
		add_child(cheek)
		_boss(outward)
		for i: int in SPOKES:
			var axes: Basis = Basis(Vector3.BACK, TAU * i / SPOKES)
			_spoke(face, outward, axes)
			_stud(pins, axes.y * 9.7 + outward * 2.44, axes, side)
	var trim: MeshInstance3D = MeshInstance3D.new()
	trim.mesh = pins.commit()
	add_child(trim)
	for i: int in PADDLES:
		_bucket(Basis(Vector3.BACK, TAU * i / PADDLES))


func _weather(rotor: Node3D) -> void:
	var paint: ShaderMaterial = Finish.surface(BOARD) as ShaderMaterial
	for child: Node in rotor.find_children("*", "MeshInstance3D", true, false):
		var timber: MeshInstance3D = child as MeshInstance3D
		var oak: StandardMaterial3D = timber.get_active_material(0) as StandardMaterial3D
		if not oak or not oak.albedo_texture:
			continue
		var worn: ShaderMaterial = ShaderMaterial.new()
		worn.shader = WORN_OAK
		worn.set_shader_parameter(&"paint", oak.albedo_texture)
		worn.set_shader_parameter(&"relief", oak.normal_texture)
		worn.set_shader_parameter(&"finish_map", oak.roughness_texture)
		worn.set_shader_parameter(&"wash", paint.get_shader_parameter(&"brush"))
		timber.material_override = worn


func _boss(outward: Vector3) -> void:
	# The shaft steps down twice from the spoked hub to the fixed stone bearing.
	var facing: Basis = Basis.looking_at(-outward)
	if not fit(MODEL_HUB, outward * 2.39, Vector3(4.44, 4.44, 1.45), facing):
		drum(outward * 1.97, 2.02, 0.55, END, outward)
		drum(outward * 2.36, 2.25, 0.31, IRON, outward)
		drum(outward * 2.54, 1.47, 0.43, IRON, outward)
		drum(outward * 2.78, 1.41, 0.09, END, outward)
		drum(outward * 2.9, 1.26, 0.2, IRON, outward)
		drum(outward * 3.03, 0.9, 0.1, IRON, outward)
	drum(outward * 6.56, 0.94, 2.22, IRON, outward)
	drum(outward * 7.6, 1.0, 0.19, IRON, outward)
	drum(outward * 7.74, 0.88, 0.10, END, outward)
	drum(outward * 7.9, 0.7, 0.09, IRON, outward)


func _spoke(face: Vector3, outward: Vector3, axes: Basis) -> void:
	if not fit(MODEL_SPOKE, face + axes.y * 5.56, Vector3(0.86, 8.04, 0.53), axes):
		block(face + axes.y * 5.45, Vector3(0.8, 7.7, 0.45), OAK, axes)
		block(face + axes.y * 2.25, Vector3(0.89, 0.58, 0.54), END, axes)
	var joint: Vector3 = face + axes.y * 9.7
	block(joint + outward * 0.30, Vector3(1.10, 1.13, 0.15), IRON, axes)
	block(joint + outward * 0.38, Vector3(0.34, 0.34, 0.045), END, axes)
	for offset: float in [-0.38, 0.38]:
		var nail: Vector3 = joint + (axes.x + axes.y) * offset + outward * 0.39
		block(nail, Vector3(0.07, 0.07, 0.06), END, axes)
	var cap: Vector3 = outward * 2.54 + axes.y * 1.95
	block(cap, Vector3(0.13, 0.13, 0.09), END, axes)
	block(cap + outward * 0.052, Vector3(0.084, 0.084, 0.065), GOLD, axes)
	block(outward * 3.02 + axes.y * 1.14, Vector3(0.09, 0.09, 0.08), END, axes)


func _stud(tool: SurfaceTool, at: Vector3, axes: Basis, side: float) -> void:
	# Each of the four brass facets catches the shaft of light at a different turn.
	var point: Vector3 = at + Vector3.BACK * side * 0.145
	for i: int in 4:
		var turn: Basis = axes * Basis(Vector3.BACK, i * PI / 2.0)
		var a: Vector3 = at + turn * Vector3(-side * 0.155, 0.155, 0)
		var b: Vector3 = at + turn * Vector3(side * 0.155, 0.155, 0)
		tool.set_normal((point - a).cross(b - a).normalized())
		tool.add_vertex(a)
		tool.add_vertex(b)
		tool.add_vertex(point)


func _bucket(axes: Basis) -> void:
	# The stave floor closes each pocket. The inclined bevel leaves a lip over
	# the next pocket and lets the water spill back over the edge.
	block(axes.y * 9.22, Vector3(1.86, 0.15, 3.7), END, axes)
	var lip: Basis = axes * Basis(Vector3.BACK, -0.23)
	var blade: Basis = lip * Basis(Vector3.UP, PI / 2.0)
	if not fit(MODEL_BUCKET, axes.y * 9.79, Vector3(3.8, 1.32, 0.21), blade):
		for plank: int in 3:
			var at: Vector3 = axes.y * 9.79 + lip.y * (plank - 1) * 0.423
			block(at, Vector3(0.17, 0.42, 3.71), OAK if plank != 0 else END, lip)
	var nose: Vector3 = axes.y * 9.79 + lip.y * 0.635
	block(nose, Vector3(0.21, 0.11, 4.4), BOARD, lip)
	for side: float in [-1.0, 1.0]:
		block(nose + Vector3.BACK * side * 1.95, Vector3(0.24, 0.15, 0.47), IRON, lip)
		var joint: Vector3 = axes.y * 9.78 + Vector3.BACK * side * 2.31
		block(joint, Vector3(0.092, 0.077, 0.06), END, axes)
		var bolt: Vector3 = axes.y * 10.37 + Vector3.BACK * side * CHEEK_Z
		block(bolt, Vector3(0.13, 0.10, 0.14), GOLD, axes)


func _turned_rim() -> ArrayMesh:
	# One continuous curve on both cheeks, with the grain following the arc.
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(Finish.surface(OAK, false, true))
	var stride: float = TAU / RIM_STEPS
	var v: float = 0.0
	for j: int in PROFILE.size():
		var a: Vector2 = PROFILE[j]
		var b: Vector2 = PROFILE[(j + 1) % PROFILE.size()]
		var edge: Vector2 = (b - a).normalized()
		var normal: Vector3 = Vector3(-edge.y, 0, edge.x)
		var height: float = a.distance_to(b)
		for i: int in RIM_STEPS:
			var here: float = i * stride
			var there: float = (i + 1) * stride
			_corner(tool, here, a, normal, v)
			_corner(tool, there, a, normal, v)
			_corner(tool, there, b, normal, v + height)
			_corner(tool, here, a, normal, v)
			_corner(tool, there, b, normal, v + height)
			_corner(tool, here, b, normal, v + height)
		v += height
	var ring_mesh: ArrayMesh = tool.commit()
	var band: SurfaceTool = SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	band.set_material(Finish.surface(IRON, false))
	for z: float in [-0.269, 0.269]:
		var sign_z: float = signf(z)
		for i: int in RIM_STEPS:
			var here: float = i * stride
			var there: float = (i + 1) * stride
			var start: Vector2 = Vector2(10.245, z)
			var end: Vector2 = Vector2(10.343, z)
			var face_normal: Vector3 = Vector3.BACK * sign_z
			if sign_z < 0.0:
				start.x = 10.343
				end.x = 10.245
			_corner(band, here, start, face_normal, 0)
			_corner(band, there, start, face_normal, 0)
			_corner(band, there, end, face_normal, 0.1)
			_corner(band, here, start, face_normal, 0)
			_corner(band, there, end, face_normal, 0.1)
			_corner(band, here, end, face_normal, 0.1)
	return band.commit(ring_mesh)


func _corner(tool: SurfaceTool, angle: float, point: Vector2, normal: Vector3, v: float) -> void:
	var turn: Basis = Basis(Vector3.BACK, angle)
	tool.set_normal(turn * normal)
	tool.set_uv(Vector2(angle * 9.75, v))
	tool.add_vertex(turn * Vector3(point.x, 0, point.y))
