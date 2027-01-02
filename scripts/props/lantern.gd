class_name Lantern
extends Swinging
## A ship's lantern hanging from its hook: an iron frame and cap around
## clear glass with a flame burning inside (lantern_flame.gdshader, #199),
## and a warm light. It swings like any [Swinging] thing. One scene
## (lantern.tscn) is used for every lantern aboard; each sets how bright and
## how far its light reaches, and flickers its own way.

## The group every lantern is in, so a scene in daylight can put them all
## out (see [Island]).
const GROUP: StringName = &"lanterns"

## Whether it's burning: its light on and its flame showing.
@export var lit: bool = true:
	set(value):
		lit = value
		_level = 1.0 if value else 0.0
		if is_node_ready():
			_show_flame()
## How bright the lantern's light is.
@export var light_energy: float = 1.4
## How far its light reaches, in metres.
@export var light_range: float = 7.0
## Its light's colour: a warm flame. The home island's lamp posts burn deeper
## orange than the dusk sun, so they read as lamps (#270).
@export var light_colour: Color = Color(1.0, 0.76, 0.46)
## Whether its light casts shadows. Shadows from point lights are costly, so
## only the lanterns that light the important things cast them.
@export var casts_shadows: bool = true
## Holds the light still while the lantern swings. A light that moves redraws its
## shadow every frame; one that stays put only does when something near it moves.
@export var still_light: bool = false:
	set(value):
		if value == still_light:
			return
		still_light = value
		if is_node_ready():
			_hold_light()
## How much the flame makes the light waver, as a fraction of its brightness:
## a little, so the light breathes without flashing.
@export_range(0.0, 0.5) var flicker: float = 0.08

## How much of its glow is on while it's lit, 0 to 1 (see [method set_glow]).
var _level: float = 1.0

@onready var _light: Flicker = $Light
@onready var _light_hung: Transform3D = _light.transform
@onready var _glass: GeometryInstance3D = $Glass


func _ready() -> void:
	super()
	add_to_group(GROUP)
	# Every lantern, the ones at your hip and in your hand too: "any lamp" means it.
	add_to_group(Flames.GROUP)
	# Every lantern shares one glass material; each gets its own flicker.
	_glass.set_instance_shader_parameter(&"own_seed",
			Seeding.new_rng(self, &"lantern").randf() * 10.0)
	_light.base_energy = light_energy
	_light.amount = flicker
	_light.speed = 2.5
	_light.light_energy = _light.energy_at(0.0)
	_light.omni_range = light_range
	# Its light is inside its own scene, so the group is put on the lantern.
	if is_in_group(PictureDetail.KEEPS_SHADOW_GROUP):
		_light.add_to_group(PictureDetail.KEEPS_SHADOW_GROUP)
	PictureDetail.make_lamp(_light, casts_shadows)
	_light.light_color = light_colour
	_hold_light()
	_show_flame()


## Lights the lantern or puts it out.
func set_lit(burning: bool) -> void:
	lit = burning


## Brings the lantern up or down to [param level], 0 (out) to 1 (burning
## fully): a ship's lights coming on one after another fade up through this.
func set_glow(level: float) -> void:
	lit = level > 0.0
	_level = clampf(level, 0.0, 1.0) if lit else 0.0
	if is_node_ready():
		_show_flame()


## Turns down the light it throws, to [param part] of its own, leaving the flame as it is:
## for a hand or a face right up against it.
func shade(part: float) -> void:
	_light.base_energy = light_energy * part


## How much the flame behind the glass is burning: 1 lit, 0 out (the glass
## still shows, with an empty lantern and a dark wick behind it).
func flame_burning() -> float:
	var burning: float = _glass.get_instance_shader_parameter(&"burning")
	return burning


func across() -> float:
	return 2.0 * light_range if lit else super()


func _show_flame() -> void:
	# Before it's shown, so that it never comes on at the brightness it went out at.
	_light.level = _level
	_light.visible = lit
	_glass.set_instance_shader_parameter(&"burning", _level)


# A still light stays where the lantern hangs now; otherwise it goes with the lantern.
func _hold_light() -> void:
	_light.top_level = false
	_light.transform = _light_hung
	_light.top_level = still_light
