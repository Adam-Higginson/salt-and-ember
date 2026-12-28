@tool
extends Node3D
## How the Needle & Net looks by the hour: its models' paint, the fire, the lamps on the tables
## and what light gets out over the quay. The fire is always in. The lamps go with everybody
## else's ([VoyageSky]).

const PaintedProp = preload("res://scripts/art/painted_prop.gd")
const GLASS: Shader = preload("res://shaders/inn_glass.gdshader")
## The fire by day, when the sun does most of the work, against the evening's.
const FIRE_BY_DAY: float = 0.55
## The light in the rooms that comes from nowhere in particular, by day and by night.
const DAY: Color = Color(0.86, 0.8, 0.78)
const NIGHT: Color = Color(0.5, 0.4, 0.62)
const DAY_FILL: float = 0.62
const NIGHT_FILL: float = 0.85
## The layer for [member past], which the lights over the quay leave out: the 11th.
const PAST_LAYER: int = 1 << 10
## How strongly the wood's brushwork shows, 1 being a small prop's.
const GRAIN: float = 0.5

## Lights that burn only when the lamps are lit, each with its brightness.
@export var lamps: Array[Light3D]
@export var fire: Flicker
@export var flames: Array[MeshInstance3D]
@export var lamp_flames: Array[MeshInstance3D]
@export var rooms: Array[ReflectionProbe]
@export var panes: Node3D
## Walls the light on its way out to the quay passes by without whitening them.
@export var past: Array[Node3D]
## How lit the lamps are and how dark the sky is, to look at it in the editor.
@export_range(0.0, 1.0) var lit: float = 0.0:
	set(value):
		lit = value
		if is_node_ready():
			_show_hour()
@export_range(0.0, 1.0) var dark: float = 0.0:
	set(value):
		dark = value
		if is_node_ready():
			_show_hour()

var _sky: VoyageSky
var _full: Array[float] = []
var _fire_full: float = 1.0
var _glass: ShaderMaterial = ShaderMaterial.new()


func _ready() -> void:
	PaintedProp.dress(self)
	_calm_the_grain()
	_glass.shader = GLASS
	for node: Node in panes.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = _glass
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: Node3D in past:
		for node: Node in part.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).layers = PAST_LAYER
	for light: Light3D in lamps:
		var flicker: Flicker = light as Flicker
		_full.append(flicker.base_energy if flicker != null else light.light_energy)
	_fire_full = fire.base_energy
	_show_hour()


func follow(sky: VoyageSky) -> void:
	_sky = sky


func _process(_delta: float) -> void:
	if _sky == null:
		return
	if not is_equal_approx(lit, _sky.lamps):
		lit = _sky.lamps
	if not is_equal_approx(dark, _sky.dark):
		dark = _sky.dark


# Whole walls and ceilings of timber: at a mug's strength of brushwork they crawl.
func _calm_the_grain() -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		for i: int in part.mesh.get_surface_count():
			var made_of: Material = part.mesh.surface_get_material(i)
			var paint: ShaderMaterial = part.get_surface_override_material(i) as ShaderMaterial
			if paint != null and made_of != null and made_of.resource_name.begins_with("Wood"):
				paint.set_shader_parameter(&"strength", GRAIN)


func _show_hour() -> void:
	for i: int in lamps.size():
		var flicker: Flicker = lamps[i] as Flicker
		if flicker != null:
			flicker.level = lit
		else:
			lamps[i].light_energy = _full[i] * lit
		lamps[i].visible = lit > 0.01
	for flame: MeshInstance3D in lamp_flames:
		flame.visible = lit > 0.01
	fire.base_energy = _fire_full * lerpf(FIRE_BY_DAY, 1.0, lit)
	_glass.set_shader_parameter(&"glow", lit)
	var night: float = maxf(lit * 0.75, dark)
	for room: ReflectionProbe in rooms:
		room.ambient_color = DAY.lerp(NIGHT, night)
		room.ambient_color_energy = lerpf(DAY_FILL, NIGHT_FILL, night)
