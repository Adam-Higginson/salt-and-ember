extends "res://scripts/great_mooring/cistern/chamber.gd"
## Two three-position sluices share the middle channel. At the correct head
## all three floats line up with the brass marks on the wall.

const Grotto = preload("res://scripts/great_mooring/grotto.gd")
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
	haze(Vector3(0, -1.1, 2.5), Vector2(15, 5), 0.34)
	spawn = Vector3(0, 0.05, 9)
	deck(Vector3(0, 0, 8.5), 15, 8, true)
	deck(Vector3(0, 0, -8.5), 15, 8, true)
	door(NORTH)
	door(SOUTH, PI)
	if previous == 8:
		spawn = Vector3(0, 0.05, -9)
		look = SOUTH
	for side: float in [-1, 1]:
		var ledge: Vector3 = Vector3(5.5 * side, 3.8, -5)
		deck(ledge, 4.0, 2.6, true)
		_balcony(ledge, side)
		for z: int in [-3, 2]:
			prop(MODEL_PILLAR, Vector3(6.53 * side, -0.43, z), Vector3(2.35, 2.5, 2.35))
			prop(MODEL_FERN, Vector3(5.86 * side, 0.75, z + 0.38), Vector3.ONE, side)
		_lamp(ledge + Vector3(0, 2.6, 0.5), 8)
		span(ledge + Vector3.UP * 2.6, ledge + Vector3.UP * 6, 0.12, 0.12, END)
	if not fit(MODEL_PLATE, BRAKE, Vector3(1.7, 0.09, 1.7)):
		block(BRAKE, Vector3(1.7, 0.09, 1.7), GOLD)
	_banks()
	_catwalk = Node3D.new()
	add_child(_catwalk)
	_catwalk.position = Vector3(0, 3.8 if done("floats") else 6.8, -5)
	if not fit(MODEL_DECK, Vector3.DOWN * 0.165, Vector3(7, 0.33, 1.95),
			Basis.IDENTITY, _catwalk):
		piece(Vector3(7, 0.33, 1.95), END, Vector3.DOWN * 0.165, _catwalk)
		for i: int in 17:
			var at: Vector3 = Vector3((i - 8) * 0.411, 0, 0)
			piece(Vector3(0.399, 0.045, 1.95), BOARD, at, _catwalk)
			if i % 4 == 0:
				piece(Vector3(0.18, 0.31, 0.06), IRON, at + Vector3(0, -0.15, 0.99), _catwalk)
	for side: float in [-1, 1]:
		fit(MODEL_PULLEY, Vector3(3.2 * side, 8, -4.2), Vector3(0.62, 1.08, 0.51))
		piece(Vector3(0.1, 7, 0.1), GOLD, Vector3(3.2 * side, 3.4, 0.8), _catwalk)
		span(Vector3(3.2 * side, 8, -4.2), Vector3(2.25 * side, 6, 0.5), 0.1, 0.1, GOLD)
	block(Vector3.DOWN * 2.5, Vector3(15, 0.3, 9), DEEP)
	if done("floats"):
		_settings = [1, 2]
	for i: int in 3:
		var z: float = (i - 1) * 3.0
		_floats.append(float_deck(Vector3(0, _head(i), z), Vector3(3.6, 1.1, 2.96)))
		# Dark end caps separate the three floats even when all are level.
		for sign_z: float in [-1, 1]:
			piece(Vector3(3.6, 0.13, 0.31), IRON, Vector3(0, -0.045, 1.32 * sign_z),
					_floats[i])
			piece(Vector3(3.3, 0.033, 0.04), GOLD, Vector3(0, 0.013, 1.18 * sign_z),
					_floats[i])
		lamp(Vector3(0, 2.3, z), Color("ffbd68"), 4.4, 1.1)
		_streams.append(piece(Vector3(14.7, 0.25, 2.95), Color("11889d"),
				Vector3(0, _head(i) - 0.59, z), self))
		for side: int in [-1, 1]:
			var edge: Vector3 = Vector3(side * 2.15, 0, z)
			if not fit(MODEL_SPOKE, edge, Vector3(0.28, 5, 0.4)):
				block(edge, Vector3(0.28, 5, 0.4), END)
			block(edge, Vector3(0.37, 0.18, 0.51), GOLD)
			block(edge + Vector3.UP * 0.1, Vector3(0.36, 0.04, 0.49), GLOW)
			block(edge + Vector3.UP * 2.47, Vector3(0.3, 0.08, 0.42), OAK)
	for i: int in 2:
		var at: Vector3 = INLETS[i]
		_valve(at)


func _valve(at: Vector3) -> void:
	# The moving hand is still the clearest spoke. The retaining nut and
	# fixed iron ribs sit behind it on the brass rim.
	block(at + Vector3.UP * 0.7, Vector3(0.5, 1.4, 0.6), END, Basis.IDENTITY, true)
	if not fit(MODEL_OAK, at + Vector3.UP * 1.01, Vector3(0.66, 2.02, 0.69)):
		block(at + Vector3.UP * 1.01, Vector3(0.61, 2.02, 0.65), OAK)
		for y: float in [0.14, 0.52, 1.95]:
			block(at + Vector3.UP * y, Vector3(0.68, 0.14, 0.71), IRON)
			for x: float in [-0.19, 0.19]:
				block(at + Vector3(x, y, 0.36), Vector3(0.054, 0.054, 0.034), GOLD)
		moss(at + Vector3(0.15, 0.22, 0.37), 0.34, 0.21)
	var hub: Vector3 = at + Vector3(0, 1.3, 0.51)
	if not prop(MODEL_VALVE, hub - Vector3.BACK * 0.14, Vector3.ONE * 1.3, -PI / 2):
		for i: int in 3:
			var axes: Basis = Basis(Vector3.BACK, PI * i / 3)
			block(hub, Vector3(0.061, 1.02, 0.084), END, axes)
		ring(hub, 0.62, Vector3.BACK)
	_hands.append(piece(Vector3(0.12, 1.08, 0.12), GLOW, hub + Vector3.BACK * 0.096, self))
	drum(hub + Vector3.BACK * 0.14, 0.129, 0.13, GOLD, Vector3.BACK)
	drum(hub + Vector3.BACK * 0.21, 0.068, 0.032, IRON, Vector3.BACK)
	_lamp(at + Vector3(0, 2.32, 0), 5)


func _balcony(ledge: Vector3, side: float) -> void:
	var lip: Vector3 = ledge + Vector3.BACK * 1.24
	if not fit(MODEL_RAIL, lip + Vector3.UP * 0.36, Vector3(3.87, 1.0, 0.21)):
		for i: int in 4:
			var at: Vector3 = lip + Vector3.RIGHT * (i - 1.5) * 1.23
			block(at + Vector3.UP * 0.37, Vector3(0.13, 0.96, 0.13), OAK)
			block(at + Vector3.DOWN * 0.15, Vector3(0.19, 0.24, 0.18), IRON)
			block(at + Vector3(0, -0.15, 0.11), Vector3(0.07, 0.07, 0.06), GOLD)
		for h: float in [0.31, 0.76]:
			block(lip + Vector3.UP * h, Vector3(3.87, 0.09, 0.09), OAK)
	for z: float in [-0.86, 0.86]:
		_rib(ledge + Vector3(side * 1.54, -2.77, z), ledge + Vector3(-side, -0.42, z),
				0.25, 0.28, OAK)
		_rib(ledge + Vector3(side * 1.54, -2.9, z), ledge + Vector3(side * 1.54, -0.44, z),
				0.36, 0.36, END)


func _banks() -> void:
	var cave: Grotto = Grotto.new(68)
	for side: float in [-1, 1]:
		for i: int in 6:
			var height: float = 1.7 + cos(i * 4.12 + side) * 1.2
			var at: Vector3 = Vector3(side * 7.24, -1.18, i * 1.57 - 4)
			if not fit(MODEL_BASALT, at, Vector3(1.95, height, 2.2)):
				cave.rock(at, Vector3(1.95, height, 2.2), DARK)
			var bank: Vector3 = at + Vector3(-side * 0.55, height * 0.49, 0)
			if i % 2 == 0 and not fit(MODEL_FERN, bank, Vector3.ONE * 0.68):
				cave.fern(bank, 0.58)
			moss(bank - Vector3.RIGHT * side * 0.27, 0.83, 0.51, Basis(Vector3.UP, -side * PI / 2))
		for z: float in [0.0, 5.0]:
			moss(Vector3(side * 6.18, 3.92, z), 1.46, 0.68, Basis(Vector3.UP, -side * PI / 2))
	cave.bake(self)


func _head(i: int) -> float:
	match i:
		0: return float(_settings[1] - 2)
		1: return float(_settings[0] + _settings[1] - 3)
		_: return float(_settings[0] - 1)


func arrived() -> void:
	place_clem(BRAKE if done("floats") else WATCH)
	if not done("floats"):
		say("Level the floats with the brass stops to lower Clemâ€™s bridge.", 6)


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
