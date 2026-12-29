extends "res://scripts/great_mooring/cistern/chamber.gd"
## Flooded masonry below the mill. Water is a datum for the shore, not a walking surface.

const SEA: Color = Color("0d394c")
const VEIN: Color = Color("46d3d8")
const ROOT: Color = Color("4c3733")


func grotto(x: float, z: float, water_y: float) -> void:
	lamp(Vector3(0, 7, 4), Color("78a6cc"), 27, 2.4)
	block(Vector3.UP * water_y, Vector3(x * 2, 0.12, z * 2), SEA)
	block(Vector3.UP * 19, Vector3(x * 2, 1, z * 2), DARK)
	for s: float in [-1.0, 1.0]:
		block(Vector3(s * x, 5, 0), Vector3(1, 30, z * 2), DARK, Basis.IDENTITY, true)
		block(Vector3(0, 5, s * z), Vector3(x * 2, 30, 1), DARK, Basis.IDENTITY, true)
		for i: int in 10:
			var foot: Vector3 = Vector3(s * (x - 1.3), 0, lerpf(-z, z, (i + 0.5) / 10.0))
			drum(foot, 1.3, 40, STONE)
			drum(foot + Vector3.UP * 4, 1.55, 0.7, DARK)
			var root: Vector3 = foot + Vector3.UP * 17
			for j: int in 5:
				var next: Vector3 = root + Vector3(-s, -2.0, sin(i + j) * 2)
				span(root, next, 1.4 - j * 0.25, 1.4 - j * 0.25, ROOT)
				root = next
			if i % 2 == 0:
				lamp(foot + Vector3(-s * 2, 3, 0), VEIN, 12, 2)


func arch(at: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		var foot: Vector3 = at + Vector3.RIGHT * s * 2.1
		block(foot + Vector3.UP * 2, Vector3(1, 4, 1), STONE, Basis.IDENTITY, true)
		block(foot + Vector3.UP * 3.7, Vector3(1.3, 0.4, 1.3), GOLD)
		_lamp(foot + Vector3(0, 2.5, 0.78), 8)
	block(at + Vector3.UP * 4.35, Vector3(5.7, 0.85, 1.2), STONE)
	block(at + Vector3.UP * 2, Vector3(3.2, 4, 0.45), IRON, Basis.IDENTITY, true)


func chunk(parent: Node3D, at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	return piece(size, colour, at, parent)
