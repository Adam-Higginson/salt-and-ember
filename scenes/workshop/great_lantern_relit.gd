@tool
class_name GreatLanternRelit
extends Node3D
## The great lantern taking flame again, and the light putting the ship right
## as it runs down her. Stands on the burner. Three sliders make the whole
## moment, so drag them in the Inspector to look at any instant of it; the clip
## [code]great_lantern_relit[/code] moves them in the game. For the workshop only.

const _SOLID: Shader = preload("res://scenes/workshop/relight_solid.gdshader")
const _GLASS: Shader = preload("res://scenes/workshop/relight_glass.gdshader")
## Metres of the light's edge over which a lamp comes up.
const _LAMP_RISE: float = 3.0
## How much of the model's own glass is kept, so a flame shows through it.
const _GLASS_KEPT: float = 0.35

@export_group("The moment")
## The flame on the burner: 0 is out, 1 is burning well.
@export_range(0.0, 1.0, 0.001) var flame: float = 0.0:
	set(value):
		flame = value
		_show()
## How far the light has run down the ship: 0 not at all, 1 all of her.
@export_range(0.0, 1.0, 0.001) var spread: float = 0.0:
	set(value):
		spread = value
		_show()
## How far the fog has drawn back, 0 to 1. She gathers way with it.
@export_range(0.0, 1.0, 0.001) var clearing: float = 0.0:
	set(value):
		clearing = value
		_show()

@export_group("Before and after")
@export var cold_fog: Color = Color(0.27, 0.35, 0.39)
@export var warm_fog: Color = Color(0.93, 0.64, 0.43)
@export var cold_sky: Color = Color(0.2, 0.27, 0.32)
@export var warm_sky: Color = Color(0.2, 0.36, 0.6)
@export var cold_density: float = 0.013
@export var warm_density: float = 0.0016
@export var cold_sun: Color = Color(0.72, 0.86, 0.95)
@export var warm_sun: Color = Color(1.0, 0.68, 0.42)
## Metres of sea a second going past her.
@export var drifting: float = 0.5
@export var under_way: float = 3.2
## How far the light has to go to have reached all of her, in metres.
@export var whole_ship: float = 45.0
@export var lantern_energy: float = 2.8

@export_group("What it works")
@export var ghost: Node3D = null
@export var well_kept: Node3D = null
@export var air: WorldEnvironment = null
@export var sun: DirectionalLight3D = null
@export var passing: PassingBy = null
@export var lamps: Node3D = null
@export var light: OmniLight3D = null
@export var fire: MeshInstance3D = null
@export var reach_in: Interactable3D = null

var _paints: Array[ShaderMaterial] = []
var _lamp_energy: Dictionary[OmniLight3D, float] = {}
var _wearing: int = -1


func _ready() -> void:
	if not Engine.is_editor_hint():
		flame = 0.0
		spread = 0.0
		clearing = 0.0
		reach_in.interacted.connect(_on_interacted)
		reach_in.describe_interact = func(_player: Player3D) -> String: return "Light the great lantern"
		for node: Node in lamps.get_children():
			var lamp: OmniLight3D = node as OmniLight3D
			if lamp != null:
				_lamp_energy[lamp] = lamp.light_energy
	_show()


func _process(_delta: float) -> void:
	if flame > 0.0 and light != null:
		var t: float = Time.get_ticks_msec() * 0.001
		light.light_energy = lantern_energy * flame * (1.0 + 0.05 * sin(t * 7.0) * sin(t * 3.1))


func _on_interacted(player: Player3D) -> void:
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.play(&"workshop", player, &"relight"):
		reach_in.enabled = false
		# When the camera comes back, it looks down the ship you've just lit.
		player.camera_rig.look_along(Vector3.BACK)


## Makes everything look as the three sliders say.
func _show() -> void:
	if not is_node_ready() or ghost == null or well_kept == null:
		return
	var reach: float = spread * whole_ship
	_dress(0 if spread <= 0.0 else 2 if spread >= 1.0 else 1)
	for paint: ShaderMaterial in _paints:
		paint.set_shader_parameter("reach", reach)
		paint.set_shader_parameter("source", global_position)
	fire.visible = flame > 0.0
	var quad: QuadMesh = fire.mesh as QuadMesh
	quad.size = Vector2(1.5, 2.3) * lerpf(0.15, 1.0, flame)
	quad.center_offset = Vector3(0.0, quad.size.y * 0.5, 0.0)
	light.visible = flame > 0.0
	light.light_energy = lantern_energy * flame
	light.omni_range = lerpf(5.0, whole_ship, clampf(spread * 1.15, 0.0, 1.0))
	for node: Node in lamps.get_children():
		var lamp: OmniLight3D = node as OmniLight3D
		if lamp == null:
			continue
		var caught: float = clampf(
				(reach - lamp.global_position.distance_to(global_position)) / _LAMP_RISE, 0.0, 1.0)
		lamp.visible = caught > 0.0
		if _lamp_energy.has(lamp):
			lamp.light_energy = _lamp_energy[lamp] * caught
	_clear_the_air()


func _clear_the_air() -> void:
	var haze: Color = cold_fog.lerp(warm_fog, clearing)
	var weather: Environment = air.environment
	weather.fog_light_color = haze
	# Fog doubles and halves by eye, so go between the two by ratio.
	weather.fog_density = cold_density * pow(warm_density / cold_density, clearing)
	weather.ambient_light_color = Color(0.55, 0.68, 0.74).lerp(Color(0.74, 0.66, 0.72), clearing)
	var above: ProceduralSkyMaterial = weather.sky.sky_material as ProceduralSkyMaterial
	above.sky_top_color = cold_sky.lerp(warm_sky, clearing)
	above.sky_horizon_color = haze
	above.ground_horizon_color = haze
	weather.fog_sky_affect = lerpf(1.0, 0.25, clearing)
	sun.light_color = cold_sun.lerp(warm_sun, clearing)
	sun.light_energy = lerpf(0.65, 1.1, clearing)
	passing.speed = lerpf(drifting, under_way, clearing)
	if passing.fog != null:
		passing.fog.set_shader_parameter("colour", haze.lightened(0.12))
		passing.fog.set_shader_parameter("thickness", lerpf(0.55, 0.3, clearing))
		passing.fog.set_shader_parameter("apart", lerpf(1.0, 2.6, clearing))
	if passing.sea != null:
		passing.sea.set_shader_parameter("deep",
				Color(0.03, 0.08, 0.11).lerp(Color(0.015, 0.16, 0.24), clearing))
		passing.sea.set_shader_parameter("crest",
				Color(0.13, 0.23, 0.27).lerp(Color(0.16, 0.42, 0.47), clearing))


## Which ship is drawn: 0 the ghost, 1 both, each cut to the light's edge,
## 2 the well-kept one. Only 1 needs the special paint, so it is on for seconds.
func _dress(stage: int) -> void:
	if stage == _wearing:
		return
	_wearing = stage
	_paints.clear()
	ghost.visible = stage < 2
	well_kept.visible = stage > 0
	_paint(ghost, 0.0, stage == 1)
	_paint(well_kept, 1.0, stage == 1)


func _paint(ship: Node3D, warmed: float, spreading: bool) -> void:
	var made: Dictionary[BaseMaterial3D, Material] = {}
	for node: Node in ship.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		for i: int in part.mesh.get_surface_count():
			var plain: BaseMaterial3D = part.mesh.surface_get_material(i) as BaseMaterial3D
			if plain == null:
				continue
			if not made.has(plain):
				made[plain] = _paint_for(plain, warmed, spreading)
			part.set_surface_override_material(i, made[plain])


## The paint to wear over [param plain], or null for its own.
func _paint_for(plain: BaseMaterial3D, warmed: float, spreading: bool) -> Material:
	var glass: bool = plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var window: bool = warmed > 0.5 and plain.resource_name == "Pane"
	if not spreading:
		if glass:
			var clearer: BaseMaterial3D = plain.duplicate() as BaseMaterial3D
			clearer.albedo_color.a *= _GLASS_KEPT
			return clearer
		if not window:
			return null
		var glowing: StandardMaterial3D = StandardMaterial3D.new()
		glowing.albedo_color = plain.albedo_color
		glowing.emission_enabled = true
		glowing.emission = Color(1.0, 0.5, 0.14)
		return glowing
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = _GLASS if glass else _SOLID
	if plain.albedo_texture != null:
		paint.set_shader_parameter("paint", plain.albedo_texture)
	var tone: Color = plain.albedo_color
	if glass:
		tone.a *= _GLASS_KEPT
	paint.set_shader_parameter("tone", tone)
	paint.set_shader_parameter("rough", plain.roughness)
	paint.set_shader_parameter("metal", plain.metallic)
	paint.set_shader_parameter("warmed", warmed)
	paint.set_shader_parameter("lit_within", 1.0 if window else 0.0)
	_paints.append(paint)
	return paint
