extends "res://scripts/great_mooring/cistern/chamber.gd"
## Two three-position sluices share the middle channel. At the correct head
## all three floats line up with the brass marks on the wall.

const NORTH: Vector3 = Vector3(0, 0, -12)
const INLETS: Array[Vector3] = [Vector3(-2.2, 0, 6), Vector3(2.2, 0, 6)]
const SOUTH: Vector3 = Vector3(0, 0, 12)
const WATCH: Vector3 = Vector3(-5.5, 3.8, -5)
const BRAKE: Vector3 = Vector3(5.5, 3.8, -5)
var _catwalk: Node3D
var _released: bool = false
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
	door(SOUTH, PI)
	if previous == 8:
		spawn = Vector3(0, 0.05, -9)
		look = SOUTH
	for side: float in [-1, 1]:
		var ledge: Vector3 = Vector3(5.5 * side, 3.8, -5)
		deck(ledge, 4.0, 2.6, true)
		_lamp(ledge + Vector3(0, 2.6, 0.5), 8)
		span(ledge + Vector3.UP * 2.6, ledge + Vector3.UP * 6, 0.12, 0.12, END)
	block(BRAKE, Vector3(1.7, 0.09, 1.7), GOLD)
	_catwalk = Node3D.new()
	add_child(_catwalk)
	_catwalk.position = Vector3(0, 3.8 if done("floats") else 6.8, -5)
	piece(Vector3(7, 0.33, 1.95), BOARD, Vector3.DOWN * 0.165, _catwalk)
	for side: float in [-1, 1]:
		piece(Vector3(0.1, 7, 0.1), GOLD, Vector3(3.2 * side, 3.4, 0.8), _catwalk)
		span(Vector3(3.2 * side, 8, -4.2), Vector3(2.25 * side, 6, 0.5), 0.1, 0.1, GOLD)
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
	place_clem(BRAKE if done("floats") else WATCH)
	if not done("floats"):
		say("Level the floats with the brass stops to lower Clem’s bridge.", 6)


func tick(delta: float) -> void:
	if rescue(-1.25):
		return
	if use(SOUTH, "Return to the pool"):
		go(6)
	if _released:
		_catwalk.position.y = move_toward(_catwalk.position.y, 3.8, delta * 2.0)
		if is_equal_approx(_catwalk.position.y, 3.8):
			_released = false
			send_across(BRAKE)
	if clem_arrived():
		mark("floats")
		say("Clem has opened the workshop.")
	for i: int in 2:
		_hands[i].rotation.z = float(1 - _settings[i]) * PI / 3.0
		if done("floats") or _released or _in_transit:
			continue
		if use(INLETS[i], "Turn inlet  %d / 3" % (_settings[i] + 1)):
			_settings[i] = (_settings[i] + 1) % 3
			if is_zero_approx(_head(0)) and is_zero_approx(_head(2)):
				_released = true
				say("The floats catch. The bridge above is coming down.")
			else:
				say("One end rises with each inlet. The middle takes both.")
	for i: int in 3:
		var y: float = move_toward(_floats[i].position.y, _head(i), delta * 1.8)
		_floats[i].position.y = y
		_streams[i].position.y = y - 0.59
	if _released or _in_transit:
		return
	if use(NORTH, "Enter the workshop" if done("floats") else "The floats are still loose"):
		if done("floats"):
			go(8)
		else:
			say("All three must be level to free the latch.")
