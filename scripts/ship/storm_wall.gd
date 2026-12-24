@tool
class_name StormWall
extends MeshInstance3D
## The spyglass's violet storm, stood in a ring round the ship. As she escapes,
## [member clearing] draws it off and leaves a bank of it standing astern. Now and
## then lightning goes off inside it.

## Lightning has gone off inside it.
signal struck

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
@export var thickness: float = 0.019:
	set(value):
		thickness = value
		if is_node_ready():
			_stand()
## How far off fog is drawn as real fog, lost in it and clear of it, in metres. Less is
## finer close to.
@export var lost_length: float = 100.0
@export var free_length: float = 100.0
## How much of the storm the fog in front of it hides while she's lost, 0 to 1.
@export_range(0.0, 1.0) var veiled: float = 0.0

## Rooms the fog only seeps into (two at most, in the world), and how much of it does.
@export var rooms: Array[AABB] = []
@export_range(0.0, 1.0) var room_share: float = 0.26

const _POCKETS: Array[StringName] = [&"sanctuary", &"sanctuary_b", &"sanctuary_c"]

## No lightning but what's asked for ([method strike_now]).
var holds_off: bool = false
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

## How strongly a lantern's light catches the edge of the clear air round it: 1 as a tired
## one's does, more for a well one, and the edge tears into wisps with it.
var rim_light: float = 1.0:
	set(value):
		rim_light = value
		if murk != null:
			var murky: ShaderMaterial = murk.material as ShaderMaterial
			murky.set_shader_parameter("rim_light", value)
			murky.set_shader_parameter("ragged", 0.14 + 0.09 * maxf(value - 1.0, 0.0))

## The pockets of clear air in it: where, and how many metres. [FogHold] says.
var sanctuaries: PackedVector4Array = PackedVector4Array()

var _seconds: float = 0.0
var _next: float = 3.2
var _age: float = 10.0
var _strike: int = 0
var _asked: bool = false


func _ready() -> void:
	if murk != null and not rooms.is_empty():
		var from: PackedVector3Array = PackedVector3Array()
		var to: PackedVector3Array = PackedVector3Array()
		for room: AABB in rooms:
			from.append(room.position)
			to.append(room.end)
		from.resize(2)
		to.resize(2)
		var murky: ShaderMaterial = murk.material as ShaderMaterial
		murky.set_shader_parameter("room_from", from)
		murky.set_shader_parameter("room_to", to)
		murky.set_shader_parameter("room_share", room_share)
	_stand()


func _process(delta: float) -> void:
	# The rhythm of the storm in the glass (scripts/sea/spyglass_storm.gd): a short
	# rise and a longer afterglow.
	_seconds += delta
	_age += delta
	if holds_off and not _asked:
		_next = maxf(_next, _seconds + 3.0)
	if _seconds >= _next:
		_asked = false
		_strike += 1
		_age = _seconds - _next
		_next += 7.4 - 1.4 * cos(2.2 * _strike)
		struck.emit()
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
		for i: int in _POCKETS.size():
			murky.set_shader_parameter(_POCKETS[i],
					sanctuaries[i] if i < sanctuaries.size() else Vector4.ZERO)
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			murky.set_shader_parameter("eye", camera.global_position)


## Lightning now, in place of the next flash the storm had coming.
func strike_now() -> void:
	_next = _seconds
	_asked = true


func _stand() -> void:
	var off: float = pow(draws_off, clearing)
	scale = Vector3(near, height, near) * off
	_paint().set_shader_parameter("clearing", clearing)
	_paint().set_shader_parameter("veiled", veiled * (1.0 - smoothstep(0.0, 0.35, clearing)))
	if air != null:
		_paint().set_shader_parameter("veil", air.environment.fog_light_color)
	if murk != null:
		# Real fog costs, so it's put away once there's none left to see.
		murk.visible = clearing < 0.99
		(murk.material as ShaderMaterial).set_shader_parameter("density", thickness * pow(1.0 - clearing, 1.6))
		air.environment.volumetric_fog_enabled = murk.visible
		air.environment.volumetric_fog_length = lerpf(lost_length, free_length, clearing)


func _paint() -> ShaderMaterial:
	return material_override as ShaderMaterial
