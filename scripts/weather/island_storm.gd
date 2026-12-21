class_name IslandStorm
extends Node3D
## The home island's night and storm (#747): three dials a scene sets and
## eases on a cue. [member night] takes the light past dusk to full dark
## ([member EveningLight.night]), [member rain] brings the rain from dry to
## pouring ([Weather]), and [member fog] rolls a fog bank in from the sea
## until it closes over the island.
##
## All three start at 0, which changes nothing: the last evening stops at
## dusk as it always has. Nothing here is saved. A cutscene asks for the
## night with [code]@night[/code], [code]@rain[/code] and [code]@fog[/code]
## ([IslandStormCues]), and [method beacon_out] eases all three on at once as
## the beacon dies.

## The group this node is in, so cues and the live preview can find it.
const GROUP: StringName = &"island_storm"
## The dials, by name.
const DIALS: Array[StringName] = [&"night", &"rain", &"fog"]

## How far past dusk: 0 dusk as built, 1 full dark.
@export_range(0.0, 1.0) var night: float = 0.0:
	set(value):
		night = clampf(value, 0.0, 1.0)
		_apply_night()
## How hard it rains: 0 dry, 1 pouring.
@export_range(0.0, 1.0) var rain: float = 0.0:
	set(value):
		rain = clampf(value, 0.0, 1.0)
		_apply_rain()
## How far the fog has come in: 0 clear, 1 closed over the island.
@export_range(0.0, 1.0) var fog: float = 0.0:
	set(value):
		fog = clampf(value, 0.0, 1.0)
		_apply_fog()

@export_group("The scene")
## The island's evening, which carries the night.
@export var evening: EveningLight
## The rain, its sound and how wet everything is.
@export var weather: Weather
## The fog bank that rolls in from the sea.
@export var bank: FogVolume
## The beacon [method beacon_out] puts out. Optional.
@export var beacon: BuoyLamp
@export_group("")

@export_group("The fog")
## Where the bank stands at 0, out at sea, and where it has come to at 1.
@export var bank_from: Vector3 = Vector3(0.0, 0.0, -260.0)
@export var bank_to: Vector3 = Vector3(0.0, 0.0, 20.0)
## How thick the bank is once it's in.
@export var bank_density: float = 0.06
## The thin fog everywhere when it's closed in (the environment's own), and
## its volumetric fog's density.
@export var closed_depth_fog: float = 0.03
@export var closed_volume_fog: float = 0.012
## The fog's colour at dusk and at night.
@export var fog_colour: Color = Color(0.62, 0.62, 0.7)
@export var night_fog_colour: Color = Color(0.1, 0.12, 0.18)
## How far the volumetric fog reaches from the camera while there is any.
@export var fog_reach: float = 160.0
@export_group("")

## How much cloud the sky has when it pours.
@export_range(0.0, 1.0) var storm_cloud: float = 0.95
## How long [method beacon_out] takes to bring the storm on, in seconds.
@export var beacon_out_seconds: float = 20.0

var _tweens: Dictionary[StringName, Tween] = {}
var _ready_done: bool = false
## The scene's own fog and sky, put back on leaving.
var _environment: Environment = null
var _sky: ShaderMaterial = null
var _home: Dictionary[String, Variant] = {}


func _ready() -> void:
	add_to_group(GROUP)
	var world: WorldEnvironment = evening.world if evening != null else null
	_environment = world.environment if world != null else null
	if _environment != null and _environment.sky != null:
		_sky = _environment.sky.sky_material as ShaderMaterial
	_remember()
	_ready_done = true
	_apply_night()
	_apply_rain()
	_apply_fog()


func _exit_tree() -> void:
	for dial: StringName in _tweens:
		if _tweens[dial] != null and _tweens[dial].is_valid():
			_tweens[dial].kill()
	if _ready_done:
		_put_back()


func _process(_delta: float) -> void:
	# Lamps or a cue can hand the evening back short of dusk: the night needs it.
	if night > 0.0 and evening != null and not evening.is_dusk() and not evening.is_easing():
		evening.snap_to(evening.dusk_step())


## The dial called [param dial] ([constant DIALS]).
func dial(dial_name: StringName) -> float:
	return get(dial_name) if DIALS.has(dial_name) else 0.0


## Eases [param dial_name] to [param value] over [param seconds] (0 for at
## once). Returns false for a name that isn't a dial.
func ease_dial(dial_name: StringName, value: float, seconds: float = 0.0) -> bool:
	if not DIALS.has(dial_name):
		return false
	var old: Tween = _tweens.get(dial_name)
	if old != null and old.is_valid():
		old.kill()
	_tweens.erase(dial_name)
	if seconds <= 0.0 or not is_inside_tree():
		set(dial_name, value)
		return true
	var tween: Tween = create_tween()
	tween.tween_property(self, NodePath(String(dial_name)), clampf(value, 0.0, 1.0), seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tweens[dial_name] = tween
	return true


## The beacon goes out, and the night, the rain and the fog come on over
## [param seconds] (by default [member beacon_out_seconds]): the dark first,
## the rain after it, the fog last.
func beacon_out(seconds: float = -1.0) -> void:
	var time: float = beacon_out_seconds if seconds < 0.0 else seconds
	if beacon != null:
		beacon.lit = false
	ease_dial(&"night", 1.0, time * 0.6)
	ease_dial(&"rain", 0.9, time * 0.8)
	ease_dial(&"fog", 1.0, time)


## Lightning, now, if the weather has any.
func strike() -> void:
	var lightning: Lightning = weather.get_node_or_null("Lightning") as Lightning \
			if weather != null else null
	if lightning != null:
		lightning.strike()


## Whether any dial is still easing.
func is_easing() -> bool:
	for each: StringName in _tweens:
		if _tweens[each] != null and _tweens[each].is_valid() and _tweens[each].is_running():
			return true
	return false


func _apply_night() -> void:
	if not _ready_done or evening == null:
		return
	if night > 0.0 and not evening.is_dusk():
		evening.snap_to(evening.dusk_step())
	evening.night = night
	# The fog's colour follows the dark.
	_apply_fog()


func _apply_rain() -> void:
	if not _ready_done:
		return
	if weather != null:
		weather.intensity = rain
	if _sky != null and _home.has("cloud_cover"):
		var cover: float = _home["cloud_cover"]
		_sky.set_shader_parameter(&"cloud_cover", lerpf(cover, storm_cloud, rain))


func _apply_fog() -> void:
	if not _ready_done:
		return
	var closing: float = smoothstep(0.0, 1.0, fog)
	if bank != null:
		bank.position = bank_from.lerp(bank_to, closing)
		bank.visible = fog > 0.0
		var bank_material: FogMaterial = bank.material as FogMaterial
		if bank_material != null:
			bank_material.density = bank_density * smoothstep(0.0, 0.3, fog)
			bank_material.albedo = fog_colour.lerp(night_fog_colour, night)
	if _environment == null:
		return
	var home_density: float = _home["fog_density"]
	_environment.fog_density = lerpf(home_density, closed_depth_fog, closing * closing)
	_environment.volumetric_fog_enabled = fog > 0.0
	_environment.volumetric_fog_length = fog_reach if fog > 0.0 else _home["volumetric_fog_length"]
	_environment.volumetric_fog_density = closed_volume_fog * closing
	_environment.volumetric_fog_albedo = fog_colour.lerp(night_fog_colour, night)


# The scene's own values, before any dial moves them.
func _remember() -> void:
	if _environment != null:
		_home["fog_density"] = _environment.fog_density
		_home["volumetric_fog_enabled"] = _environment.volumetric_fog_enabled
		_home["volumetric_fog_density"] = _environment.volumetric_fog_density
		_home["volumetric_fog_length"] = _environment.volumetric_fog_length
		_home["volumetric_fog_albedo"] = _environment.volumetric_fog_albedo
	if _sky != null:
		var cover: Variant = _sky.get_shader_parameter(&"cloud_cover")
		if typeof(cover) == TYPE_FLOAT:
			_home["cloud_cover"] = cover


# The sky is shared with every scene that loads it, and the rain's wetness is
# a global: leave them as they were.
func _put_back() -> void:
	if _sky != null and _home.has("cloud_cover"):
		_sky.set_shader_parameter(&"cloud_cover", _home["cloud_cover"])
	if _environment != null:
		_environment.fog_density = _home["fog_density"]
		_environment.volumetric_fog_enabled = _home["volumetric_fog_enabled"]
		_environment.volumetric_fog_density = _home["volumetric_fog_density"]
		_environment.volumetric_fog_length = _home["volumetric_fog_length"]
		_environment.volumetric_fog_albedo = _home["volumetric_fog_albedo"]
	if not is_zero_approx(rain):
		RenderingServer.global_shader_parameter_set(Weather.WETNESS, 0.0)
