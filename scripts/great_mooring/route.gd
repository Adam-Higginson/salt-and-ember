@tool
extends "res://scripts/great_mooring/blockout.gd"
## Local -Z leads out of the room. The timber gate caps the future passage.

@export var sluice: bool = false


func build() -> void:
	for s: float in [-1.0, 1.0]:
		var post: Vector3 = Vector3.RIGHT * s * 2.27
		block(post + Vector3.UP * 3, Vector3(0.55, 6, 1.25), END, Basis.IDENTITY, true)
		_lamp(post + Vector3.UP * 2.6 + Vector3.BACK * 0.8, 7)
		span(post + Vector3.UP * 4.0, Vector3.UP * 5.95, 0.38, 0.38, OAK)
		if sluice:
			_gate(s)
		else:
			_weight(s)
	block(Vector3.UP * 6, Vector3(5.5, 0.58, 1.3), OAK, Basis.IDENTITY, true)
	block(Vector3(0, 2.5, -1.75), Vector3(4.5, 5, 0.5), END, Basis.IDENTITY, true)
	if sluice:
		for i: int in 13:
			var arc: Basis = Basis(Vector3.BACK, PI * (i + 0.5) / 13.0)
			block(Vector3.UP * 3.36 + arc.x * 2.43,
					Vector3(0.76, 0.62, 1.64), STONE, arc)
		for sign_x: float in [-1.0, 1.0]:
			block(Vector3(sign_x * 2.5, 1.7, 0), Vector3(0.9, 3.4, 1.65), STONE)
	for i: int in 8:
		block(Vector3((i - 3.5) * 0.5, 2.45, -1.45), Vector3(0.44, 4.9, 0.18), OAK)


func _gate(side: float) -> void:
	var valve: Vector3 = Vector3(side * 0.86, 1.65, -1.15)
	block(valve + Vector3.DOWN * 0.19, Vector3(1.64, 2.93, 0.32), DARK, Basis.IDENTITY, true)
	ring(valve + Vector3.BACK * 0.24, 0.52, Vector3.BACK)
	for i: int in 3:
		block(valve + Vector3.BACK * 0.24, Vector3(0.94, 0.1, 0.12), GOLD,
				Basis(Vector3.BACK, i * PI / 3.0))


func _weight(side: float) -> void:
	var pulley: Vector3 = Vector3(side * 1.23, 5.18, 0.44)
	drum(pulley, 0.51, 0.5, END, Vector3.BACK)
	drum(pulley + Vector3.BACK * 0.29, 0.27, 0.1, GOLD, Vector3.BACK)
	var height: float = 2.95 + side * 0.42
	drum(pulley - Vector3.UP * height * 0.5, 0.055, height, BOARD)
	drum(pulley - Vector3.UP * height, 0.39, 1.25, IRON)
	barrier(pulley - Vector3.UP * 3.3, Vector3(0.8, 3.8, 0.8))
