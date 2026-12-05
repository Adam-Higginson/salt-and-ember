@tool
class_name SeaLight
extends RefCounted
## The light at sea as numbers: what [TimeOfDay] shows at a given [code]dawn[/code]
## and [code]clear[/code]. Pure, and [code]@tool[/code], so the editor
## workspace can preview a time of day with the same sums the game uses.
##
## Values are keyed "<part>:<property>", like an [EveningLook]: [code]env[/code]
## (the Environment), [code]sky[/code] and [code]water[/code] (shader
## parameters), [code]moon[/code] (the DirectionalLight3D) and
## [code]weather[/code].

## Sky shader colours at night, at dawn, and on a clear day.
const SKY: Dictionary[String, Array] = {
	"top_color": [Color(0.02, 0.028, 0.042), Color(0.3, 0.34, 0.42), Color(0.1, 0.34, 0.8)],
	"horizon_color": [Color(0.09, 0.105, 0.125), Color(0.82, 0.62, 0.55),
			Color(0.56, 0.76, 0.92)],
	"below_color": [Color(0.01, 0.014, 0.02), Color(0.14, 0.16, 0.19), Color(0.12, 0.26, 0.34)],
	"cloud_color": [Color(0.06, 0.07, 0.085), Color(0.46, 0.47, 0.52), Color(0.96, 0.96, 0.98)],
	"lining_color": [Color(0.55, 0.62, 0.75), Color(1.0, 0.8, 0.66), Color(1.0, 0.96, 0.88)],
	"moon_color": [Color(0.86, 0.9, 1.0), Color(1.0, 0.86, 0.7), Color(1.0, 0.95, 0.84)],
}
## Sky shader numbers at night, at dawn, and on a clear day.
const SKY_NUMBERS: Dictionary[String, Vector3] = {
	"moon_energy": Vector3(4.0, 2.0, 3.0),
	"cloud_cover": Vector3(0.62, 0.5, 0.2),
}
## The water's colours at night (as at dawn: the sky's reflection does the
## changing) and on a clear day.
const WATER: Dictionary[String, Array] = {
	"deep_color": [Color(0.025, 0.06, 0.075), Color(0.02, 0.24, 0.32)],
	"crest_color": [Color(0.07, 0.22, 0.23), Color(0.1, 0.66, 0.64)],
}


## [param night] blended towards [param day] by [param t].
static func blend_colour(night: Color, day: Color, t: float) -> Color:
	return night.lerp(day, clampf(t, 0.0, 1.0))


## The colour of something that's [param night] at night, [param dawn_to] at
## dawn and [param clear_to] on a clear day, now.
static func colour_of(night: Color, dawn_to: Color, clear_to: Color, dawn: float,
		clear: float) -> Color:
	return blend_colour(blend_colour(night, dawn_to, dawn), clear_to, clear)


## The number of something that's [param night] at night, [param dawn_to] at
## dawn and [param clear_to] on a clear day, now.
static func number_of(night: float, dawn_to: float, clear_to: float, dawn: float,
		clear: float) -> float:
	return lerpf(lerpf(night, dawn_to, dawn), clear_to, clear)


## Everything the time of day sets, for [param dawn] and [param clear] (each 0
## to 1) with [param night_rain] and [param dawn_rain] as the rain at each end.
## The colour grade is separate: see [method grade_colours].
static func values(dawn: float, clear: float, night_rain: float, dawn_rain: float) \
		-> Dictionary[String, Variant]:
	var found: Dictionary[String, Variant] = {
		"env:ambient_light_energy": number_of(0.5, 1.1, 1.35, dawn, clear),
		"env:tonemap_exposure": number_of(1.25, 1.0, 1.0, dawn, clear),
		"env:fog_light_color": colour_of(Color(0.13, 0.155, 0.18), Color(0.56, 0.56, 0.6),
				Color(0.5, 0.7, 0.86), dawn, clear),
		# Close round the ship at night and in the misty dawn, so the sea never
		# shows an edge (#207); far off once it clears.
		"env:fog_depth_end": number_of(28.0, 55.0, 220.0, dawn, clear),
		"env:volumetric_fog_albedo": colour_of(Color(0.55, 0.6, 0.65), Color(0.85, 0.82, 0.8),
				Color(0.92, 0.95, 0.97), dawn, clear),
		# Clear air: thinner fog, and none of it over the sky.
		"env:fog_density": number_of(1.0, 1.0, 0.3, dawn, clear),
		"env:fog_sky_affect": number_of(1.0, 0.85, 0.05, dawn, clear),
		"env:volumetric_fog_density": number_of(0.045, 0.035, 0.006, dawn, clear),
		"moon:light_color": colour_of(Color(0.55, 0.65, 0.85), Color(1.0, 0.78, 0.6),
				Color(1.0, 0.94, 0.84), dawn, clear),
		"moon:light_energy": number_of(0.6, 1.3, 1.9, dawn, clear),
		"weather:intensity": number_of(night_rain, dawn_rain, 0.0, dawn, clear),
		# The sea glows a little by itself at night so the swell reads in the
		# dark; by day it doesn't need to, and it mirrors a paler sky. On a
		# clear day it turns turquoise.
		"water:night_glow": number_of(0.6, 0.12, 0.05, dawn, clear),
		"water:sky_reflection": colour_of(Color(0.2, 0.24, 0.28), Color(0.62, 0.58, 0.58),
				Color(0.34, 0.58, 0.76), dawn, clear),
	}
	for key: String in SKY:
		var three: Array = SKY[key]
		var at_night: Color = three[0]
		var at_dawn: Color = three[1]
		var when_clear: Color = three[2]
		found["sky:" + key] = colour_of(at_night, at_dawn, when_clear, dawn, clear)
	for key: String in SKY_NUMBERS:
		var numbers: Vector3 = SKY_NUMBERS[key]
		found["sky:" + key] = number_of(numbers.x, numbers.y, numbers.z, dawn, clear)
	for key: String in WATER:
		var pair: Array = WATER[key]
		var usual: Color = pair[0]
		var turquoise: Color = pair[1]
		found["water:" + key] = blend_colour(usual, turquoise, clear)
	return found


## The night's colour grade (a curve per colour channel that cools and greys
## the picture) eases off to no grade at all as the day clears: a grey at each
## of its points is a curve that changes nothing. [param offsets] and
## [param colours] are the curve's own, at night.
static func grade_colours(offsets: PackedFloat32Array, colours: PackedColorArray,
		clear: float) -> PackedColorArray:
	var found: PackedColorArray = PackedColorArray()
	for i: int in colours.size():
		var level: float = offsets[i]
		found.append(blend_colour(colours[i], Color(level, level, level), clear))
	return found
