extends "res://scripts/great_mooring/upper/works.gd"
## Carts stay on their rails. Either twin counts as one unit.
## Balance both loads at the two brass marks to engage the ratchet.

const LEFT: int = -1
const RIGHT: int = 1
const TRAVEL: float = 4.5

var _places: Array[int] = [0, 0]
var _crates: Array[MeshInstance3D] = []
var _bobs: Array[MeshInstance3D] = []
var _lights: Array[MeshInstance3D] = []
var _pips: Array[MeshInstance3D] = []
var _moving: float = 0.0
var _station: int = 0
var _steady: float = 0.0


func build() -> void:
	workshop()
	if done("balance"):
		var heavy: int = LEFT if done("heavy_left") else RIGHT
		_places = [-heavy if done("light_used") else 0, heavy]
	for side: int in [LEFT, RIGHT]:
		var pad: Vector3 = _pan(side)
		block(pad, Vector3(3.2, 0.04, 2.6), GOLD)
		block(pad + Vector3.UP * 0.02, Vector3(2.94, 0.05, 2.34), END)
		for x: float in [-0.5, 0.5]:
			drum(pad + Vector3(x, 0.05, 0), 0.24, 0.015, GOLD)
			var socket: Vector3 = pad + Vector3(x, 0.06, 0.89)
			block(socket, Vector3(0.82, 0.13, 0.32), IRON)
			var pip: MeshInstance3D = piece(socket + Vector3.UP * 0.08,
					Vector3(0.66, 0.06, 0.22), GLOW)
			pip.visible = done("balance")
			_pips.append(pip)
			block(pad + Vector3(x, 0.01, -2.0), Vector3(0.08, 0.03, 1.6), GOLD)
		var point: Vector3 = Vector3(pad.x, 0, -5.55)
		for s: float in [-1.0, 1.0]:
			block(point + Vector3(1.15 * s, 3.75, 0), Vector3(0.2, 7.5, 0.33), END)
			block(point + Vector3(1.15 * s, 4, 0.2), Vector3(0.86, 0.26, 0.08), GOLD)
		drum(point + Vector3.UP * 6.9, 0.65, 0.32, BOARD, Vector3.BACK)
		drum(point + Vector3.UP * 5, 0.055, 4.0, GOLD)
		_bobs.append(piece(point + Vector3.UP * 6, Vector3(1.13, 0.88, 1), IRON))
		var stripe: MeshInstance3D = piece(Vector3(0, 0, 0.55), Vector3(1.1, 0.24, 0.06), GOLD)
		stripe.reparent(_bobs[-1], false)
		_lights.append(piece(point + Vector3(0, 4, 0.62), Vector3(0.61, 0.27, 0.06), GLOW))
		_lights[-1].visible = done("balance")
		if done("balance"):
			_bobs[-1].position.y = 4
		_lamp(point + Vector3(1.5 * side, 3.8, 1), 8)
	block(Vector3(0, 6.9, -5.55), Vector3(14.4, 0.32, 0.42), OAK)
	for i: int in 2:
		var rail: Vector3 = Vector3(0, 0.28 + i * 1.55, -3.8)
		block(rail, Vector3(12.5, 0.24, 1.2), IRON)
		var cart: MeshInstance3D = piece(rail + Vector3(_places[i] * TRAVEL, 0.74, 0),
				Vector3(1.35, 1.2, 1.1), BOARD)
		_crates.append(cart)
		for j: int in i + 1:
			var dot: MeshInstance3D = piece(Vector3.ZERO, Vector3(0.25, 0.68, 0.08), IRON)
			dot.reparent(cart, false)
			dot.position = Vector3((j - i * 0.5) * 0.5, 0, 0.56)
		var lever: Vector3 = _control(i)
		drum(lever + Vector3.UP * 0.5, 0.25, 1.0, END)
		ring(lever + Vector3.UP, 0.44, Vector3.BACK)
		for j: int in i + 1:
			block(lever + Vector3((j - i * 0.5) * 0.29, 1, 0), Vector3(0.13, 0.44, 0.12), GOLD)
	barrier(Vector3(0, 1.6, -4.65), Vector3(12.5, 3.2, 3.4))


func arrived() -> void:
	if not done("balance"):
		say("Each plate needs two bars of weight. You and Clem weigh one bar each.", 7)


func tick(delta: float) -> void:
	exits()
	check_clem()
	if done("balance"):
		return
	_moving = maxf(_moving - delta, 0)
	var aligned: bool = _moving <= 0.0
	for side: int in [LEFT, RIGHT]:
		var pad: Vector3 = _pan(side)
		if _station != side and use(pad, "Call Clem to this plate", 2.25):
			send_clem(pad + Vector3.LEFT * side * 0.55)
			_station = side
		var load_count: int = int(_places[0] == side) + 2 * int(_places[1] == side)
		if _station == side and clem.global_position.distance_to(pad) < 1.15:
			load_count += 1
		if on_pan(pad):
			load_count += 1
		var index: int = int(side == RIGHT)
		for slot: int in 2:
			_pips[index * 2 + slot].visible = load_count >= slot + 1 and load_count <= 2
		var bob: MeshInstance3D = _bobs[index]
		bob.position.y = move_toward(bob.position.y, 6.0 - load_count, 4.0 * delta)
		_lights[index].visible = load_count == 2 and is_equal_approx(bob.position.y, 4.0)
		aligned = aligned and _lights[index].visible
	for i: int in 2:
		var next: int = LEFT if _places[i] == 0 else (RIGHT if _places[i] == LEFT else 0)
		var action: String = "Slide light crate" if i == 0 else "Slide heavy crate"
		var direction: String = ["left", "to centre", "right"][next + 1]
		if _moving <= 0 and use(_control(i), action + " " + direction):
			_places[i] = next
			if next != 0:
				var cargo: int = int(_places[0] == next) + 2 * int(_places[1] == next)
				if cargo > 2 or (cargo == 2 and _station == next):
					say("Too heavy. The weight has dropped below the brass line.")
			_moving = 0.55
			create_tween().tween_property(_crates[i], "position:x", next * TRAVEL, _moving)
			aligned = false
	_steady = _steady + delta if aligned else 0.0
	if _steady > 0.35:
		# Store the actual rail positions in the same checkpoint as the catch.
		if _places[1] == LEFT:
			flags["heavy_left"] = true
		if _places[0] != 0:
			flags["light_used"] = true
		release_bolt("balance")


func on_pan(pad: Vector3) -> bool:
	var offset: Vector3 = player.global_position - pad
	return absf(offset.x) < 1.6 and absf(offset.z) < 1.3 and absf(offset.y) < 0.18


func _control(i: int) -> Vector3:
	return Vector3((i - 0.5) * 3.6, 0, -1.65)


func _pan(side: int) -> Vector3:
	return Vector3(side * TRAVEL, 0, 1.1)
