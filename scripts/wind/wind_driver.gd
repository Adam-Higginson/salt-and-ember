class_name WindDriver
extends Node
## Keeps the world's wind moving (#257): the [code]Wind[/code] autoload. It
## ticks [member WindModel.shared] every frame and hands it to shaders as
## global shader parameters, so a shader reads the same wind as the scripts.
##
## The globals (Project Settings > Shader Globals) are
## [code]wind_direction[/code] (vec2, a unit vector along x and z),
## [code]wind_strength[/code] (float, 1 is the usual breeze),
## [code]wind_gust[/code] (float, 0 to 1) and [code]wind_travel[/code]
## (vec2, how far the wind has carried things, in strength-seconds: multiply by
## a speed in metres per second and add it to a position, so a change of
## strength never jumps what drifts).

const DIRECTION: StringName = &"wind_direction"
const STRENGTH: StringName = &"wind_strength"
const GUST: StringName = &"wind_gust"
const TRAVEL: StringName = &"wind_travel"

var _declared: bool = false


func _ready() -> void:
	# Pushing a global that isn't declared is an error, so check first.
	_declared = ProjectSettings.has_setting("shader_globals/" + String(STRENGTH))


func _process(delta: float) -> void:
	var wind: WindModel = WindModel.shared
	wind.advance(delta)
	if _declared:
		push_globals(wind)


## Sends [param wind] to every shader that reads the globals.
func push_globals(wind: WindModel) -> void:
	RenderingServer.global_shader_parameter_set(DIRECTION, wind.direction())
	RenderingServer.global_shader_parameter_set(STRENGTH, wind.strength)
	RenderingServer.global_shader_parameter_set(GUST, wind.gust())
	RenderingServer.global_shader_parameter_set(TRAVEL, wind.travel)
