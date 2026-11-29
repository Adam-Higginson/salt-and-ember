class_name LightningSpot
extends SpotLight3D
## A lightning flash aimed at one thing: a cold, hard light that comes and
## goes with [Lightning]'s flashes, like [LightningLight], but from one spot.
## Put it close to a surface and aim it across it, and the flash rakes it:
## every carved letter or plank edge throws a hard shadow. Off between
## flashes, so it costs nothing in the dark.
##
## The ship finding you (#231) has one beside her stern, so the flash that
## shows her carved name lights it up hard from one side.

## How bright it is at the brightest moment of a flash.
@export var peak_energy: float = 30.0


func _ready() -> void:
	add_to_group(Lightning.LIT_GROUP)
	set_lightning(0.0)


## How bright the flash is now: 0 dark, 1 the brightest moment.
func set_lightning(brightness: float) -> void:
	light_energy = clampf(brightness, 0.0, 1.0) * peak_energy
	visible = brightness > 0.001
