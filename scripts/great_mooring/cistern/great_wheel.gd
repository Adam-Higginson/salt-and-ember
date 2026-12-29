extends "res://scripts/great_mooring/cistern/chamber.gd"
## A level cradle, suspended like a ferris wheel cabin. The ratchet catches
## in two positions so first-time players have time to line up both shots.

const Wheel = preload("res://scenes/prototype/great_mooring/mechanisms/great_waterwheel.tscn")
const BOARDING: Vector3 = Vector3(-16, 0, 10)
const LANDING: Vector3 = Vector3(16, 0, 10)
const EXIT: Vector3 = Vector3(16, 0, 4)
const WORKSHOP: Vector3 = Vector3(-16, 0, 16)
const BALCONY: Vector3 = Vector3(0, 5.5, 15.7)
const HOIST: Vector3 = Vector3(0, 5.5, 18.4)
const RADIUS: float = 9.0

var _cradle: AnimatableBody3D
var _return_hook: Node3D
var _rotor: Node3D
var _arm: MeshInstance3D
var _travel: float = 0.0
var _released: bool = false


func build() -> void:
	spawn = Vector3(-16, 0.05, 14)
	look = Vector3(0, 2, 4)
	if previous == 2 and done("hoist"):
		spawn = BALCONY + Vector3.UP * 0.05
		look = LANDING
	elif previous == 10:
		spawn = Vector3(16, 0.05, 7)
		look = BALCONY
	vault(24, 23, 18)
	block(Vector3.DOWN * 10.5, Vector3(39, 0.18, 35), DEEP)
	var wheel: Node3D = Wheel.instantiate()
	add_child(wheel)
	_rotor = wheel.get_node("Rotor") as Node3D
	for side: float in [-1, 1]:
		deck(Vector3(16.6 * side, 0, 10.1), 5.8, 13.2, true)
		for i: int in 6:
			block(Vector3(side * 18.7, i * 3.2 - 5.0, 0), Vector3(2, 0.55, 22), OAK)
		_lamp(Vector3(side * 17.7, 2.5, 7.6), 9)
	door(EXIT)
	door(WORKSHOP, PI)
	door(HOIST, PI)
	deck(BALCONY + Vector3.BACK, 11, 5.5, true)
	ring(BALCONY + Vector3.UP * 2.4, 0.88, Vector3.BACK)
	for side: float in [-1, 1]:
		var ledge: Vector3 = BALCONY + Vector3.RIGHT * side * 3.8
		var bank: Vector3 = Vector3(side * 16, 0.025, 13.6)
		block(ledge, Vector3(1.9, 0.08, 1.3), GOLD)
		block(bank, Vector3(1.9, 0.08, 1.3), GOLD)
		block(ledge + Vector3.UP * 5.5, Vector3(0.24, 11, 0.24), END)
		_lamp(ledge + Vector3.UP * 3, 8)
	_return_hook = Node3D.new()
	add_child(_return_hook)
	_return_hook.hide()
	ring(BOARDING + Vector3.UP * 2.4, 0.85, Vector3.RIGHT, _return_hook)
	block(BOARDING, Vector3(1.5, 0.05, 3), GOLD)
	ring(LANDING + Vector3.UP * 2.4, 0.85, Vector3.LEFT)
	block(LANDING + Vector3.UP * 4.3, Vector3(0.27, 3.4, 0.27), END)
	_cradle = float_deck(Vector3(-RADIUS, 0, 10), Vector3(4, 0.66, 3.8))
	for side: float in [-1, 1]:
		piece(Vector3(0.2, 2.7, 0.2), IRON, Vector3(0, 1.35, side * 1.75), _cradle)
	piece(Vector3(0.38, 0.22, 3.7), GOLD, Vector3(0, 2.7, 0), _cradle)
	ring(Vector3(0, 2.45, 0), 0.78, Vector3.RIGHT, _cradle)
	piece(Vector3.ONE * 0.49, GLOW, Vector3(0, 2.45, 0), _cradle)
	_arm = piece(Vector3(0.3, 0.3, 8), IRON, Vector3(-RADIUS, 2.7, 6), self)
	# The axle and the cradle's suspension pin turn about the same centre.
	wheel.position.y = 2.7
	lamp(Vector3(0, 11, 9), COLD, 19, 5)


func arrived() -> void:
	equip()
	if previous == 10:
		_released = true
		_travel = PI
		_turn()


func tick(delta: float) -> void:
	# The return catch is only usable from the gallery. Keep it out of the
	# camera on the way from the workshop to the cradle.
	_return_hook.visible = player.position.z > 13.5 and player.position.y > 5.0
	if rescue(-3.5):
		_released = false
		_travel = 0.0
		_turn()
		return
	if use(WORKSHOP, "Return to the workshop", 1.65):
		go(8)
	if use(HOIST, "Ride the service hoist to Mill Hall"):
		mark("hoist")
		go(2)
	if use(EXIT, "Enter the flooded vault"):
		go(10)
	var pos: Vector3 = player.position
	if pos.y > 5.0 and pos.z > 13.5:
		_from_balcony(pos)
		return
	if absf(pos.x) >= 13.65 and player.is_on_floor():
		var high: Vector3 = BALCONY + Vector3.UP * 2.4
		if pos.x > 0 or done("hoist"):
			var strip: Vector3 = Vector3(signf(pos.x) * 16, 0, 13.6)
			if near(strip, 1.65) or alignment(high) > 0.92:
				if sight(high, "Hook the high gallery"):
					fire(high, BALCONY)
				return
		if pos.x < 0 and not _released:
			var hook: Vector3 = _cradle.position + Vector3.UP * 2.45
			if near(BOARDING, 3.0) or alignment(hook) > 0.83:
				if sight(hook, "Hook the wheel cradle"):
					fire(hook, _cradle.position)
		return
	if not _released:
		if player.is_on_floor() and use(_cradle.position, "Release the wheel brake", 2.7):
			_released = true
	elif _travel < PI:
		_travel = minf(_travel + delta * 0.44, PI)
		_turn()
	elif near(_cradle.position, 2.75):
		var hook: Vector3 = LANDING + Vector3.UP * 2.4
		if sight(hook, "Hook the far landing"):
			fire(hook, LANDING)


func _from_balcony(pos: Vector3) -> void:
	var east: Vector3 = LANDING + Vector3.UP * 2.4
	var west: Vector3 = BOARDING + Vector3.UP * 2.4
	var to_workshop: bool = pos.x < -2.4 or (pos.x < 2.4 and alignment(west) > alignment(east))
	if to_workshop:
		if sight(west, "Hook back to the workshop side"):
			_travel = 0.0
			_released = false
			_turn()
			fire(west, BOARDING)
	elif sight(east, "Hook across to the vault side"):
		fire(east, LANDING)


func _turn() -> void:
	_rotor.rotation.z = -_travel
	var foot: Vector3 = Vector3(-cos(_travel) * RADIUS, sin(_travel) * RADIUS, 10)
	_cradle.position = foot
	_arm.position = foot + Vector3(0, 2.7, -4)
