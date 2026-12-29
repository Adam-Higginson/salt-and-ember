class_name ReefLook
extends Resource
## What the light does under the water at one hour and in one weather (#1143). The land's own
## light comes from the evening steps the game already has; this is the reef's share.

@export var label: String = ""

@export_group("The island's light")
## The evening step it goes with (0 sunset to 4 dusk), and how far into the night.
@export_range(0, 4) var evening: int = 0
@export_range(0.0, 1.0, 0.05) var night: float = 0.0
@export_range(0.0, 1.0, 0.05) var rain: float = 0.0
## A light of its own for the land in place of the evening's: midday, which the story never has.
@export var land: EveningLook
## How much taller or lower the waves run than the island's own.
@export_range(0.0, 2.5, 0.05) var swell: float = 1.0

@export_group("The water")
## How much of red, green and blue a metre of water takes.
@export var soak: Vector3 = Vector3(0.2, 0.052, 0.036)
## The haze: how much a metre of water scatters back.
@export_range(0.0, 0.2, 0.001) var murk: float = 0.03
## The colour the water glows with where the day is in it.
@export var water_glow: Color = Color(0.1, 0.52, 0.58)
@export_range(0.0, 3.0, 0.01) var daylight: float = 1.0
@export var sunlight: Color = Color(1.0, 0.86, 0.6)
## Towards the sun in the air. The water bends it.
@export var sun_towards: Vector3 = Vector3(-0.37, 0.25, -0.9)
## How bright the bed looks: less at midday, when the sand would glare.
@export_range(0.3, 2.5, 0.05) var bed_light: float = 1.35
## How deep the water is before the bed is lit through it: small brings the net of light and
## the water's colour right up to a shallow beach.
@export_range(0.05, 1.0, 0.05) var lit_from: float = 0.7
## The spray was painted for the evening: off for sunset, and any other hour finds its own colours.
@export var spray_own_colours: bool = true
## How finely the shade under the rocks is worked out, 0 for no shade: a matter of speed.
@export_range(0, 8) var shade_steps: int = 5
## How much of that is seen from the air: at midday the shallows would dazzle.
@export_range(0.2, 1.5, 0.05) var from_air: float = 1.0
@export_range(0.0, 3.0, 0.05) var caustics: float = 1.0
@export_range(0.0, 3.0, 0.05) var shafts: float = 1.0
@export_range(0, 32) var shaft_steps: int = 12
@export var sky_glow: Color = Color(0.7, 0.6, 0.7)
## How much further your eyes open in the deep.
@export_range(0.0, 4.0, 0.05) var eyes_open: float = 0.7
## How much of the reef shows from the air.
@export_range(0.0, 1.0, 0.05) var reef_shows: float = 1.0
## How much of the sun's path and its glints lies on the water.
@export_range(0.0, 1.0, 0.01) var glitter: float = 1.0
## How much of the lamps' streaks lies on the water: none by day.
@export_range(0.0, 1.0, 0.05) var lamp_streaks: float = 1.0


## This look on its way to [param other], [param share] of the way there. What can't be halfway
## (the land's own light, the quality settings) is the other's from the start.
func towards(other: ReefLook, share: float) -> ReefLook:
	var made: ReefLook = other.duplicate() as ReefLook
	for named: StringName in [&"swell", &"soak", &"murk", &"water_glow", &"daylight", &"sunlight",
			&"bed_light", &"from_air", &"caustics", &"shafts", &"sky_glow", &"eyes_open",
			&"reef_shows", &"lamp_streaks"]:
		made.set(named, lerp(get(named), other.get(named), share))
	return made
