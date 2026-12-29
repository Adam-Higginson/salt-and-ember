extends "res://scripts/great_mooring/cistern/chamber.gd"
## An answer from the other bank, before the long stretch alone.

const ARCH: Vector3 = Vector3(4, 0, -10)
var _gate: Node3D
var _wait: float = 0.0


func build() -> void:
	spawn = Vector3(-3, 0.05, 7)
	look = Vector3(3, 1, -8)
	vault(10, 11)
	deck(Vector3(-3, 0, 5.5), 8, 10)
	deck(Vector3(0.5, 0, -1), 10, 3, true)
	deck(Vector3(4, 0, -6.5), 6, 8)
	block(Vector3.DOWN * 0.46, Vector3(20, 0.3, 22), DEEP)
	for i: int in 6:
		block(Vector3(-7.8 + i * 0.43, 3, -7), Vector3(0.32, 7.3, 0.5), COLD)
	block(Vector3(0, 5, -8), Vector3(19, 0.55, 2.5), END)
	for i: int in 17:
		block(Vector3(i - 8, 5.8, -6.8), Vector3(0.12, 1.4, 0.12), OAK)
	block(Vector3(0, 6.5, -6.8), Vector3(18, 0.14, 0.14), BOARD)
	_lamp(Vector3(3, 6.2, -7), 6)
	door(ARCH)
	_gate = Node3D.new()
	_gate.position = ARCH + Vector3.BACK * 0.35
	add_child(_gate)
	for i: int in 7:
		piece(Vector3(0.16, 3.5, 0.22), IRON, Vector3((i - 3) * 0.42, 1.75, 0), _gate)
	if done("answered"):
		_gate.position.y = 3.6


func arrived() -> void:
	if not done("answered"):
		say("Footsteps on the gallery above the gate.")


func tick(delta: float) -> void:
	if rescue(-0.75):
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			mark("answered")
			say("Two knocks in reply. Clem is up there!")
	if done("answered"):
		_gate.position.y = move_toward(_gate.position.y, 3.6, delta * 2.8)
		if _gate.position.y > 2.6 and use(ARCH, "Slip into the gallery"):
			go(7)
	elif _wait <= 0.0 and use(ARCH, "Knock on the bars", 3.0):
		say("The footsteps stop.")
		_wait = 1.6
