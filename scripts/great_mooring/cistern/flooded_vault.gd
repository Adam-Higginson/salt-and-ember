extends "res://scripts/great_mooring/cistern/chamber.gd"
## Pulling a ring reverses its drain and those immediately beside it.
## The three bright jets are the state display, no binary readout needed.

const EXIT: Vector3 = Vector3(0, 0, -11)
const BACK_DOOR: Vector3 = Vector3(0, 0, 11.25)
const OVERFLOW: Vector3 = Vector3(-8, 5.2, 0.5)
var _open: Array[bool] = [false, true, true]
var _jets: Array[MeshInstance3D] = []
var _seals: Array[MeshInstance3D] = []
var _flood: MeshInstance3D
var _shot: int = -1
var _valves: Node3D


func build() -> void:
	vault(10, 12)
	_valves = Node3D.new()
	add_child(_valves)
	deck(Vector3(0, 0, 7.75), 19, 7.5)
	deck(Vector3(0, 0, -3.75), 3.5, 15.5, true)
	door(EXIT)
	door(BACK_DOOR, PI)
	if done("hoist"):
		# The service hoist has unlatched the overflow. With all three
		# jets open the header has enough force to shut them together.
		ring(OVERFLOW, 0.88, Vector3.BACK)
		block(Vector3(-8, 0.025, 8), Vector3(1.9, 0.05, 1.2), GOLD)
		_lamp(OVERFLOW + Vector3.UP * 1.3, 7)
		span(OVERFLOW, Vector3(-5.5, 6, -4), 0.23, 0.23, GOLD)
	for i: int in 2:
		var header: Vector3 = Vector3((i - 0.5) * 5.5, 6, -4)
		block(header, Vector3(5.5, 0.2, 0.2), GOLD)
		for side: float in [-1, 1]:
			span(header, header + Vector3(2.75 * side, -2.45, 0), 0.12, 0.12, GOLD)
	block(Vector3.DOWN * 3.5, Vector3(19, 0.2, 22), DEEP)
	_flood = piece(Vector3(19, 0.23, 15.5), Color("17778d"), Vector3(0, 0.48, -3.75), self)
	if done("drained"):
		_open.fill(true)
		_flood.position.y = -3.4
		_valves.position.y = 3.0
	for i: int in 3:
		var hook: Vector3 = _valve_point(i)
		drum(hook + Vector3.UP * 2.8, 0.47, 4.75, STONE, Vector3.UP, _valves)
		drum(hook + Vector3.UP * 0.76, 0.64, 0.45, IRON, Vector3.UP, _valves)
		ring(hook, 0.72, Vector3.BACK, _valves)
		_jets.append(piece(Vector3(0.75, 5, 0.75), COLD, hook + Vector3(0, -2, -0.9), self))
		_seals.append(piece(Vector3(1.45, 0.17, 0.32), GLOW, hook + Vector3.UP * 1.6, self))
		block(_post(i), Vector3(1.8, 0.05, 0.85), GOLD)
		_lamp(_post(i) + Vector3(1.55, 1.2, 0), 5)
	_update_jets()


func arrived() -> void:
	equip()
	claw.bit.connect(_on_strike)
	if not done("drained"):
		say("Stop all three streams to drain the vault. The rings are linked.", 5)


func tick(delta: float) -> void:
	if rescue(-1.2):
		return
	if use(BACK_DOOR, "Return to the great wheel"):
		go(9)
	if done("drained"):
		_valves.position.y = move_toward(_valves.position.y, 3.0, delta * 2.5)
		_flood.position.y = move_toward(_flood.position.y, -3.4, delta * 1.3)
		if use(EXIT, "Descend to the Sunless Lake"):
			go(11)
		return
	if player.global_position.z < 3.65:
		player.reset_motion()
		player.global_position = spawn
		player.reset_physics_interpolation()
		say("The current sweeps you back. Stop all three streams.")
	if claw.state != Grapple.State.READY:
		return
	var index: int = _aimed_valve()
	if index < 0:
		return
	var hook: Vector3 = OVERFLOW if index == 3 else _valve_point(index)
	var labels: Array[String] = ["Pull left valve", "Pull middle valve", "Pull right valve",
			"Pull the hoist overflow"]
	if sight(hook, labels[index]) and fire(hook):
		_shot = index


func _aimed_valve() -> int:
	if done("hoist") and near(Vector3(-8, 0, 8), 1.7):
		return 3
	var best: float = 0.89
	var target: int = -1
	for i: int in 3:
		if near(_post(i), 1.55):
			return i
		var score: float = alignment(_valve_point(i))
		if score > best:
			best = score
			target = i
	if done("hoist") and alignment(OVERFLOW) > best:
		return 3
	return target


func _post(i: int) -> Vector3:
	return Vector3((i - 1) * 5.5, 0, 5.45)


func _valve_point(i: int) -> Vector3:
	return Vector3((i - 1) * 5.5, 3.5, -4)


func _update_jets() -> void:
	for i: int in 3:
		_jets[i].visible = not _open[i]
		_seals[i].visible = _open[i]


func _on_strike(_caught: HookCatch) -> void:
	if _shot < 0:
		return
	if _shot == 3:
		if _open.has(true):
			say("The overflow needs the pressure of all three streams.")
		else:
			_open.fill(true)
	else:
		for i: int in 3:
			if absi(i - _shot) <= 1:
				_open[i] = not _open[i]
	_shot = -1
	_update_jets()
	if not _open.has(false):
		mark("drained")
		say("Under the water, a causeway.")
