extends "res://scripts/great_mooring/upper/works.gd"
## Carts stay on their rails. Either twin counts as one unit.
## Balance both loads at the two brass marks to engage the ratchet.

const LEFT: int = -1
const RIGHT: int = 1
const TRAVEL: float = 4.5
const PULLEY_HEIGHT: float = 6.68
const MARK: float = 3.69
const DROP: float = 0.45
const EMPTY: float = MARK + 2.0 * DROP

var _places: Array[int] = [0, 0]
var _crates: Array[MeshInstance3D] = []
var _bobs: Array[MeshInstance3D] = []
var _lines: Array[MeshInstance3D] = []
var _lights: Array[MeshInstance3D] = []
var _pips: Array[MeshInstance3D] = []
var _moving: float = 0.0
var _station: int = 0
var _steady: float = 0.0


func build() -> void:
	workshop()
	if previous in [0, 2]:
		spawn.z = 5.58
	_daylight()
	if done("balance"):
		var heavy: int = LEFT if done("heavy_left") else RIGHT
		_places = [-heavy if done("light_used") else 0, heavy]
	for side: int in [LEFT, RIGHT]:
		var pad: Vector3 = _pan(side)
		if not fit(MODEL_PAN, pad, Vector3(3.2, 0.094, 2.6)):
			block(pad, Vector3(3.2, 0.04, 2.6), GOLD)
			block(pad + Vector3.UP * 0.02, Vector3(2.98, 0.05, 2.38), IRON)
		for x: float in [-0.5, 0.5]:
			drum(pad + Vector3(x, 0.053, 0), 0.24, 0.025, GOLD)
			var socket: Vector3 = pad + Vector3(x, 0.06, 0.89)
			block(socket, Vector3(0.72, 0.06, 0.26), IRON)
			var pip: MeshInstance3D = piece(socket + Vector3.UP * 0.05,
					Vector3(0.66, 0.06, 0.22), GLOW)
			pip.visible = done("balance")
			_pips.append(pip)
			block(pad + Vector3(x, 0.01, -2.0), Vector3(0.08, 0.03, 1.6), GOLD)
		var point: Vector3 = Vector3(pad.x, 0, -5.55)
		for s: float in [-1.0, 1.0]:
			var guide: Vector3 = point + Vector3.RIGHT * 1.15 * s
			if not fit(MODEL_OAK, guide + Vector3.UP * 3.58, Vector3(0.41, 7.16, 0.46)):
				timber(guide, guide + Vector3.UP * 7.5, 0.37, 0.43, END)
			block(point + Vector3(1.15 * s, MARK, 0.25), Vector3(0.71, 0.18, 0.08), Color("ba8137"))
		_hoist(point, side)
		_lights.append(piece(point + Vector3(0, MARK, 1.17), Vector3(0.61, 0.27, 0.06), GLOW))
		_lights[-1].visible = done("balance")
		if done("balance"):
			_bobs[-1].position.y = MARK
		_set_line(_bobs.size() - 1)
		var lantern: Vector3 = point + Vector3(2.11 * side, 3.88, 0.54)
		block(lantern + Vector3.UP * 1.83, Vector3(0.047, 2.88, 0.047), IRON)
		block(lantern + Vector3(0, 3.27, -0.18), Vector3(0.14, 0.13, 0.47), IRON)
		_lamp(lantern, 7.5, 0.86)
		lamp(point + Vector3(0, 5.45, 2.2), Color("ffcf86"), 5.8, 1.2)
	if not fit(MODEL_SLUICE_HEADER, Vector3(0, 7.15, -5.55), Vector3(14.4, 0.56, 0.56)):
		timber(Vector3(-7.2, 7.15, -5.55), Vector3(7.2, 7.15, -5.55), 0.56, 0.56, OAK)
	for side: float in [-1.0, 1.0]:
		for x: float in [0.0, 2.72, 5.65]:
			var collar: Vector3 = Vector3(side * x, 7.15, -5.55)
			if x == 0.0 and side < 0.0:
				continue
			block(collar, Vector3(0.41, 0.59, 0.62), IRON)
			block(collar + Vector3.BACK * 0.32, Vector3.ONE * 0.093, GOLD)
		for x: float in [3.12, 5.83]:
			var support: Vector3 = Vector3(side * x, 0, -3.8)
			timber(support, support + Vector3.UP * 1.78, 0.28, 0.57, END)
	for i: int in 2:
		var rail: Vector3 = Vector3(0, 0.28 + i * 1.55, -3.8)
		if not fit(MODEL_TRACK, rail, Vector3(12.5, 0.24, 1.2)):
			block(rail, Vector3(12.5, 0.24, 1.2), IRON)
			block(rail + Vector3.BACK * 0.606, Vector3(12.42, 0.148, 0.072), END)
			for j: int in 13:
				block(rail + Vector3(j - 6, 0, 0.65), Vector3.ONE * 0.061, GOLD)
		_cart(i, rail)
		var lever: Vector3 = _control(i)
		handwheel(lever + Vector3.UP, 0.44, MODEL_SLUICE_STAND)
		block(lever + Vector3(0, 1, -0.095), Vector3(0.57, 0.52, 0.11), IRON)
		for j: int in i + 1:
			block(lever + Vector3((j - i * 0.5) * 0.22, 1, 0.16), Vector3(0.098, 0.42, 0.08), GOLD)
	barrier(Vector3(0, 1.6, -4.65), Vector3(12.5, 3.2, 3.4))


func _daylight() -> void:
	for side: float in [-1.0, 1.0]:
		_lamp(Vector3(side * 9.42, 2.65, 5.85), 8.0)
		lamp(Vector3(side * 4.55, 2.8, 1.62), Color("ffb968"), 6.3, 2.7)
		timber(Vector3(side * 6.69, 7.1, -5.55), Vector3(side * 5.69, 6.0, -5.55),
				0.27, 0.27, END)
		_roof_light(Vector3(3.1 * side, 8.2, -3), Vector3(3.1 * side - 3.4, 0, -1),
				0.185 if side < 0 else 0.23)
		lamp(Vector3(6.65 * side, 1.04, -4.3), Color("ffab55"), 5.7, 1.9)
		lamp(Vector3(7.9 * side, 2.56, 4.5), Color("ffac51"), 7.8, 2.6)
	lamp(Vector3(0, 2.59, -1.6), Color("ffcf8d"), 5.8, 1.1)


func _cart(i: int, rail: Vector3) -> void:
	var cart: MeshInstance3D = piece(rail + Vector3(_places[i] * TRAVEL, 0.74, 0),
			Vector3(1.35, 1.2, 1.1), OAK)
	_crates.append(cart)
	# The stripes indicate weight. Keep them independent of the crate's ironwork.
	var size: Vector3 = Vector3(1.38, 1.2, 1.1)
	if fit(MODEL_BALLAST, Vector3.ZERO, size, Basis.IDENTITY, cart) or fit(
			MODEL_CRATE, Vector3.ZERO, size, Basis.IDENTITY, cart):
		cart.mesh = null
	else:
		for side: float in [-1.0, 1.0]:
			fix_to(cart, Vector3(side * 0.593, 0, 0), Vector3(0.137, 1.22, 1.16), END)
			fix_to(cart, Vector3(0, side * 0.494, 0), Vector3(1.42, 0.17, 1.21), IRON)
			for x: float in [-0.59, 0.59]:
				fix_to(cart, Vector3(x, side * 0.494, 0.61), Vector3.ONE * 0.093, GOLD)
	for j: int in i + 1:
		var at: Vector3 = Vector3((j - i * 0.5) * 0.5, 0, 0.56)
		fix_to(cart, at, Vector3(0.196, 0.82, 0.08), DARK)
		for end: float in [-1.0, 1.0]:
			drum(at + Vector3(0, end * 0.33, 0.047), 0.034, 0.02, GOLD, Vector3.BACK, cart)


func _hoist(point: Vector3, side: int) -> void:
	var pulley: Vector3 = point + Vector3(side * 0.44, PULLEY_HEIGHT, 0.42)
	var front: Basis = Basis(Vector3.UP, PI * 0.5)
	if not fit(MODEL_PULLEY, pulley + Vector3.UP * 0.08, Vector3(0.66, 1.34, 1.02), front):
		drum(pulley, 0.39, 0.32, IRON, Vector3.BACK)
		for z: float in [-0.16, 0.16]:
			drum(pulley + Vector3.BACK * z, 0.46, 0.084, GOLD, Vector3.BACK)
		drum(pulley + Vector3.BACK * 0.224, 0.35, 0.05, END, Vector3.BACK)
		block(pulley + Vector3(0, 0.22, 0.266), Vector3(0.22, 0.63, 0.12), GOLD)
		drum(pulley + Vector3.BACK * 0.34, 0.12, 0.11, IRON, Vector3.BACK)
	drum(pulley + Vector3(0, 0, 0.33), 0.18, 0.09, GOLD, Vector3.BACK)
	drum(pulley + Vector3(0, 0, 0.396), 0.084, 0.055, IRON, Vector3.BACK)
	var tail: MeshInstance3D = _cord(pulley + Vector3(side * 0.425, -1.13, 0))
	tail.scale.y = 2.26
	_lines.append(_cord(point + Vector3.BACK * 0.42))
	var bob: MeshInstance3D = piece(point + Vector3.UP * EMPTY, Vector3(1.57, 1.25, 1.38), STONE)
	_bobs.append(bob)
	if fit(MODEL_WEIGHT, Vector3(0, 0.085, 0.42), Vector3(1.65, 1.57, 1.4), Basis.IDENTITY, bob):
		bob.mesh = null
		for j: int in 3:
			drum(Vector3(0, 0.83 + j * 0.049, 0.42), 0.085, 0.046, Color("b87a35"), Vector3.UP, bob)
		fix_to(bob, Vector3(0, 0, 1.12), Vector3(1.6, 0.076, 0.05), GOLD)
		return
	if fit(MODEL_SLAB, Vector3.ZERO, Vector3(1.57, 1.25, 1.38), Basis.IDENTITY, bob):
		bob.mesh = null
	ring(Vector3(0, 0.673, 0.42), 0.19, Vector3.BACK, bob)
	for edge: float in [-1.0, 1.0]:
		fix_to(bob, Vector3(edge * 0.54, 0, 0), Vector3(0.21, 1.31, 1.47), IRON)
		fix_to(bob, Vector3(0, edge * 0.56, 0), Vector3(1.62, 0.13, 1.43), IRON)
		for y: float in [-0.53, 0.53]:
			fix_to(bob, Vector3(edge * 0.54, y, 0.743), Vector3.ONE * 0.084, GOLD)
	fix_to(bob, Vector3(0, 0, 0.74), Vector3(1.61, 0.14, 0.053), GOLD)


func _cord(at: Vector3) -> MeshInstance3D:
	var rope: CylinderMesh = CylinderMesh.new()
	rope.radial_segments = 12
	rope.top_radius = 0.057
	rope.bottom_radius = 0.057
	rope.height = 1.0
	var hemp: ShaderMaterial = ShaderMaterial.new()
	hemp.shader = preload("res://shaders/great_mooring/hemp.gdshader")
	rope.material = hemp
	var cord: MeshInstance3D = MeshInstance3D.new()
	cord.mesh = rope
	cord.position = at
	add_child(cord)
	return cord


func _set_line(index: int) -> void:
	var length: float = PULLEY_HEIGHT - (_bobs[index].position.y + 0.788)
	_lines[index].scale.y = length
	_lines[index].position.y = PULLEY_HEIGHT - length * 0.5


func arrived() -> void:
	frame_workshop()
	if not done("balance"):
		say("Each plate needs two bars. You and Clem weigh one each.", 7)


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
		bob.position.y = move_toward(bob.position.y, EMPTY - load_count * DROP, 4.0 * DROP * delta)
		_set_line(index)
		_lights[index].visible = load_count == 2 and is_equal_approx(bob.position.y, MARK)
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
					say("Too heavy. The weight is below the brass line.")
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
