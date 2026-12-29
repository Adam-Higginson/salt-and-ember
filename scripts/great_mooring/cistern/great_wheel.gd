extends "res://scripts/great_mooring/cistern/chamber.gd"
## A level cradle, suspended like a ferris wheel cabin. The ratchet catches
## in two positions so first-time players have time to line up both shots.

const Wheel = preload("res://scenes/prototype/great_mooring/mechanisms/great_waterwheel.tscn")
const BOARDING: Vector3 = Vector3(-16, 0, 10)
const LANDING: Vector3 = Vector3(16, 0, 10)
const EXIT: Vector3 = Vector3(16, 0, 4)
const RADIUS: float = 9.0

var _cradle: AnimatableBody3D
var _rotor: Node3D
var _arm: MeshInstance3D
var _travel: float = 0.0
var _released: bool = false


func build() -> void:
	spawn = Vector3(-16, 0.05, 14)
	look = Vector3(0, 2, 4)
	vault(24, 20, 18)
	block(Vector3.DOWN * 10.5, Vector3(39, 0.18, 35), DEEP)
	var wheel: Node3D = Wheel.instantiate()
	add_child(wheel)
	_rotor = wheel.get_node("Rotor") as Node3D
	for side: float in [-1, 1]:
		deck(Vector3(16.6 * side, 0, 10.1), 5.8, 13.2, true)
		for i: int in 6:
			block(Vector3(side * 18.7, i * 3.2 - 5.0, 0), Vector3(2, 0.55, 22), OAK)
		_lamp(Vector3(side * 17.7, 2.5, 10), 9)
	door(EXIT)
	block(BOARDING, Vector3(1.5, 0.05, 3), GOLD)
	ring(LANDING + Vector3.UP * 2.4, 0.85, Vector3.LEFT)
	block(LANDING + Vector3.UP * 4.3, Vector3(0.27, 3.4, 0.27), END)
	_cradle = float_deck(Vector3(-RADIUS, 0, 10), Vector3(4, 0.66, 3.8))
	for side: float in [-1, 1]:
		piece(Vector3(0.2, 2.7, 0.2), IRON, Vector3(0, 1.35, side * 1.75), _cradle)
	piece(Vector3(0.38, 0.22, 3.7), GOLD, Vector3(0, 2.7, 0), _cradle)
	piece(Vector3.ONE * 0.49, GLOW, Vector3(0, 2.45, 0), _cradle)
	_arm = piece(Vector3(0.3, 0.3, 8), IRON, Vector3(-RADIUS, 2.7, 6), self)
	# The axle and the cradle's suspension pin turn about the same centre.
	wheel.position.y = 2.7
	lamp(Vector3(0, 11, 9), COLD, 19, 5)


func arrived() -> void:
	equip()


func tick(delta: float) -> void:
	if rescue(-3.5):
		_released = false
		_travel = 0.0
		_turn()
		return
	if not _released:
		if claw.can_fire() and use(BOARDING, "Hook the wheel cradle", 3.0):
			fire(_cradle.position + Vector3.UP * 2.45, _cradle.position)
		if player.is_on_floor() and use(_cradle.position, "Release the wheel brake", 2.7):
			_released = true
	elif _travel < PI:
		_travel = minf(_travel + delta * 0.44, PI)
		_turn()
	elif claw.can_fire() and use(_cradle.position, "Hook the far landing", 2.75):
		fire(LANDING + Vector3.UP * 2.4, LANDING)
	if use(EXIT, "Enter the flooded vault"):
		go(10)


func _turn() -> void:
	_rotor.rotation.z = -_travel
	var foot: Vector3 = Vector3(-cos(_travel) * RADIUS, sin(_travel) * RADIUS, 10)
	_cradle.position = foot
	_arm.position = foot + Vector3(0, 2.7, -4)
