extends Node3D
## Something to do with your hands that takes over the picture for a while (#1239): milking,
## or cooking at the inn's fire. The island offers it, shows what it says, gives it every
## button until it is done, and holds the clock.

signal picked_up(item: StringName)
## Something was settled that a voyage put away now should remember.
signal worth_keeping

var is_busy: bool = false


## What Interact would do here, or "".
func prompt() -> String:
	return ""


## How far they are from the spot it is done on, in metres. A chair beside it gives way when
## the spot is nearer.
func away() -> float:
	return INF


func use() -> void:
	pass


## What the corner says while it is going on.
func busy_prompt() -> String:
	return ""


## A button, while it is going on.
func take(_event: InputEvent) -> void:
	pass
