@tool
extends "res://scripts/great_mooring/blockout.gd"
## Hall coordinates use the walking surface as zero and the axle directly above the origin.


func build() -> void:
	block(Vector3.DOWN * 7.05, Vector3(47, 0.1, 47), Color("128e96"))
	for i: int in 32:
		var axes: Basis = Basis(Vector3.UP, TAU * i / 32.0)
		if i != 0:
			block(axes.z * 22.0 + Vector3.UP * 6, Vector3(4.55, 32, 1.6), DARK, axes, true)
		else:
			block(axes.z * 22.0 + Vector3.UP * 14, Vector3(4.55, 16, 1.6), DARK, axes)
		var pier: Vector3 = Basis(Vector3.UP, TAU * (i + 0.5) / 32.0).z * 20.7
		for floor_y: float in [-8.0, -2.65, 2.7, 8.05, 13.4]:
			if floor_y < 5 and i in [0, 1, 2, 3, 4, 8, 9, 10, 22, 23, 24, 31]:
				continue
			var origin: Vector3 = axes.z * 20.65 + Vector3.UP * floor_y
			block(pier + Vector3.UP * (floor_y + 2.5), Vector3(0.83, 5, 1.25), STONE, axes)
			for j: int in 9:
				var angle: float = PI * (j + 0.5) / 9.0
				var arc: Basis = axes * Basis(Vector3.BACK, angle)
				block(origin + Vector3.UP * 3.13 + arc.x * 1.91,
						Vector3(0.7, 0.8, 1.33), STONE, arc)
			block(origin, Vector3(4.2, 0.4, 3.1), STONE, axes)
			for h: float in [0.5, 1.05]:
				block(origin - axes.z * 1.53 + Vector3.UP * h,
						Vector3(3.85, 0.1, 0.1), OAK, axes)
			block(origin - axes.z * 1.53 + Vector3.UP * 0.6, Vector3(0.12, 1.2, 0.12), OAK)
			if floor_y > 0 and (i + int(floor_y)) % 7 == 0:
				_lamp(origin + Vector3.UP * 1.65 - axes.z * 0.8, 3.7)
		var ledge: Vector3 = axes.z * 18.7 + Vector3.UP * (18.9 + sin(i * 3.0))
		block(ledge, Vector3(5, 6, 6), DARK, axes * Basis(Vector3.RIGHT, 0.45))
	block(Vector3.UP * 23, Vector3(48, 1, 48), DARK)
	_entrance()
	_routes()
	_aqueduct()


func _entrance() -> void:
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * 3.18, 2.8, 24), Vector3(2, 6, 7), STONE, Basis.IDENTITY, true)
		var post: Vector3 = Vector3(side * 2.36, 0, 21.35)
		block(post + Vector3.UP * 2.9, Vector3(0.55, 5.8, 0.7), END)
		span(post + Vector3.UP * 3.5, Vector3(side * 0.48, 5.5, 21.1), 0.42, 0.4, OAK)
		block(Vector3(side * 1.63, 3.21, 21.34), Vector3(0.07, 0.52, 0.07), END)
		ring(Vector3(side * 1.63, 2.85, 21.34), 0.13, Vector3.BACK)
		_lamp(Vector3(side * 1.85, 2.45, 24.6), 5.0)
	block(Vector3(0, 5.9, 24), Vector3(6, 0.8, 7), END, Basis.IDENTITY, true)
	block(Vector3(0, 2.75, 27.1), Vector3(6, 5.5, 0.55), OAK, Basis.IDENTITY, true)


func _routes() -> void:
	var lift: Basis = Basis(Vector3.UP, PI / 6)
	barrier(lift.z * 19.86 + Vector3.UP * 2.45, Vector3(4.4, 5.0, 0.28), lift)
	for s: float in [-1.0, 1.0]:
		block(lift.z * 19.8 + lift.x * s * 2 + Vector3.UP, Vector3(0.42, 16, 0.42), IRON, lift)
	for i: int in 9:
		block(lift.z * 19.8 + lift.x * (i - 4) * 0.44 + Vector3.UP * 1.6,
				Vector3(0.13, 3.2, 0.13), IRON, lift)
	for h: float in [0.24, 3.2, 5.0]:
		block(lift.z * 19.8 + Vector3.UP * h, Vector3(4.4, 0.32, 0.44), END, lift)
	_lamp(lift.z * 19.1 + Vector3.UP * 4.95, 5.0)
	ring(lift.z * 19.46 + Vector3.UP * 4.02, 0.51, lift.z)
	for i: int in [6, 12, 17, 22, 26]:
		var axis: Vector3 = Basis(Vector3.UP, TAU * i / 32.0).z
		ring(axis * 18.84 + Vector3.UP * 7.65, 0.39, -axis)


func _aqueduct() -> void:
	block(Vector3(-10.5, 14.13, -1.5), Vector3(22, 0.42, 3.2), END)
	for side: float in [-1.0, 1.0]:
		block(Vector3(-10.5, 14.86, -1.5 + side * 1.53), Vector3(22, 1.36, 0.23), OAK)
	for i: int in 8:
		var x: float = -20.5 + i * 2.9
		block(Vector3(x, 13.8, -1.5), Vector3(0.41, 0.38, 3.85), END)
		for side: float in [-1.0, 1.0]:
			block(Vector3(x, 14.69, -1.5 + side * 1.73), Vector3(0.3, 1.83, 0.26), END)
	for z: float in [-3, 0]:
		block(Vector3(-10.3, 3, z), Vector3(0.55, 21.5, 0.55), END)
		for side: float in [-1.0, 1.0]:
			span(Vector3(-10.3, 9.6, z), Vector3(-10.3 + side * 3, 13.79, z), 0.43, 0.43, OAK)
