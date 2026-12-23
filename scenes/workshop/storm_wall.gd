@tool
class_name StormWall
extends MeshInstance3D
## The spyglass's violet storm, stood in a ring round the ship. As she escapes,
## [member clearing] draws it off and leaves a bank of it standing astern. Now and
## then lightning goes off inside it. For the workshop only.

## How far off it stands, and how tall it is, in metres.
@export var near: float = 105.0
@export var height: float = 210.0
## How many times further it has drawn off once she's clear.
@export var draws_off: float = 5.0
## The banks of fog going by, which light up with it.
@export var fog: ShaderMaterial = null
@export_group("The graveyard's fog")
## The fog of the Grave of the Lanterns, thick and glowing, close about the ship.
@export var murk: FogVolume = null
@export var air: WorldEnvironment = null
## How thick it is while she's lost.
@export var thickness: float = 0.019

## How far the storm has drawn off, 0 to 1.
var clearing: float = 0.0:
	set(value):
		clearing = value
		_stand()
## How strongly the great lantern lights it, 0 to 1.
var lantern: float = 0.0:
	set(value):
		lantern = value
		_paint().set_shader_parameter("lantern", value)

## The clear air round the great lantern: where, and how many metres of it.
var sanctuary: Vector4 = Vector4.ZERO

var _seconds: float = 0.0
var _next: float = 3.2
var _age: float = 10.0
var _strike: int = 0


func _ready() -> void:
	_stand()


func _process(delta: float) -> void:
	# The rhythm of the storm in the glass (scripts/sea/spyglass_storm.gd): a short
	# rise and a longer afterglow.
	_seconds += delta
	_age += delta
	if _seconds >= _next:
		_strike += 1
		_age = _seconds - _next
		_next += 7.4 - 1.4 * cos(2.2 * _strike)
	var flash: float = smoothstep(0.0, 0.13, _age) * exp(-3.6 * maxf(0.0, _age - 0.13))
	var paint: ShaderMaterial = _paint()
	paint.set_shader_parameter("seconds", _seconds)
	paint.set_shader_parameter("strike", float(_strike))
	paint.set_shader_parameter("flash", flash)
	if fog != null:
		fog.set_shader_parameter("flash", flash * (1.0 - clearing))
	if murk != null and murk.visible:
		var murky: ShaderMaterial = murk.material as ShaderMaterial
		murky.set_shader_parameter("flash", flash)
		murky.set_shader_parameter("sanctuary", sanctuary)
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			murky.set_shader_parameter("eye", camera.global_position)


func _stand() -> void:
	var off: float = pow(draws_off, clearing)
	scale = Vector3(near, height, near) * off
	_paint().set_shader_parameter("clearing", clearing)
	if murk != null:
		# Real fog costs, so it's put away once there's none left to see.
		murk.visible = clearing < 0.99
		(murk.material as ShaderMaterial).set_shader_parameter("density", thickness * pow(1.0 - clearing, 1.6))
		air.environment.volumetric_fog_enabled = murk.visible


func _paint() -> ShaderMaterial:
	return material_override as ShaderMaterial
