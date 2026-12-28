class_name TugCatch
extends Node3D
## Something the chain has to fight in ([FishTug]): the big mackerel ([BigFish]), or a
## crab swimming off with Tom's pot ([RunawayPot]). This is what the fight needs to know
## about it. It moves itself until it's hooked, and the fight moves it after that.

## Everything the hook can fight is in this, which is how [HookAim] finds it.
const GROUP: StringName = &"tug_catch"

## How fast it can turn as it swims, in radians a second.
const TURN: float = 9.0

## What you get for landing it, if it goes in your hands.
@export var item: Item


## What the prompt calls it: "Hook the fish".
func called() -> String:
	return "the fish"


## Good yanks to land it.
func yanks() -> int:
	return FishFight.PULLS


## Whether a yank at the wrong moment only lets out some chain, instead of losing it.
func is_forgiving() -> bool:
	return false


## Whether it can be hooked with a full toolbar. What's landed then lies at your feet.
func needs_room() -> bool:
	return true


func can_be_hooked() -> bool:
	return false


## How much further off the middle of the view it can still be hooked, in degrees.
func aim_help() -> float:
	return 0.0


## Somebody fired and hit nothing.
func missed() -> void:
	pass


## Where you aim to hook it.
func sighted() -> Vector3:
	return global_position


## Where the hook takes it.
func mouth() -> Vector3:
	return global_position


func hook() -> void:
	pass


## The hook slipped, or whoever had it let go.
func get_away() -> void:
	pass


func land() -> void:
	pass


## Puts it at [param _at], heading [param _way], rolled over by [param _roll] radians.
func lie(_at: Vector3, _way: Vector3, _roll: float) -> void:
	pass


## Which way it faces after [param delta] seconds of turning towards [param way].
func turned(way: Vector3, delta: float) -> Vector3:
	var nose: Vector3 = (-global_basis.z).slide(Vector3.UP)
	if nose.length() < 0.05 or way.slide(Vector3.UP).is_zero_approx():
		return way
	var most: float = TURN * delta
	return nose.normalized().rotated(Vector3.UP, clampf(
			nose.signed_angle_to(way.slide(Vector3.UP), Vector3.UP), -most, most))


## The way out to open water, so it never runs up a beach. Zero if any way will do.
func way_out() -> Vector3:
	return Vector3.ZERO


## The nearest place to [param at] it can swim.
func keep_in(at: Vector3) -> Vector3:
	return at


## How high the water is at [param _at].
func surface_at(_at: Vector3) -> float:
	return 0.0
