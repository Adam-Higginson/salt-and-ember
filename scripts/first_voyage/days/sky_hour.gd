class_name SkyHour
extends Resource
## The light at one time of day, above the water and under it. [VoyageSky] blends each into
## the next all the way round the clock.

## When it looks like this, in minutes since midnight.
@export_range(0, 1439) var minute: int = 0
## The island's light. Empty [member EveningLook.values] mean dusk as the scene is built.
@export var land: EveningLook
## The reef's.
@export var water: ReefLook
## How far it is into the dark: far ships fade and the horizon's banks go down with it.
@export_range(0.0, 1.0) var dark: float = 0.0
## The next light comes from somewhere else in the sky (sunset to moonrise, moonset to
## sunrise): the turn is made at once, here, where nothing shows which way it points.
@export var turns_after: bool = false
