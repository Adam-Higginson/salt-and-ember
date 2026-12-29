extends "res://scripts/great_mooring/upper/works.gd"
## A shallow, forgiving crossing. The same path leads outside after the repair.

const DAY: Vector3 = Vector3(-3, 0, 10.7)
const MOSS: Color = Color("678546")
const POOLS: Color = Color("56aba8")


func build() -> void:
	spawn = Vector3(-2.9, 0.05, 7.4)
	look = Vector3(2.3, 0, -8)
	if previous == 2:
		spawn = Vector3(0, 0.05, -7.7)
		look = Vector3(-3, 0, 9)
	block(Vector3.DOWN * 0.36, Vector3(22, 0.5, 24), WATER)
	barrier(Vector3.DOWN * 0.28, Vector3(22, 0.56, 24))
	portal(-11)
	block(Vector3(0, 4.9, -12), Vector3(24, 12, 0.9), DARK, Basis.IDENTITY, true)
	block(Vector3(0, 4.9, 12), Vector3(24, 12, 0.9), SPLASH, Basis.IDENTITY, true)
	lamp(DAY + Vector3.UP * 4, Color("ffefba"), 16, 9)
	lamp(Vector3(-6, 5, 1), Color("c3f5ff"), 22, 8)
	lamp(Vector3(3, 3, -6), Color("ffc966"), 12, 3.3)
	for i: int in 14:
		var z: float = i * 1.65 - 10.5
		var center: float = -3.1 * sin(z * 0.18) - 1.25
		var axes: Basis = Basis(Vector3.UP, sin(i * 2.6) * 0.32)
		block(Vector3(center, -0.095, z), Vector3(3.8 + cos(i), 0.22, 1.58), STONE, axes)
		for side: float in [-1.0, 1.0]:
			var x: float = side * (8.2 + 0.62 * cos(i * 2.73))
			var rock: Vector3 = Vector3(x, 0, z)
			if side > 0 or z < -5.0:
				block(rock + Vector3.UP * 4.8, Vector3(4.5, 12, 3), DARK, axes)
				block(rock - Vector3.RIGHT * side + Vector3.UP * 0.58,
						Vector3(4.3, 1.55, 3), STONE, axes)
				block(rock - Vector3.RIGHT * side + Vector3.UP * 1.38,
						Vector3(4.43, 0.16, 3.1), MOSS, axes)
				for j: int in 4:
					var root: Vector3 = rock + Vector3(-side * 2.9, 1.45, j * 0.4)
					span(root, root + Vector3(sin(j * 5.6), 0.3 + j * 0.26, 0.4),
							0.19, 0.12, MOSS.lightened(j * 0.09))
		block(Vector3(1.8, 8.8, z), Vector3(20, 2.1 + sin(i), 3), DARK, axes)
	for side: float in [-1.0, 1.0]:
		barrier(Vector3(side * 6.2, 2, 0), Vector3(0.5, 8, 24))
	for i: int in 49:
		var z: float = -4.8 + i * 0.34
		var foot: Vector3 = Vector3(-6.8 + cos(i * 3.5) * 0.28, 0, z)
		if i % 4 != 0 or done("restored"):
			var width: float = 0.35 if done("restored") else 0.22
			var tint: Color = SPLASH if i % 3 == 0 else POOLS
			block(foot + Vector3.UP * 4, Vector3(0.24, 8.3, width), tint)
		block(foot + Vector3.RIGHT * 0.4, Vector3(1.7, 0.19 + cos(i) * 0.2, 0.55), SPLASH)
	block(Vector3(-9, 4, 0), Vector3(0.55, 13, 26), SPLASH)
	_creel(Vector3(0.4, 0, 3.4))


func tick(_delta: float) -> void:
	if use(DOOR, "Enter Mill Hall", 2.6):
		go(2)
	if done("restored") and use(DAY, "Return to daylight", 3.0):
		go(0)


func _creel(at: Vector3) -> void:
	drum(at + Vector3.UP * 0.36, 0.4, 0.76, BOARD, Vector3.RIGHT)
	for x: float in [-0.32, 0.32]:
		drum(at + Vector3(x, 0.36, 0), 0.42, 0.08, END, Vector3.RIGHT)
	var crab: Vector3 = at + Vector3(-0.72, 0.13, -0.7)
	var shell_color: Color = Color("e25a26")
	drum(crab, 0.18, 0.17, shell_color)
	for s: float in [-1.0, 1.0]:
		for i: int in 3:
			span(crab, crab + Vector3(s * 0.32, -0.12, 0.13 * (i - 1)), 0.04, 0.04, shell_color)
		block(crab + Vector3(s * 0.17, 0.07, 0.21), Vector3(0.12, 0.11, 0.1), shell_color)
