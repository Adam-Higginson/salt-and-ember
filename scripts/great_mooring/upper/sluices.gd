extends "res://scripts/great_mooring/upper/works.gd"
## Three linked gates. Each handwheel swaps its own catch and each neighbour's.
## With the brake held there is no timer. Turning twice always undoes a mistake.

const BRAKE: Vector3 = Vector3(0, 0, 3.3)
const LINK: Array[int] = [3, 7, 6]
const FULL: int = 7

var _flow: int = 2
var _shutters: Array[MeshInstance3D] = []
var _falls: Array[MeshInstance3D] = []
var _wheels: Array[MeshInstance3D] = []
var _brake: MeshInstance3D
var _held: bool = false


func build() -> void:
	workshop()
	if done("sluices"):
		_flow = FULL
		_held = true
	_brake = piece(BRAKE, Vector3(2.5, 0.14, 1.7), GOLD)
	if _held:
		_brake.position.y = -0.06
	for s: float in [-1.0, 1.0]:
		block(BRAKE + Vector3(0.92 * s, 0.085, 0), Vector3(0.11, 0.025, 1.4), IRON)
		block(Vector3(s * 5.25, 3.5, -3.9), Vector3(0.5, 7, 1), END)
		_lamp(Vector3(s * 5.25, 2.6, -3.1), 8)
		for z: int in [-5, -2]:
			block(Vector3(0, 5.52, z), Vector3(14, 0.55, 0.33), OAK)
	block(Vector3(0, 5.4, -3.5), Vector3(11, 0.27, 3.2), END)
	block(Vector3(0, 0.06, -3.9), Vector3(11, 0.18, 2.7), WATER)
	barrier(Vector3(0, 3.1, -3.9), Vector3(11, 6.2, 2.75))
	for i: int in 3:
		var x: float = 3.85 * (i - 1)
		var hub: Vector3 = _hub(i)
		block(hub + Vector3(0, -0.5, -0.55), Vector3(0.36, 1.55, 0.38), END)
		drum(hub, 0.19, 0.9, IRON, Vector3.BACK)
		ring(hub + Vector3.BACK * 0.24, 0.58, Vector3.BACK)
		_wheels.append(piece(hub + Vector3.BACK * 0.24, Vector3(1.05, 0.14, 0.14), GOLD))
		_falls.append(piece(Vector3(x, 2.7, -3.45), Vector3(2.2, 5.25, 0.5), WATER))
		_shutters.append(piece(Vector3(x, 4.33, -3), Vector3(2.7, 1.85, 0.26), BOARD))
		for side: float in [-1.0, 1.0]:
			block(Vector3(x + side * 1.4, 3, -3.1), Vector3(0.22, 6, 0.46), END)
			if absf(x + side * 3.85) < 5.0:
				span(hub + Vector3.UP * 0.32, Vector3(x + side * 3.85, 3.35, -2.9),
						0.07, 0.07, GOLD)
		span(hub, Vector3(x, 3.35, -2.9), 0.08, 0.08, GOLD)
		lamp(Vector3(x, 3.3, -0.5), SPLASH, 7, 2)
	_sync(false)


func arrived() -> void:
	if not done("sluices"):
		say("Get all three streams running. Someone needs to hold the brass brake.", 5)


func tick(_delta: float) -> void:
	exits()
	check_clem()
	if done("sluices"):
		return
	if follow and use(BRAKE, "Ask Clem to hold the brake"):
		send_clem(BRAKE)
	if not follow and not _held and clem.global_position.distance_to(BRAKE) < 0.5:
		_held = true
		create_tween().tween_property(_brake, "position:y", -0.06, 0.18)
		say("The wheels are free. Each cable leads to a gate.")
	for i: int in 3:
		if use(_hub(i) + Vector3.DOWN, "Turn linked gates", 2.35):
			if not _held:
				say("Locked. Clem could stand on the brass brake.")
				return
			_flow ^= LINK[i]
			_sync(true)
			if _flow == FULL:
				release_bolt("sluices")
			return


func _hub(i: int) -> Vector3:
	return Vector3(3.85 * (i - 1), 1.0, -1.9)


func _sync(animate: bool) -> void:
	for i: int in 3:
		var flowing: bool = bool(_flow & (1 << i))
		var height: float = 5.98 if flowing else 4.33
		var amount: float = 1.0 if flowing else 0.001
		var angle: float = PI * 0.5 if flowing else 0.0
		if animate:
			var motor: Tween = create_tween().set_parallel()
			motor.tween_property(_shutters[i], "position:y", height, 0.35)
			motor.tween_property(_falls[i], "scale:x", amount, 0.35)
			motor.tween_property(_wheels[i], "rotation:z", angle, 0.35)
		else:
			_shutters[i].position.y = height
			_falls[i].scale.x = amount
			_wheels[i].rotation.z = angle
