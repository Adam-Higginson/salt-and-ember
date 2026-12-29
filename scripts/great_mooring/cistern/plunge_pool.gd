extends "res://scripts/great_mooring/cistern/chamber.gd"
## An answer from the other bank, before the long stretch alone.

const ARCH: Vector3 = Vector3(4, 0, -10)
const BRAKE: Vector3 = Vector3(3.5, 4.55, -7.9)
const WATCH: Vector3 = Vector3(-3, 4.55, -7.9)
var _gate: Node3D
var _called: bool = false
var _view: Marker3D


func build() -> void:
	spawn = Vector3(-3, 0.05, 7)
	look = Vector3(3, 1, -8)
	if previous == 7:
		spawn = ARCH + Vector3(0, 0.05, 2)
		look = Vector3(-3, 0, 7)
	vault(10, 11)
	deck(Vector3(-3, 0, 5.5), 8, 10)
	deck(Vector3(0.5, 0, -1), 10, 3, true)
	deck(Vector3(4, 0, -6.5), 6, 8)
	block(Vector3.DOWN * 0.46, Vector3(20, 0.3, 22), DEEP)
	for i: int in 6:
		block(Vector3(-7.8 + i * 0.43, 3, -7), Vector3(0.32, 7.3, 0.5), COLD)
	block(Vector3(0, 4.21, -8), Vector3(19, 0.55, 2.5), END)
	for i: int in 17:
		block(Vector3(i - 8, 4.85, -6.8), Vector3(0.12, 0.88, 0.12), OAK)
	block(Vector3(0, 5.3, -6.8), Vector3(18, 0.14, 0.14), BOARD)
	_lamp(Vector3(3, 7.5, -7), 6)
	_lamp(Vector3(-3, 7.5, -7), 9)
	block(BRAKE + Vector3.DOWN * 0.04, Vector3(1.6, 0.12, 1.6), GOLD)
	door(ARCH)
	_gate = Node3D.new()
	_gate.position = ARCH + Vector3.BACK * 0.35
	add_child(_gate)
	for i: int in 7:
		piece(Vector3(0.16, 3.5, 0.22), IRON, Vector3((i - 3) * 0.42, 1.75, 0), _gate)
	if done("answered"):
		_gate.position.y = 3.6


func arrived() -> void:
	place_clem(BRAKE if done("answered") else WATCH)
	if not done("answered"):
		say("Clem is on the gallery above the gate.")


func tick(delta: float) -> void:
	if rescue(-0.75):
		return
	if clem_arrived():
		player.camera_rig.release_shot()
		mark("answered")
		say("Clem has the brake. The bars are lifting.")
	if done("answered"):
		_gate.position.y = move_toward(_gate.position.y, 3.6, delta * 2.8)
		if _gate.position.y > 2.6 and use(ARCH, "Slip into the gallery"):
			go(7)
	elif not _called and use(ARCH, "Knock on the bars", 3.0):
		_called = true
		_view = Marker3D.new()
		add_child(_view)
		_view.position = Vector3(1.2, 5, 3)
		_view.look_at(Vector3(1.2, 3.1, -8))
		_view.reset_physics_interpolation()
		player.camera_rig.hold_shot(_view)
		send_across(BRAKE)


func _exit_tree() -> void:
	if _view and is_instance_valid(player) and is_instance_valid(player.camera_rig):
		if player.camera_rig.held_shot() == _view:
			player.camera_rig.release_shot(true)
