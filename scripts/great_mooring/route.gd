@tool
extends "res://scripts/great_mooring/blockout.gd"
## The two service doors share stonework. The bolt pattern on the knocker
## plate picks out a wave on the water side and a scale on the weight side.

const PORTAL: String = "res://assets/third_party/tripo/great_mooring/milldoor.glb"
const SPRING: float = 3.45
const OPENING: float = 1.96

@export var sluice: bool = false


func build() -> void:
	# Splay both doorways towards the head of the bridge.
	rotation.y = 1.0 if sluice else -1.0
	# Dark, recessed backing. The planks extend just under the arch stones.
	block(Vector3(0, 3.05, -1.59), Vector3(6.6, 6.3, 0.42), DARK)
	barrier(Vector3(0, 2.5, -1.49), Vector3(4.5, 5, 0.5))
	# The detached arch face spans local X 0.111 to 0.267. Recess it
	# against the existing threshold, with its ring just proud of the stone.
	var door: Node3D = prop(PORTAL, Vector3(0, 3.03, -1.49), Vector3(6.12, 6.12, 7.7), -PI / 2.0)
	if door:
		for child: Node in door.find_children("*", "MeshInstance3D", true, false):
			var leaf: MeshInstance3D = child as MeshInstance3D
			var wood: StandardMaterial3D = leaf.get_active_material(0) as StandardMaterial3D
			if wood:
				var aged: StandardMaterial3D = wood.duplicate() as StandardMaterial3D
				aged.albedo_color = Color("b2e0dd")
				leaf.material_override = aged
		for side: float in [-1.0, 1.0]:
			var post: Vector3 = Vector3(side * 2.32, 2.65, -0.14)
			barrier(post, Vector3(0.78, 5.3, 1.87))
			block(post + Vector3(side * 0.61, 0.39, -0.75), Vector3(1.92, 6.42, 1.46), DARK)
			var bracket: Vector3 = post + Vector3(-side * 0.13, 0.55, 0.44)
			block(bracket, Vector3(0.11, 0.12, 1.47), IRON)
			block(bracket - Vector3.BACK * 0.37, Vector3(0.16, 0.47, 0.15), IRON)
			_lamp(bracket + Vector3(0, -0.74, 0.55), 8.0, 1.26)
		# Keep the two knocker codes readable on the modelled leaf.
		for i: int in 5:
			var rise: float = (0.05 if i % 2 == 0 else -0.05) if sluice else 0.0
			block(Vector3((i - 2) * 0.134, 3.65 + rise, 0.02), Vector3(0.08, 0.08, 0.07), GOLD)
		return
	# Retain the rounded plank tops behind the fitted leaf under the arch.
	fit(MODEL_GATE, Vector3(0, 1.84, -1.13), Vector3(3.94, 3.72, 0.38))
	var width: float = 2.0 * OPENING / 13.0
	for i: int in 13:
		var x: float = (i - 6) * width
		var inside: float = maxf(absf(x) - width * 0.5, 0.0)
		var top: float = SPRING + sqrt(OPENING * OPENING - inside * inside) + 0.09
		var stain: Color = Color("562e20") if i % 3 == 0 else Color("693c29")
		block(Vector3(x, top * 0.5, -1.15), Vector3(width - 0.028, top, 0.18), stain)
		block(Vector3(x + width * 0.45, top * 0.5, -1.054),
				Vector3(0.028, top, 0.025), Color("391f19"))

	var dressed: bool = fit(MODEL_ARCH, Vector3(0, 3.07, -0.13),
			Vector3(5.74, 6.17, 1.96)) != null
	if not dressed:
		var arch: MeshInstance3D = MeshInstance3D.new()
		arch.mesh = arch_stones(OPENING, 0.78, 1.88, 13)
		arch.position = Vector3(0, SPRING, 0.8)
		add_child(arch)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (OPENING + 0.39)
		if not dressed:
			var course: float = SPRING / 6.0
			for i: int in 6:
				var centre: Vector3 = Vector3(x, course * (i + 0.5), -0.14)
				var depth: float = 1.88 + sin(i * 12.7 + side) * 0.04
				block(centre, Vector3(0.78, course - 0.013, depth), STONE)
			block(Vector3(x, SPRING, -0.14), Vector3(0.94, 0.14, 1.99), STONE)
			block(Vector3(x, 0.21, -0.14), Vector3(0.91, 0.42, 1.99), STONE)
		barrier(Vector3(x, 2.65, -0.14), Vector3(0.78, 5.3, 1.87))
		block(Vector3(side * 3.2, 3.01, -0.53), Vector3(0.93, 6.18, 2.28), DARK)
		# Bracket holds the lamp out past the face of the arch.
		block(Vector3(x, 2.84, 0.86), Vector3(0.16, 0.46, 0.12), IRON)
		block(Vector3(x, 3.01, 1.08), Vector3(0.1, 0.1, 0.56), IRON)
		_lamp(Vector3(x, 2.47, 1.32), 7.0)
		moss(Vector3(x, 0.42, 0.85), 0.53, 0.24)
		# Knee braces under the timber gallery over the opening.
		block(Vector3(x, 5.81, 1.58), Vector3(0.29, 0.29, 2.18), END)
		span(Vector3(x, 4.46, 0.69), Vector3(x, 5.79, 2.44), 0.24, 0.23, OAK)
		block(Vector3(x, 4.5, 0.87), Vector3(0.42, 0.42, 0.21), IRON)
		block(Vector3(x, 4.42, 0.99), Vector3(0.08, 0.08, 0.05), GOLD)
		block(Vector3(x, 6.61, 2.47), Vector3(0.19, 1.16, 0.21), END)
	block(Vector3(0, 5.98, 1.71), Vector3(5.48, 0.23, 1.84), OAK)
	for y: float in [6.35, 7.04]:
		block(Vector3(0, y, 2.47), Vector3(4.82, 0.13, 0.14), OAK)
	block(Vector3(0, 5.99, -0.31), Vector3(6.9, 0.28, 1.96), DARK)
	for i: int in 7:
		block(Vector3((i - 3) * 0.97, 6.19, -0.09), Vector3(0.96, 0.34, 2.08), STONE)
	moss(Vector3(1.69, 6.35, 0.94), 1.25, 0.68)
	_ironwork()


func _ironwork() -> void:
	var side: float = 1.0 if sluice else -1.0
	for sign_x: float in [-1, 1]:
		block(Vector3(sign_x * 1.81, 1.81, -1.005), Vector3(0.28, 3.62, 0.14), END)
		for h: float in [0.26, 3.64]:
			block(Vector3(sign_x * 0.98, h, -0.94), Vector3(1.95, 0.19, 0.13), IRON)
	for y: float in [0.88, 3.04]:
		block(Vector3(side * 0.67, y, -0.87), Vector3(2.56, 0.28, 0.15), IRON)
		block(Vector3(-side * 0.62, y, -0.87), Vector3(0.34, 0.34, 0.16),
				IRON, Basis(Vector3.BACK, 0.78))
		drum(Vector3(side * 1.89, y, -0.79), 0.104, 0.46, IRON)
		for i: int in 6:
			var stud: Vector3 = Vector3(side * (-0.62 + i * 0.46), y, -0.78)
			block(stud, Vector3(0.09, 0.09, 0.064), GOLD, Basis(Vector3.BACK, 0.78))
	var boss: Vector3 = Vector3(-side * 0.84, 1.83, -1.01)
	block(boss, Vector3(0.37, 0.37, 0.1), IRON, Basis(Vector3.BACK, 0.78))
	drum(boss + Vector3.BACK * 0.11, 0.11, 0.2, GOLD, Vector3.BACK)
	ring(boss + Vector3(0, -0.19, 0.2), 0.255, Vector3.BACK)
	for i: int in 5:
		var level: float = (0.05 if i % 2 == 0 else -0.05) if sluice else 0.0
		block(boss + Vector3(0.112 * (i - 2), 0.48 + level, -0.022),
				Vector3(0.061, 0.061, 0.046), GOLD)


## A single draw per arch. Each voussoir has a narrow mortar joint, a chamfer
## catching the skylight and a deep reveal running back into the passage.
static func arch_stones(radius: float, width: float, depth: float, count: int) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i: int in count:
		var pitch: float = PI / count
		var a: float = i * pitch + 0.003
		var b: float = (i + 1) * pitch - 0.003
		var key: bool = i * 2 == count - 1
		var z: float = 0.062 if key else 0.015 * sin(i * 1.67)
		var corners: PackedVector3Array = []
		for j: int in 4:
			var angle: float = a if j == 0 or j == 3 else b
			var r: float = radius + (width if j >= 2 else 0.0)
			corners.append(Vector3(cos(angle) * r, sin(angle) * r, z))
		var centre: Vector3 = (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
		var face: PackedVector3Array = []
		var back: PackedVector3Array = []
		for corner: Vector3 in corners:
			face.append(corner.lerp(centre, 0.066) + Vector3.BACK * 0.026)
			back.append(corner + Vector3.FORWARD * depth)
		_quad(surface, face[0], face[1], face[2], face[3])
		for j: int in 4:
			var k: int = (j + 1) % 4
			_quad(surface, face[k], face[j], corners[j], corners[k])
			_quad(surface, corners[k], corners[j], back[j], back[k])
	surface.generate_normals()
	var mesh: ArrayMesh = surface.commit()
	mesh.surface_set_material(0, Finish.surface(STONE, false))
	return mesh


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
	surface.add_vertex(c)
	surface.add_vertex(d)
	surface.add_vertex(a)
