@tool
class_name GreatLanternRelit
extends Node3D
## The great lantern taking flame again, and the light putting the ship right
## as it runs down her. Stands on the burner. Three sliders make the whole
## moment, so drag them in the Inspector to look at any instant of it; the clip
## [code]great_lantern_relit[/code] moves them in the game. For the workshop only.

## Metres of the light's edge over which a lamp comes up.
const _LAMP_RISE: float = 3.0

@export_group("The moment")
## The flame on the burner: 0 is out, 1 is burning well.
@export_range(0.0, 1.0, 0.001) var flame: float = 0.0:
	set(value):
		flame = value
		_changed = true
## How far the light has run down the ship: 0 not at all, 1 all of her.
@export_range(0.0, 1.0, 0.001) var spread: float = 0.0:
	set(value):
		spread = value
		_changed = true
## How far the fog has drawn back, 0 to 1. She gathers way with it.
@export_range(0.0, 1.0, 0.001) var clearing: float = 0.0:
	set(value):
		clearing = value
		_changed = true

## Whether she's already lit when the scene starts, with nothing left to do.
@export var lit_from_the_start: bool = false

@export_group("Before and after")
@export var cold_fog: Color = Color(0.27, 0.35, 0.39)
@export var warm_fog: Color = Color(0.93, 0.64, 0.43)
## The fog half way, so it goes through dusk and never through grey.
@export var dusk_fog: Color = Color(0.47, 0.43, 0.56)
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
@export var ship: ShipState = null
@export var air: WorldEnvironment = null
@export var sun: DirectionalLight3D = null
@export var passing: PassingBy = null
@export var lamps: Node3D = null
@export var light: OmniLight3D = null
@export var fire: MeshInstance3D = null
## The light that hangs in the fog about the lantern.
@export var glow: MeshInstance3D = null
## Fill light in the rooms, cold and then warm.
@export var rooms: Array[ReflectionProbe] = []
@export var reach_in: Interactable3D = null

## Whether a slider has moved since she was last drawn to match.
var _changed: bool = false
var _rooms_seen_lit: bool = false
## Frames left of having the lantern barely lit, so its first shadow costs nothing
## at the moment it takes flame.
var _warming: int = 3
var _lamp_energy: Dictionary[OmniLight3D, float] = {}


func _ready() -> void:
	if not Engine.is_editor_hint():
		var lit: float = 1.0 if lit_from_the_start else 0.0
		flame = lit
		spread = lit
		clearing = lit
		reach_in.enabled = not lit_from_the_start
		reach_in.interacted.connect(_on_interacted)
		reach_in.describe_interact = func(_player: Player3D) -> String: return "Light the great lantern"
		for node: Node in lamps.get_children():
			var lamp: OmniLight3D = node as OmniLight3D
			if lamp != null:
				_lamp_energy[lamp] = lamp.light_energy
	_show()


func _process(_delta: float) -> void:
	if _warming > 0 and not Engine.is_editor_hint():
		_warming -= 1
		_changed = _changed or _warming == 0
	if _changed:
		_show()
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
	_changed = false
	if not is_node_ready() or ship == null:
		return
	lamps.visible = true  # the lamps themselves come on one by one
	var reach: float = spread * whole_ship
	ship.light_from(global_position, reach, spread >= 1.0)
	fire.visible = flame > 0.0
	var quad: QuadMesh = fire.mesh as QuadMesh
	quad.size = Vector2(1.5, 2.3) * lerpf(0.15, 1.0, flame)
	quad.center_offset = Vector3(0.0, quad.size.y * 0.5, 0.0)
	var haze: ShaderMaterial = glow.material_override as ShaderMaterial
	haze.set_shader_parameter("strength", flame * lerpf(0.45, 0.25, clearing))
	glow.visible = flame > 0.0
	for room: ReflectionProbe in rooms:
		var warmed: float = clampf(
				(reach - room.global_position.distance_to(global_position)) / 8.0, 0.0, 1.0)
		room.ambient_color = Color(0.42, 0.56, 0.66).lerp(Color(1.0, 0.74, 0.52), warmed)
		room.ambient_color_energy = lerpf(0.4, 0.8, warmed)
	if spread >= 1.0 and not _rooms_seen_lit:  # what gleams should mirror the kept ship
		for room: ReflectionProbe in rooms:
			room.max_distance += 0.001
	_rooms_seen_lit = spread >= 1.0
	var warming: bool = _warming > 0 and not Engine.is_editor_hint()
	light.visible = flame > 0.0 or warming
	light.light_energy = maxf(lantern_energy * flame, 0.001)
	# No further than the edge, so nothing looks warm before the light gets there.
	light.omni_range = clampf(reach + 1.5, 5.0, whole_ship)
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
	var haze: Color = (
			cold_fog.lerp(dusk_fog, clearing * 2.0) if clearing < 0.5
			else dusk_fog.lerp(warm_fog, clearing * 2.0 - 1.0))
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
