@tool
extends "res://scripts/great_mooring/blockout.gd"
## Local Z runs along the axle. Both cheeks and every bucket share this pivot.

const PADDLES: int = 32


func build() -> void:
	drum(Vector3.ZERO, 0.74, 15.5, END, Vector3.BACK)
	for side: float in [-1.0, 1.0]:
		var face: Vector3 = Vector3.BACK * side * 2.04
		drum(face, 2.0, 0.82, END, Vector3.BACK)
		drum(face * 1.24, 1.55, 0.32, OAK, Vector3.BACK)
		drum(face * 1.36, 1.03, 0.38, IRON, Vector3.BACK)
		drum(face * 3.05, 0.88, 1.45, IRON, Vector3.BACK)
		for i: int in 12:
			var axes: Basis = Basis(Vector3.BACK, TAU * i / 12.0)
			block(face + axes.y * 5.75, Vector3(0.67, 8.35, 0.42), OAK, axes)
			block(face * 1.12 + axes.y * 9.45, Vector3(0.87, 0.85, 0.22), IRON, axes)
			block(face * 1.19 + axes.y * 9.45, Vector3.ONE * 0.23, GOLD, axes)
		for i: int in PADDLES:
			var axes: Basis = Basis(Vector3.BACK, TAU * i / PADDLES)
			block(face + axes.y * 9.84, Vector3(2.04, 0.95, 0.52), OAK, axes)
			block(face + axes.y * 10.33, Vector3(2.06, 0.1, 0.55), IRON, axes)
	for i: int in PADDLES:
		var axes: Basis = Basis(Vector3.BACK, TAU * i / PADDLES)
		block(axes.y * 9.18, Vector3(1.85, 0.18, 4.08), END, axes)
		block(axes.y * 9.84, Vector3(0.26, 1.32, 4.46), BOARD, axes)
		block(axes.y * 10.44, Vector3(0.3, 0.12, 4.55), OAK, axes)
