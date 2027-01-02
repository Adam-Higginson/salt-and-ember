class_name LooseEnd
extends Node3D
## The end of something light enough to pull out with the chain launchers, a wedged plank or
## a pin: hook it, brace, and it comes away towards you. Put it where the hook should bite,
## as a child of what it's the end of.

## The hook has it, and is hauling.
signal tugged
## It came away, towards somebody standing [param towards] there in the world.
signal pulled(towards: Vector3)

const GROUP: StringName = &"loose_ends"

## How long it holds out.
@export_range(0.1, 3.0, 0.05) var holds: float = 0.7
## How much further off the middle of the view it can still be hooked, in degrees.
@export_range(0.0, 8.0, 0.5) var help: float = 0.0


## Whether there is anything there to pull.
func set_ready(ready_now: bool) -> void:
	if ready_now:
		add_to_group(GROUP)
	elif is_in_group(GROUP):
		remove_from_group(GROUP)


func is_loose() -> bool:
	return is_in_group(GROUP) and is_visible_in_tree()


## Comes away towards [param towards]. It can only do that once.
func give_way(towards: Vector3) -> void:
	set_ready(false)
	pulled.emit(towards)
