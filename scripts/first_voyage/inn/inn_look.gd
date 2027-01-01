@tool
extends Node3D
## How the Needle & Net looks by the hour: its models' paint, the fire, the lamps on the tables
## and what light gets out over the quay. The fire is always in. The lamps go with everybody
## else's ([VoyageSky]).

const PaintedProp = preload("res://scripts/art/painted_prop.gd")
const PAINT: Shader = preload("res://shaders/inn_paint.gdshader")
const LIMEWASH: Texture2D = preload("res://assets/placeholder/inn/paint/limewash.webp")
const OAK: Texture2D = preload("res://assets/placeholder/inn/paint/oak.webp")
const SLATE: Texture2D = preload("res://assets/placeholder/inn/paint/slate.webp")
const LIMEWASH_RAISED: Texture2D = preload("res://assets/placeholder/inn/paint/limewash_relief.png")
const OAK_RAISED: Texture2D = preload("res://assets/placeholder/inn/paint/oak_relief.png")
const SLATE_RAISED: Texture2D = preload("res://assets/placeholder/inn/paint/slate_relief.png")
const GLASS: Shader = preload("res://shaders/inn_glass.gdshader")
## The fire by day, when the sun does most of the work, against the evening's.
const FIRE_BY_DAY: float = 0.55
## The light in the rooms that comes from nowhere in particular, by day and by night.
const DAY: Color = Color(0.86, 0.8, 0.78)
const NIGHT: Color = Color(0.45, 0.41, 0.66)
const DAY_FILL: float = 0.62
const NIGHT_FILL: float = 0.85
## The layer for [member past], which the lights over the quay leave out: the 11th.
const PAST_LAYER: int = 1 << 10
## The layer for [member shell], the 12th. The lamps indoors leave it out of their shadows: the
## inner walls and floors already stop their light, and a roof of tiles is dear to draw again.
const SHELL_LAYER: int = 1 << 11
## How strongly the wood's brushwork shows outside, 1 being a small prop's.
const GRAIN: float = 0.5
## When the evening sun is low enough to come in across the floor, when it is all the way in,
## when it starts to go and when it has gone, in minutes of the day.
const SUN_IN: Vector4 = Vector4(1035.0, 1110.0, 1196.0, 1232.0)
## How far the firelight sways with the flames, in metres.
const SWAY: float = 0.05
## What the outer walls and roof are tinted once the sun is off them and the lamps are lit: the
## cliff's violet shade, for the windows to be warm against. By full dark the sky does it.
const IN_THE_SHADE: Color = Color(0.74, 0.7, 0.85)

## Lights that burn only when the lamps are lit, each with its brightness.
## The last of the sun, through the bay and the door: the shape of each across the flags.
@export var low_sun: Array[SpotLight3D]
@export var lamps: Array[Light3D]
@export var fire: Flicker
## The light down among the logs, which the bricks and the kettle have to themselves.
@export var in_the_grate: Flicker
@export var flames: MeshInstance3D
@export var sparks: GPUParticles3D
## What is seen from inside, painted with the inn's own limewash, oak and slate.
@export var indoors: Array[Node3D]
## Broad blotches, for wear and smoke and the breath of the coals.
@export var blotches: Texture2D
@export var lamp_flames: Array[MeshInstance3D]
@export var rooms: Array[ReflectionProbe]
@export var panes: Node3D
## Walls the light on its way out to the quay passes by without whitening them.
@export var past: Array[Node3D]
## The outer walls and the roof.
@export var shell: Node3D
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
var _sun_full: Array[float] = []
var _grate_full: float = 1.0
var _fire_at: Vector3
var _swaying: float = 0.0
var _paints: Dictionary[String, ShaderMaterial] = {}
var _shell_paints: Array[ShaderMaterial] = []
var _glass: ShaderMaterial = ShaderMaterial.new()


func _enter_tree() -> void:
	# Start the projectors off before their geometry registers. The clock
	# turns them on after the inn has dressed its windows and set their layers.
	if not is_node_ready():
		for sun: SpotLight3D in low_sun:
			sun.hide()


func _ready() -> void:
	PaintedProp.dress(self)
	_calm_the_grain()
	for part: Node3D in indoors:
		_paint_the_inside(part)
	_glass.shader = GLASS
	for node: Node in panes.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = _glass
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node: Node in shell.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers = SHELL_LAYER
		_own_paint(node as MeshInstance3D)
	for part: Node3D in past:
		for node: Node in part.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).layers = PAST_LAYER
	for light: Light3D in lamps:
		var flicker: Flicker = light as Flicker
		_full.append(flicker.base_energy if flicker != null else light.light_energy)
	_fire_full = fire.base_energy
	for sun: SpotLight3D in low_sun:
		_sun_full.append(sun.light_energy)
	_grate_full = in_the_grate.base_energy
	_fire_at = fire.position
	_let_the_sun_in(0.0)
	_show_hour()


func follow(sky: VoyageSky) -> void:
	_sky = sky


func _process(delta: float) -> void:
	# The flames lean about, so the shadows they throw do too.
	_swaying += delta
	fire.position = _fire_at + SWAY * Vector3(sin(_swaying * 3.1) * 0.4,
			sin(_swaying * 5.3) + 0.6 * sin(_swaying * 8.9),
			sin(_swaying * 2.3) + 0.7 * sin(_swaying * 6.1))
	for i: int in lamp_flames.size():
		var at: float = _swaying + float(i) * 2.7
		lamp_flames[i].scale.y = 1.0 + 0.07 * sin(at * 4.3) + 0.05 * sin(at * 11.7)
	if _sky == null:
		return
	_let_the_sun_in(_sky.minute_shown)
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


# The shell cools at dusk, so it can't share its paint with what stands on the quay.
func _own_paint(part: MeshInstance3D) -> void:
	for i: int in part.mesh.get_surface_count():
		var paint: ShaderMaterial = part.get_surface_override_material(i) as ShaderMaterial
		if paint != null:
			var own: ShaderMaterial = paint.duplicate() as ShaderMaterial
			part.set_surface_override_material(i, own)
			_shell_paints.append(own)


func _paint_the_inside(root: Node3D) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		for i: int in part.mesh.get_surface_count():
			var made_of: Material = part.mesh.surface_get_material(i)
			if made_of == null:
				continue
			var paint: ShaderMaterial = _inside_paint(made_of.resource_name.rstrip("0123456789"))
			if paint != null:
				part.set_surface_override_material(i, paint)


# One paint for each stuff, shared by everything indoors that is made of it.
func _inside_paint(made_of: String) -> ShaderMaterial:
	if not _paints.has(made_of):
		_paints[made_of] = _mix_inside_paint(made_of)
	return _paints[made_of]


func _mix_inside_paint(made_of: String) -> ShaderMaterial:
	match made_of:
		"Wood":
			return _paint(OAK, 1, 1.15, 0.9, 0.78, 0.005)
		"WoodPale":
			return _paint(OAK, 1, 1.5, 0.75, 0.82, 0.004)
		"Plaster":
			return _paint(LIMEWASH, 2, 0.55, 1.1, 0.97, 0.012)
		"Flag":
			return _paint(SLATE, 3, 0.8, 1.0, 0.7, 0.008)
		"Stone":
			return _paint(SLATE, 4, 1.6, 0.8, 0.95, 0.007)
		"Ember":
			return _paint(SLATE, 5, 5.0, 1.0, 1.0, 0.0)
		"Char":
			return _paint(OAK, 6, 3.2, 1.2, 1.0, 0.006)
	return null


func _paint(strokes: Texture2D, stuff: int, repeats: float, strength: float, rough: float,
		relief: float) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = PAINT
	paint.set_shader_parameter(&"strokes", strokes)
	paint.set_shader_parameter(&"raised", LIMEWASH_RAISED if strokes == LIMEWASH
			else OAK_RAISED if strokes == OAK else SLATE_RAISED)
	paint.set_shader_parameter(&"blotches", blotches)
	paint.set_shader_parameter(&"stuff", stuff)
	paint.set_shader_parameter(&"repeats", repeats)
	paint.set_shader_parameter(&"strength", strength)
	paint.set_shader_parameter(&"roughness", rough)
	paint.set_shader_parameter(&"relief", relief)
	paint.set_shader_parameter(&"inn", global_position)
	return paint


func _let_the_sun_in(minute: float) -> void:
	var how_far: float = (smoothstep(SUN_IN.x, SUN_IN.y, minute)
			* (1.0 - smoothstep(SUN_IN.z, SUN_IN.w, minute)))
	for i: int in low_sun.size():
		low_sun[i].light_energy = _sun_full[i] * how_far
		low_sun[i].visible = how_far > 0.01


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
	var burning: float = lerpf(FIRE_BY_DAY, 1.0, lit)
	fire.base_energy = _fire_full * burning
	in_the_grate.base_energy = _grate_full * burning
	(flames.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"burning", burning)
	for made_of: String in ["Ember", "Char"]:
		if _paints.get(made_of) != null:
			_paints[made_of].set_shader_parameter(&"burning", burning)
	sparks.amount_ratio = burning
	_glass.set_shader_parameter(&"glow", lit)
	var shade: Color = Color.WHITE.lerp(IN_THE_SHADE, lit * (1.0 - 0.6 * dark))
	for paint: ShaderMaterial in _shell_paints:
		paint.set_shader_parameter(&"tint", shade)
	var night: float = maxf(lit * 0.75, dark)
	for room: ReflectionProbe in rooms:
		room.ambient_color = DAY.lerp(NIGHT, night)
		room.ambient_color_energy = lerpf(DAY_FILL, NIGHT_FILL, night)
