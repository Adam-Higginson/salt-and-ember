class_name ClawPull
extends Node3D
## Something a claw can pull, from the ground or in the air: a quick press is one good
## yank, and holding the button hauls for as long as you hold it. Put one on the moving
## part of a thing, set [member size], and do something about [signal yanked] and
## [signal hauled]. [Clawshot] does the rest.

## Yanked once, towards [param hand].
signal yanked(hand: Vector3)
## Hauled for [param delta] seconds, towards [param hand].
signal hauled(hand: Vector3, delta: float)

const GROUP: StringName = &"claw_pulls"

## How far out from its middle the claw bites, in metres. It's also how big it is to aim at.
@export_range(0.05, 3.0, 0.05) var size: float = 0.35
## Nearer to you than this it isn't hauled any further, in metres.
@export_range(0.5, 5.0, 0.1) var near: float = 1.8

## How much further off the middle of the view it still counts, in degrees: for something
## small with other things to hook all round it.
var help: float = 0.0
## Whether the claw goes for the top of it, rather than the side facing you.
var on_top: bool = false

# Where it has been bitten, in its own space.
var _bite: Vector3 = Vector3.ZERO


## One on [param part], [param how_big] metres from its middle to its outside.
static func on(part: Node3D, how_big: float) -> ClawPull:
	var pull: ClawPull = ClawPull.new()
	pull.size = how_big
	part.add_child(pull)
	return pull


func _ready() -> void:
	add_to_group(GROUP)


## Where a claw from [param hand] would bite.
func spot(hand: Vector3) -> Vector3:
	var way: Vector3 = global_position.direction_to(hand)
	if on_top:
		way = (Vector3.UP + way.slide(Vector3.UP).normalized() * 0.4).normalized()
	return global_position + way * minf(size, global_position.distance_to(hand))


func bite(at: Vector3) -> void:
	_bite = global_transform.affine_inverse() * at


## Where the claw is now, wherever the thing has got to.
func bitten() -> Vector3:
	return global_transform * _bite


## What firing at it from [param hand] would do.
func caught(hand: Vector3) -> Catch:
	var found: Catch = Catch.new()
	found.pull = self
	found.point = spot(hand)
	found.goal = found.point
	found.out = (hand - found.point).slide(Vector3.UP).normalized()
	return found


## A claw in something that comes to you, or gives, rather than taking you to it.
class Catch extends HookCatch:
	var pull: ClawPull = null
