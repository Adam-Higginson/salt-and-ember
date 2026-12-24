@tool
class_name GreatLanternRelit
extends Node3D
## The great lantern taking flame again, and the light putting the ship right
## as it runs down her. Stands on the burner. Three sliders make the whole
## moment, so drag them in the Inspector to look at any instant of it; the clip
## [code]great_lantern_relit[/code] moves them in the game.

## Metres of the light's edge over which a lamp comes up.
const _LAMP_RISE: float = 3.0
## The render layer for what sways, which the lamps cast no shadows of.
const _SWAYING: int = 1 << 18
## The lamps and fires that belong to the galley's stove.
const _HEARTH: Array[StringName] = [&"Stove", &"StoveMouth", &"StoveSparks"]

@export_group("The moment")
## The flame on the burner: 0 is out, 1 is burning well, more is a flare.
@export_range(0.0, 1.4, 0.001) var flame: float = 0.0:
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

## How warm the galley's own fire makes the galley, 0 to 1, whatever the light has
## reached: a fire in the stove is only a fire, and puts nothing else right.
@export_range(0.0, 1.0, 0.001) var hearth: float = 0.0:
	set(value):
		hearth = value
		_changed = true

## Whether she's already lit when the scene starts, with nothing left to do.
@export var lit_from_the_start: bool = false

@export_group("Before and after")
## The sky, sea, sun and fog as the fog draws back, from lost in it to clear of
## it: files like the home island's evening, in res://data/ship/looks/.
@export var looks: Array[EveningLook] = []
@export var cold_density: float = 0.0055:
	set(value):
		cold_density = value
		_changed = true
@export var warm_density: float = 0.0003
## Metres of sea a second going past her.
@export var drifting: float = 0.5
@export var under_way: float = 4.5
## How far the light has to go to have reached all of her, in metres.
@export var whole_ship: float = 45.0
@export var lantern_energy: float = 2.8

@export_group("What it works")
@export var ship: ShipState = null
@export var air: WorldEnvironment = null
@export var sun: DirectionalLight3D = null
@export var passing: PassingBy = null
@export var storm: StormWall = null
@export var breeze: ShipWind = null
@export var lamps: Node3D = null
@export var light: OmniLight3D = null
@export var fire: MeshInstance3D = null
## Sparks that go up from it, and the burst of them as it catches.
@export var embers: GPUParticles3D = null
@export var burst: GPUParticles3D = null
## Every other fire aboard, each caught as the light reaches it.
@export var fires: Node3D = null
## The light that hangs in the fog about the lantern.
@export var glow: MeshInstance3D = null
## Fill light in the rooms, cold and then warm.
@export var rooms: Array[ReflectionProbe] = []
@export var reach_in: Interactable3D = null
## What keeps the fog off, which this light is part of.
@export var hold: FogHold = null
@export_group("The scene of it")
## The conversation that plays when the player lights it.
@export var tree: StringName = &"lost_ship"
@export var section: StringName = &"relight"

## Asked whether it can be lit yet: a function returning a bool. Until it can,
## there's nothing to press. Unset, it can.
var can_light: Callable = Callable()

## Whether a slider has moved since she was last drawn to match.
var _changed: bool = false
var _rooms_seen_lit: bool = false
## Frames left of having the lantern barely lit, so its first shadow costs nothing
## at the moment it takes flame.
var _warming: int = 3
var _lamp_energy: Dictionary[OmniLight3D, float] = {}
## How far each lamp has come up, 0 to 1.
var _caught: Dictionary[OmniLight3D, float] = {}
var _light_at: Vector3 = Vector3.ZERO
var _flame_was: float = 0.0


func _ready() -> void:
	_light_at = light.position
	if not Engine.is_editor_hint():
		var lit: float = 1.0 if lit_from_the_start else 0.0
		flame = lit
		spread = lit
		clearing = lit
		reach_in.interacted.connect(_on_interacted)
		reach_in.describe_interact = func(_player: Player3D) -> String: return "Light the great lantern"
		for node: Node in lamps.get_children():
			var lamp: OmniLight3D = node as OmniLight3D
			if lamp != null:
				_lamp_energy[lamp] = lamp.light_energy
		_steady_the_shadows()
	if hold != null:
		# It holds the graveyard fog off, as he did, and further as the light runs aft.
		hold.add(self, func() -> float:
			return minf(flame, 1.0) * lerpf(9.0, whole_ship * 1.3, spread), Vector3.UP * 1.1)
	_show()


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		reach_in.enabled = is_ready_to_light()
	if _warming > 0 and not Engine.is_editor_hint():
		_warming -= 1
		_changed = _changed or _warming == 0
	if _changed:
		_show()
	var t: float = Time.get_ticks_msec() * 0.001
	if flame > 0.0 and light != null:
		# The light wanders with the flame, so the shadows of the bars do too.
		light.light_energy = lantern_energy * flame * (1.0 + 0.09 * _waver(t, 0.0))
		# Once she's lit it keeps still, so its shadows needn't be drawn afresh each frame.
		var loose: float = 0.09 * (1.0 - smoothstep(0.7, 1.0, spread))
		light.position = _light_at + Vector3(_waver(t * 0.8, 3.0), _waver(t, 5.0), _waver(t * 0.8, 9.0)) * loose
	for lamp: OmniLight3D in _caught:
		var restless: float = 0.32 if lamp.name == &"StoveMouth" else 0.07
		lamp.light_energy = _lamp_energy[lamp] * _caught[lamp] * (1.0 + restless * _waver(t, lamp.position.x + lamp.position.y))


# What sways casts shadows only from the sun: a lamp would have to draw every one
# of them afresh each frame, and its own chain and frame would flicker over the walls.
func _steady_the_shadows() -> void:
	light.shadow_caster_mask &= ~_SWAYING
	for lamp: OmniLight3D in _lamp_energy:
		lamp.shadow_caster_mask &= ~_SWAYING
	for part: Node in ship.find_children("*", "MeshInstance3D", true, false):
		if part.name == &"Wheel":
			(part as MeshInstance3D).layers = _SWAYING
	for hook: Node in ship.find_children("*", "Node3D", true, false):
		if hook is Swinging:
			for part: Node in hook.find_children("*", "MeshInstance3D", true, false):
				(part as MeshInstance3D).layers = _SWAYING


# Restless but smooth, about -1 to 1, like firelight.
func _waver(t: float, seed_: float) -> float:
	return sin(t * 7.3 + seed_) * 0.4 + sin(t * 11.9 + seed_ * 2.3) * 0.3 + sin(t * 3.1 + seed_ * 4.1) * 0.3


## Whether it's dark, and there's a flame that could light it.
func is_ready_to_light() -> bool:
	if flame > 0.0 or spread > 0.0:
		return false
	var allowed: bool = true
	if can_light.is_valid():
		allowed = can_light.call()
	return allowed


## Lit, and the ship put right, with nothing left to do: as a loaded voyage finds it.
func light_at_once() -> void:
	flame = 1.0
	spread = 1.0
	clearing = 1.0


func _on_interacted(player: Player3D) -> void:
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.play(tree, player, section):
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
	fire.set_instance_shader_parameter(&"power", flame)
	embers.emitting = flame > 0.0
	embers.amount_ratio = clampf(flame, 0.02, 1.0)
	if flame > 0.5 and _flame_was <= 0.5 and spread < 0.5 and not Engine.is_editor_hint():
		burst.restart()
	_flame_was = flame
	ship.wind = clearing
	_light_the_fires(reach)
	var haze: ShaderMaterial = glow.material_override as ShaderMaterial
	haze.set_shader_parameter("strength", minf(flame, 1.0) * lerpf(0.42, 0.28, clearing))
	haze.set_shader_parameter("beams", lerpf(1.15, 0.6, clearing))
	glow.visible = flame > 0.0
	for room: ReflectionProbe in rooms:
		var warmed: float = clampf(
				(reach - room.global_position.distance_to(global_position)) / 8.0, 0.0, 1.0)
		if room.name == &"Galley":
			warmed = maxf(warmed, hearth * 0.45)
		room.ambient_color = Color(0.5, 0.46, 0.68).lerp(Color(1.0, 0.74, 0.52), warmed)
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
		var caught: float = _caught_by(lamp, reach)
		lamp.visible = caught > 0.0
		if _lamp_energy.has(lamp):
			_caught[lamp] = caught
			lamp.light_energy = _lamp_energy[lamp] * caught
	_clear_the_air()


# How far a lamp or a fire has come up: the light has reached it, or it's the
# stove's and the stove is burning.
func _caught_by(what: Node3D, reach: float) -> float:
	var caught: float = clampf(
			(reach - what.global_position.distance_to(global_position)) / _LAMP_RISE, 0.0, 1.0)
	return maxf(caught, hearth) if what.name in _HEARTH else caught


func _light_the_fires(reach: float) -> void:
	for node: Node in fires.get_children():
		var spot: Node3D = node as Node3D
		var caught: float = _caught_by(spot, reach)
		if spot is ShipCandles:
			(spot as ShipCandles).burning = caught
		elif spot is GPUParticles3D:
			(spot as GPUParticles3D).emitting = caught >= 1.0
		elif spot is MeshInstance3D:
			spot.visible = caught > 0.0
			(spot as MeshInstance3D).set_instance_shader_parameter(&"power", caught)


func _clear_the_air() -> void:
	var weather: Environment = air.environment
	if looks.size() > 1:
		var along: float = clampf(clearing, 0.0, 1.0) * (looks.size() - 1)
		var step: int = mini(floori(along), looks.size() - 2)
		var after: Dictionary[String, Variant] = looks[step + 1].values
		for key: String in after:
			_paint_air(key, EveningLight.blend(looks[step].values.get(key), after[key], along - step))
	# Fog doubles and halves by eye, so go between the two by ratio.
	weather.fog_density = cold_density * pow(warm_density / cold_density, clearing)
	passing.speed = lerpf(drifting, under_way, clearing)
	storm.clearing = clearing
	if not Engine.is_editor_hint():
		breeze.blowing = clearing
	storm.lantern = minf(flame, 1.0)
	# The lantern lays its light on the sea.
	var lamp: Color = light.light_color.srgb_to_linear()
	var at: Vector3 = light.global_position
	passing.sea.set_shader_parameter("lamp_count", 1 if flame > 0.0 else 0)
	passing.sea.set_shader_parameter("lamp_spot", PackedVector4Array([Vector4(at.x, at.y, at.z, 1.0 * minf(flame, 1.0))]))
	passing.sea.set_shader_parameter("lamp_color", PackedVector4Array([Vector4(lamp.r, lamp.g, lamp.b, 1.0)]))


# One value of a look: "sky:zenith_color" and so on, as [EveningLook] says.
func _paint_air(key: String, value: Variant) -> void:
	var part: String = key.get_slice(":", 0)
	var which: String = key.get_slice(":", 1)
	match part:
		"sun":
			sun.set(which, value)
		"env":
			air.environment.set(which, value)
		"sky":
			(air.environment.sky.sky_material as ShaderMaterial).set_shader_parameter(which, value)
		"water":
			passing.sea.set_shader_parameter(which, value)
		"fog":
			passing.fog.set_shader_parameter(which, value)
