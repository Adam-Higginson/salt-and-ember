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
## How far the camera moves before the rain catcher catches up, in metres. It
## maps what's under it again each time it moves, so not every frame.
const CATCHER_STEP: float = 4.0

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
## Where the rain lands: kept round the camera while it rains.
@export var catcher: GPUParticlesCollisionHeightField3D
## The fog bank that rolls in from the sea.
@export var bank: FogVolume
## Home waters, whose own fog (thicker out at sea) the storm's can only add
## to, and whose far fog banks darken with the night. Optional.
@export var home: HomeWaters
## The far ships and isles, painted for dusk: they fade out as the night
## falls or the fog comes in, since nothing that far shows on a stormy night.
@export var far_things: Array[Node3D] = []
## The beacon [method beacon_out] puts out. Optional.
@export var beacon: BuoyLamp
@export_group("")

@export_group("The fog")
## Where the bank stands at 0, out at sea, and where it has come to at 1.
@export var bank_from: Vector3 = Vector3(0.0, 0.0, -260.0)
@export var bank_to: Vector3 = Vector3(0.0, 0.0, 20.0)
## How thick the bank is once it's in.
@export var bank_density: float = 0.03
## The thin fog everywhere when it's closed in (the environment's own), and
## its volumetric fog's density.
@export var closed_depth_fog: float = 0.03
@export var closed_volume_fog: float = 0.012
## The fog's colour, as the light catches it.
@export var fog_colour: Color = Color(0.7, 0.72, 0.8)
## The faint light the fog gives off at night, so it reads as pale murk
## rather than black, and the far fog's colour once it has closed in.
@export var night_glow: Color = Color(0.075, 0.08, 0.09)
@export var closed_fog_light: Color = Color(0.15, 0.16, 0.19)
## How lit the far fog banks round the horizon are at full night.
@export_range(0.0, 1.0) var night_horizon: float = 0.15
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
## Everything drawn under [member far_things], and its own transparency.
var _far: Array[GeometryInstance3D] = []
var _far_transparency: Array[float] = []
## Whether the storm's fog was showing, so its colour is handed back once.
var _fog_shown: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	var world: WorldEnvironment = evening.world if evening != null else null
	_environment = world.environment if world != null else null
	if _environment != null and _environment.sky != null:
		_sky = _environment.sky.sky_material as ShaderMaterial
	_remember()
	for far: Node3D in far_things:
		if far == null:
			continue
		for found: Node in far.find_children("*", "GeometryInstance3D", true, false):
			_far.append(found as GeometryInstance3D)
			_far_transparency.append((found as GeometryInstance3D).transparency)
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
	_follow_with_catcher()
	_keep_the_rain_outdoors()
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
		beacon.doused = true
	ease_dial(&"night", 1.0, time * 0.6)
	ease_dial(&"rain", 0.9, time * 0.8)
	ease_dial(&"fog", 1.0, time)


## Lets the beacon burn again as the story has it, after [method beacon_out].
## The dials stay where they are.
func beacon_lit() -> void:
	if beacon != null:
		beacon.doused = false


## Lightning, now, if the weather has any.
func strike() -> void:
	var lightning: Lightning = weather.get_node_or_null("Lightning") as Lightning \
			if weather != null else null
	if lightning != null:
		lightning.strike()


## Whether any dial is still easing.
## Brings every dial still easing to where it was going, at once: a skipped
## cutscene lands where it would have ended.
func finish_easing() -> void:
	for dial: StringName in _tweens.keys():
		var tween: Tween = _tweens[dial]
		if tween != null and tween.is_valid():
			tween.custom_step(1.0e6)


func is_easing() -> bool:
	for each: StringName in _tweens:
		if _tweens[each] != null and _tweens[each].is_valid() and _tweens[each].is_running():
			return true
	return false


# Keeps the rain catcher round whichever camera is drawing, height and all:
# the rain falls round the camera, so the catcher must be there too, or a
# room built up in the sky would have nothing over it.
func _follow_with_catcher() -> void:
	if catcher == null or rain <= 0.0:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var at: Vector3 = camera.global_position.snappedf(CATCHER_STEP)
	if not catcher.global_position.is_equal_approx(at):
		catcher.global_position = at


## Whether the rain is drawn now: not while the camera is under a roof
## ([ShelterZone]), where you hear it muffled and see none.
func rain_shows() -> bool:
	var falling: RainEffect = _falling()
	return falling != null and falling.visible


# A room under a roof sees no rain, whatever the rain catcher makes of its
# ceiling: the cottages are built up in the sky, and the catcher only knows
# what is drawn.
func _keep_the_rain_outdoors() -> void:
	var falling: RainEffect = _falling()
	if falling == null:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	var indoors: bool = camera != null \
			and ShelterZone.any_covers(get_tree(), camera.global_position)
	if falling.visible == indoors:
		falling.visible = not indoors


func _falling() -> RainEffect:
	return weather.rain if weather != null else null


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
	# The bank comes in first; the fog everywhere thickens only as it arrives,
	# so the island is swallowed from the sea inwards rather than all at once.
	var arriving: float = smoothstep(0.0, 0.7, fog)
	var closing: float = smoothstep(0.45, 1.0, fog)
	if bank != null:
		bank.position = bank_from.lerp(bank_to, arriving)
		bank.visible = fog > 0.0
		var bank_material: FogMaterial = bank.material as FogMaterial
		if bank_material != null:
			bank_material.density = bank_density * smoothstep(0.0, 0.25, fog)
			bank_material.albedo = fog_colour
			bank_material.emission = night_glow * night
	if _environment == null:
		return
	var home_density: float = _home["fog_density"]
	var thick: float = lerpf(home_density, closed_depth_fog, closing * closing)
	_fade_far(maxf(night, arriving))
	if home != null:
		home.fog_floor = thick if fog > 0.0 else 0.0
		home.set_horizon(lerpf(1.0, night_horizon, night), closing, arriving)
	else:
		_environment.fog_density = thick
	_environment.volumetric_fog_enabled = fog > 0.0
	_environment.volumetric_fog_length = fog_reach if fog > 0.0 else _home["volumetric_fog_length"]
	_environment.volumetric_fog_density = closed_volume_fog * closing
	_environment.volumetric_fog_albedo = fog_colour
	_environment.volumetric_fog_emission = night_glow * night
	# Before the fog comes in the evening's own fog colour stands, at any step.
	if fog > 0.0 or _fog_shown:
		_environment.fog_light_color = _fog_light().lerp(closed_fog_light, closing)
	_fog_shown = fog > 0.0


# Fades the far ships and isles by [param gone] (0 as built, 1 not there).
func _fade_far(gone: float) -> void:
	for i: int in _far.size():
		if is_instance_valid(_far[i]):
			_far[i].transparency = lerpf(_far_transparency[i], 1.0, gone)


# The far fog's colour as the evening and the night have it, before the bank.
func _fog_light() -> Color:
	var key: String = "env:fog_light_color"
	var dusk: Variant = evening.dusk_value(key) if evening != null else null
	if typeof(dusk) != TYPE_COLOR:
		return _home["fog_light_color"]
	var at_dusk: Color = dusk
	if evening.night_look == null or not evening.night_look.values.has(key):
		return at_dusk
	var dark: Color = evening.night_look.values[key]
	return at_dusk.lerp(dark, night)


# The scene's own values, before any dial moves them.
func _remember() -> void:
	if _environment != null:
		_home["fog_density"] = _environment.fog_density
		_home["fog_light_color"] = _environment.fog_light_color
		_home["volumetric_fog_emission"] = _environment.volumetric_fog_emission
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
		if home != null:
			home.fog_floor = 0.0
			home.set_horizon(1.0, 0.0)
		_environment.volumetric_fog_enabled = _home["volumetric_fog_enabled"]
		_environment.volumetric_fog_density = _home["volumetric_fog_density"]
		_environment.volumetric_fog_length = _home["volumetric_fog_length"]
		_environment.volumetric_fog_emission = _home["volumetric_fog_emission"]
		_environment.volumetric_fog_albedo = _home["volumetric_fog_albedo"]
	_fade_far(0.0)
	if not is_zero_approx(rain):
		RenderingServer.global_shader_parameter_set(Weather.WETNESS, 0.0)
