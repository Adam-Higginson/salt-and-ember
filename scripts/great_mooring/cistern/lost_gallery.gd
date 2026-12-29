extends "res://scripts/great_mooring/cistern/chamber.gd"
## Two three-position sluices share the middle channel. At the correct head
## all three floats line up with the brass marks on the wall.

const NORTH: Vector3 = Vector3(0, 0, -12)
const INLETS: Array[Vector3] = [Vector3(-2.2, 0, 6), Vector3(2.2, 0, 6)]
var _floats: Array[AnimatableBody3D] = []
var _streams: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []
var _settings: Array[int] = [0, 0]


func build() -> void:
	vault(8, 13)
	spawn = Vector3(0, 0.05, 9)
	deck(Vector3(0, 0, 8.5), 15, 8)
	deck(Vector3(0, 0, -8.5), 15, 8)
	door(NORTH)
	block(Vector3.DOWN * 2.5, Vector3(15, 0.3, 9), DEEP)
	if done("floats"):
		_settings = [1, 2]
	for i: int in 3:
		var z: float = (i - 1) * 3.0
		_floats.append(float_deck(Vector3(0, _head(i), z), Vector3(3.6, 1.1, 2.96)))
		_streams.append(piece(Vector3(14.7, 0.25, 2.95), Color("11889d"),
				Vector3(0, _head(i) - 0.59, z), self))
		for side: int in [-1, 1]:
			var edge: Vector3 = Vector3(side * 2.15, 0, z)
			block(edge, Vector3(0.28, 5, 0.4), END)
			block(edge, Vector3(0.37, 0.18, 0.51), GLOW)
	for i: int in 2:
		var at: Vector3 = INLETS[i]
		block(at + Vector3.UP * 0.7, Vector3(0.5, 1.4, 0.6), END, Basis.IDENTITY, true)
		ring(at + Vector3(0, 1.3, 0.4), 0.62, Vector3.BACK)
		_hands.append(piece(Vector3(0.1, 1, 0.12), GLOW, at + Vector3(0, 1.3, 0.48), self))
		_lamp(at + Vector3(0, 2.3, 0), 5)


func _head(i: int) -> float:
	match i:
		0: return float(_settings[1] - 2)
		1: return float(_settings[0] + _settings[1] - 3)
		_: return float(_settings[0] - 1)


func arrived() -> void:
	if not done("floats"):
		say("The middle float takes water from both sides. Look for the brass marks.", 6)


func tick(delta: float) -> void:
	if rescue(-1.25):
		return
	for i: int in 2:
		_hands[i].rotation.z = float(1 - _settings[i]) * PI / 3.0
		if not done("floats") and use(INLETS[i], "Turn inlet  %d / 3" % (_settings[i] + 1)):
			_settings[i] = (_settings[i] + 1) % 3
			if _settings == [1, 2]:
				mark("floats")
				say("The floats catch against the stops.")
	for i: int in 3:
		var y: float = move_toward(_floats[i].position.y, _head(i), delta * 1.8)
		_floats[i].position.y = y
		_streams[i].position.y = y - 0.59
	if use(NORTH, "Enter the workshop" if done("floats") else "The floats are still loose"):
		if done("floats"):
			go(8)
		else:
			say("All three must be level to free the latch.")
