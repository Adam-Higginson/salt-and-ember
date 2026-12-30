extends "res://scripts/great_mooring/spaces/space.gd"
## Behind the mill stream's fall: wet steps down to the shutter.

signal left_for_home

const MOUTH: Vector3 = Vector3(-12, 10.4, 35)
const TOP: Vector3 = Vector3(-12, 10.4, 41)
const FOOT: Vector3 = Vector3(-12, 6, 49.4)


func build() -> void:
	shell("mouth", DARK, true, "n")
	shell("falls", DARK)
	shell("way_in", DARK)
	mass(Vector3(-14.5, 6, 37.5), Vector3(-9.5, 10.4, 41))
	flight(TOP, FOOT, 5.0)
	# A kerb along the drop.
	var kerb: Vector3 = (TOP + FOOT) * 0.5 + Vector3(2.4, 0.5, 0)
	var slope: Basis = Basis.looking_at((FOOT - TOP).normalized())
	block(kerb, Vector3(0.24, 0.9, TOP.distance_to(FOOT)), DARK, slope, true)
	mass(Vector3(-9.7, 10.4, 37.5), Vector3(-9.5, 11.3, 41), DARK)
	# Stone either side of the shutter.
	for side: float in [-1.0, 1.0]:
		mass(Vector3(-4 + side * 1.9, 6, 53.8), Vector3(-4 + side * 2.6, 11.5, 54.2), DARK)
	mass(Vector3(-5.9, 10.3, 53.8), Vector3(-2.1, 11.5, 54.2), DARK)
	# The fall itself, and the island's daylight through it.
	block(Vector3(-12, 11.6, 30), Vector3(6, 3, 0.16), COLD)
	barrier(Vector3(-12, 12, 29.8), Vector3(6, 4, 0.3))
	lamp(Vector3(-12, 12.2, 31.5), Color("d9f1ff"), 14, 5.0)
	lamp(Vector3(-12, 11.8, 41), Color("a9d4e6"), 12, 2.0)
	lamp(Vector3(-3, 9.8, 44), Color("7fb3c9"), 12, 1.6)
	_lamp(Vector3(-1.6, 8.6, 51.1), 7)
	_lamp(Vector3(-6.4, 8.6, 51.1), 7)
	drone(&"fall", Vector3(-12, 11.6, 31), 0.0, 34.0)


func tick(_delta: float) -> void:
	if done("chain") and here().z < 32.2:
		left_for_home.emit()
