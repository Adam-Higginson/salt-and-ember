class_name ClawWheel
extends Node
## Lets a claw spin a wheel: it catches the top of the rim and round it goes towards you,
## and then it runs down again. Hauled, the claw slips from one bucket to the next. It's
## on top of whatever turns the wheel already.

## With less leverage than this left, the claw slips to the top again.
const SLIPS: float = 0.45

## How much spin a yank gives, and hauling each second, in radians a second, at the best
## angle; the most it can have; and the share it keeps after a second.
@export var yank: float = 2.0
@export var haul: float = 3.0
@export var most: float = 6.0
@export_range(0.0, 1.0, 0.05) var keeps: float = 0.7

## How fast it's going round from being pulled, in radians a second.
var spin: float = 0.0

var _wheel: Node3D = null
var _axle: Vector3 = Vector3.RIGHT
var _pull: ClawPull = null


## On [param wheel], which turns about [param axle] (its own axis) and is [param radius]
## metres from the middle to the rim.
static func on(wheel: Node3D, axle: Vector3, radius: float) -> ClawWheel:
	var turning: ClawWheel = ClawWheel.new()
	turning._wheel = wheel
	turning._axle = axle.normalized()
	wheel.add_child(turning)
	turning._pull = ClawPull.on(wheel, radius)
	turning._pull.on_top = true
	turning._pull.yanked.connect(func(hand: Vector3) -> void: turning._turn(hand, turning.yank))
	turning._pull.hauled.connect(func(hand: Vector3, delta: float) -> void:
		turning._turn(hand, turning.haul * delta))
	return turning


func _physics_process(delta: float) -> void:
	spin *= pow(keeps, delta)
	if absf(spin) < 0.02:
		spin = 0.0
	_wheel.rotate_object_local(_axle, spin * delta)


# Pulled along the rim it spins. Pulled straight out from the middle it goes nowhere, so
# by then the claw has let that bucket go and has the next.
func _turn(hand: Vector3, by: float) -> void:
	var fresh: float = _leverage(_pull.spot(hand), hand)
	var turning: float = _leverage(_pull.bitten(), hand)
	if turning * fresh < 0.0 or absf(turning) < SLIPS:
		_pull.bite(_pull.spot(hand))
		turning = fresh
	spin = clampf(spin + turning * by, -most, most)


# How well a pull at [param at] turns it, from -1 to 1 by which way round.
func _leverage(at: Vector3, hand: Vector3) -> float:
	var axle: Vector3 = (_wheel.global_basis * _axle).normalized()
	var arm: Vector3 = _wheel.global_position.direction_to(at)
	return arm.cross(at.direction_to(hand)).dot(axle)
