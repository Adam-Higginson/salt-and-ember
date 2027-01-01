class_name ShoreSound
extends Node3D
## The warm side of the home island: gentle waves all along its shore, and a sound of its own for
## each part of it. The places are [AmbienceZone]s in [code]warm_shore_sound.tscn[/code]: move
## and tune them there. This only knows which of their sounds belong to the daylight.

## Loops that fade out as it gets dark, such as the cicadas.
@export var day_loops: Array[ZoneLoop] = []
## Calls that thin out and stop as it gets dark, such as the birds. [DayLife] sees to them.
@export var day_shots: Array[BedShot] = []


## How much of the day is left, 1 to 0.
func show_daylight(left: float) -> void:
	for loop: ZoneLoop in day_loops:
		loop.gain = left
