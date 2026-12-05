class_name TimeOfDay
extends Node
## Night or dawn at sea, and everything in between, from one number:
## [member dawn], 0 for the storm at night and 1 for a misty grey-rose
## morning. It blends the sky (its colours, cloud and moon), the world's
## ambient light, fog and exposure, the moonlight (which becomes a low warm
## sun) and how hard it rains. Sleeping in your bunk moves it on ([Bedside]).
##
## A second number, [member clear], carries the morning on to a clear bright
## day (#197): a blue sky with thin cloud, a warm sun, the fog drawn back, no
## rain, and the sea turning from slate to turquoise. The voyage montage turns
## it ([code]@clear[/code]); nothing else does yet, and it isn't saved.

## Emitted when [member dawn] changes.
signal changed(dawn: float)
## Emitted when a new day begins (you've slept through to morning).
signal day_began(day: int)

## 0 night, 1 dawn.
@export_range(0.0, 1.0) var dawn: float = 0.0:
	set(value):
		var was_morning: bool = dawn >= 0.5
		dawn = clampf(value, 0.0, 1.0)
		if dawn >= 0.5 and not was_morning:
			day += 1
			day_began.emit(day)
		if is_node_ready():
			_apply()
		changed.emit(dawn)

## How far the morning has cleared into a bright day: 0 as [member dawn]
## has it, 1 clear blue sky and a turquoise sea.
@export_range(0.0, 1.0) var clear: float = 0.0:
	set(value):
		clear = clampf(value, 0.0, 1.0)
		if is_node_ready():
			_apply()

## The world's environment and sky.
@export var world: WorldEnvironment
## The moon (at dawn, the sun).
@export var moon: DirectionalLight3D
## The weather, whose rain eases at dawn.
@export var weather: Weather

## How hard it rains at night, and at dawn.
@export var night_rain: float = 0.8
@export var dawn_rain: float = 0.15

## Which day at sea it is, from 1. Moves on each time night turns to morning.
var day: int = 1

## The colour grade's curve, and its own colours, kept to blend back to.
var _grade_curve: Gradient = null
var _grade_colours: PackedColorArray = PackedColorArray()


func _ready() -> void:
	add_to_group(&"time_of_day")
	_apply()


## Whether it's (nearer) morning than night.
func is_morning() -> bool:
	return dawn >= 0.5


# The night's colour grade eases off as the day clears (see [SeaLight]).
func _grade(env: Environment) -> void:
	var texture: GradientTexture1D = env.adjustment_color_correction as GradientTexture1D
	if texture == null or texture.gradient == null:
		return
	if _grade_curve != texture.gradient:
		_grade_curve = texture.gradient
		_grade_colours = _grade_curve.colors.duplicate()
	_grade_curve.colors = SeaLight.grade_colours(_grade_curve.offsets, _grade_colours, clear)


func _apply() -> void:
	var values: Dictionary[String, Variant] = SeaLight.values(dawn, clear, night_rain, dawn_rain)
	if is_instance_valid(world) and world.environment != null:
		var env: Environment = world.environment
		for key: String in values:
			if key.begins_with("env:"):
				env.set(key.trim_prefix("env:"), values[key])
		_grade(env)
		var sky: ShaderMaterial = env.sky.sky_material as ShaderMaterial if env.sky != null else null
		if sky != null:
			for key: String in values:
				if key.begins_with("sky:"):
					sky.set_shader_parameter(key.trim_prefix("sky:"), values[key])
	if is_instance_valid(moon):
		moon.light_color = values["moon:light_color"]
		moon.light_energy = values["moon:light_energy"]
	if is_instance_valid(weather):
		weather.intensity = values["weather:intensity"]
	var sea: Sea = get_tree().get_first_node_in_group(&"sea") as Sea if is_inside_tree() else null
	if sea != null and sea.material_override is ShaderMaterial:
		var water: ShaderMaterial = sea.material_override as ShaderMaterial
		for key: String in values:
			if key.begins_with("water:"):
				water.set_shader_parameter(key.trim_prefix("water:"), values[key])
