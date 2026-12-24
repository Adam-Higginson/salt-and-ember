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

## Every dial still easing has landed at once, as a skipped cutscene has them.
signal settled

## The group this node is in, so cues and the live preview can find it.
const GROUP: StringName = &"island_storm"
const FOLDS: Shader = preload("res://shaders/storm_folds.gdshader")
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
## The bank's face, a painted sheet standing at its front: the sea paints its
## own fog, so out over the water the bank shows only on this.
@export var wall: MeshInstance3D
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
## The fog comes in as a wall from the beacon's side (#747). Its front starts
## this far from the beacon, behind it out at sea (negative), and has come
## this far past it, over the island and beyond, at 1.
@export var front_from: float = -140.0
@export var front_to: float = 230.0
## How deep the fog has to be over a lamp to drown it.
@export var drown_depth: float = 30.0
## The wall's colour at full night, lit by the moon through the cloud.
@export var night_wall: Color = Color(0.22, 0.25, 0.32)
## How thick the bank is once it's in, per metre: inside it only a few metres
## can be seen.
@export var bank_density: float = 0.35
## How far below the sea the bank's floor sits, in metres.
@export var bank_floor: float = 6.0
## The thin fog everywhere when it's closed in (the environment's own), and
## its volumetric fog's density.
@export var closed_depth_fog: float = 0.05
@export var closed_volume_fog: float = 0.016
## The fog's colour, as the light catches it, by day and at full night (blue
## and teal: night is a colour, and the lamps warm it where they burn).
@export var fog_colour: Color = Color(0.7, 0.72, 0.8)
@export var night_fog_colour: Color = Color(0.34, 0.46, 0.58)
## The faint light the fog gives off at night, so it reads as pale murk
## rather than black, and the far fog's colour once it has closed in.
@export var night_glow: Color = Color(0.075, 0.08, 0.09)
@export var closed_fog_light: Color = Color(0.2, 0.27, 0.34)
## How lit the far fog banks round the horizon are at full night.
@export_range(0.0, 1.0) var night_horizon: float = 0.15
## How far the volumetric fog reaches from the camera while there is any.
@export var fog_reach: float = 160.0
## How far it reaches once the fog has closed over the camera: nearer, so its
## grid is fine enough to show the billows and the halos round the lights.
@export var closed_fog_reach: float = 48.0
## How far off the murk's far side stands once the fog is all the way in: a
## shell of the fog's own colour round the camera, just past the volumetric
## fog, so sky, sea and anything out there end the same.
@export var closed_shell_reach: float = 60.0
## How strongly the lantern spirit's light glows in the fog once it has closed
## in, so you carry a small bubble of warm light through the murk.
@export var spirit_fog_glow: float = 3.0
@export_group("")

## How hard the wind blows when it pours (the shared wind: 1 the usual
## breeze, 3 a gale), so the rain, the grass, the trees, the cloth and the
## hair all whip the same way; and how far the rain slants in it.
@export_range(0.0, 3.0) var storm_wind: float = 3.0
@export var storm_rain_slant: float = 10.0

## How much cloud the sky has when it pours.
@export_range(0.0, 1.0) var storm_cloud: float = 1.0
## The sky's other settings when it pours, eased in with the rain: a low,
## heavy overcast, thinning now and then as it drifts, the moon no more than a
## glow lighting the cloud round it (#747).
@export var storm_sky: Dictionary[StringName, float] = {
	&"cover_patchiness": 0.3,
	&"streak_cover": 0.95,
	&"silver_lining": 0.6,
	&"glow_strength": 0.35,
	&"glow_through": 0.6,
	&"sun_strength": 0.4,
}
## How long [method beacon_out] takes to bring the storm on, in seconds.
@export var beacon_out_seconds: float = 20.0

## Moving air behind the two figures, for the ground wisps.
var keel: Vector4 = Vector4.ZERO
var blades: Vector4 = Vector4.ZERO
var since_catch: float = 5.0
var wake: Vector4 = Vector4.ZERO
var draw_point: Vector4 = Vector4.ZERO
var companion_wake: Vector4 = Vector4.ZERO
var sanctuary: Vector4 = Vector4.ZERO
## What the fog is drawing aside to show, and how far aside it has gone (0 to 1).
var parting: Vector4 = Vector4.ZERO

var _tweens: Dictionary[StringName, Tween] = {}
var _ready_done: bool = false
var _lightning: Lightning
var _after_strike: float = 2.0
## The scene's own fog and sky, put back on leaving.
var _environment: Environment = null
var _sky: ShaderMaterial = null
var _home: Dictionary[String, Variant] = {}
## Everything drawn under [member far_things], and its own transparency.
var _far: Array[GeometryInstance3D] = []
var _far_transparency: Array[float] = []
## Whether the storm's fog was showing, so its colour is handed back once.
var _fog_shown: bool = false
# How far the fog had closed round the camera, and shut the view, when it was
# last laid: the evening's own look goes back under it at those.
var _closing: float = 0.0
var _shut: float = 0.0
## How long the fog takes to close round the camera, or let go of it, however
## fast its front goes by. 0 keeps up with the front, for a cut.
var closing_seconds: float = 0.0
## Whether the edge of a clearing glows, as fog does with a light burning it back.
var clearing_burns: bool = true
# How much of that it may do now.
var _close_step: float = 0.0
## How far the camera is from where the fog comes from, as last looked.
var _camera_distance: float = 0.0
# The lantern spirits' lights, and how much they glowed in fog before the storm.
var _spirit_lights: Array[OmniLight3D] = []
var _spirit_glows: PackedFloat32Array = PackedFloat32Array()
var _spirits_found: bool = false
# The fog-coloured shell round the camera that ends the view when closed in.
var _shell: MeshInstance3D = null
var _shell_paint: StandardMaterial3D = null
var _folds: ShaderMaterial
# The wind and the rain's slant before the storm blew them up (NAN until then).
var _wind_was: float = NAN
var _slant_was: float = NAN


func _ready() -> void:
	add_to_group(GROUP)
	if weather != null:
		_lightning = weather.get_node_or_null(^"Lightning") as Lightning
		if _lightning != null:
			_lightning.struck.connect(_on_struck)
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
	if evening != null:
		# The evening writes its whole look again now and then: the overcast
		# goes back over it each time, so the sky never depends on what moved last.
		evening.applied.connect(_after_the_evening)
	_apply_night()
	_apply_rain()
	_apply_fog()


func _exit_tree() -> void:
	for dial: StringName in _tweens:
		if _tweens[dial] != null and _tweens[dial].is_valid():
			_tweens[dial].kill()
	if _ready_done:
		_put_back()


func _on_struck() -> void:
	_after_strike = 0.0


func _process(delta: float) -> void:
	_after_strike = minf(2.0, _after_strike + delta)
	_follow_with_catcher()
	if _shell != null and _shell.visible:
		_shell.global_position = _camera_at()
	_keep_the_rain_outdoors()
	if closing_seconds > 0.0:
		_close_step = delta / closing_seconds
		_apply_fog()
		_close_step = 0.0
	# The fog everywhere thickens as the front reaches the camera.
	if fog > 0.0:
		var eye: Vector3 = _camera_at()
		var seen_from: float = _distance_of(eye)
		if bank != null:
			var material: ShaderMaterial = bank.material as ShaderMaterial
			if material != null:
				material.set_shader_parameter(&"eye", eye)
				material.set_shader_parameter(&"sanctuary", sanctuary)
				material.set_shader_parameter(&"parting", parting)
				var flash: float = _lightning.brightness if _lightning else 0.0
				material.set_shader_parameter(&"flash", flash)
				if _folds != null and _shell.visible:
					_folds.set_shader_parameter(&"flash", flash)
					_folds.set_shader_parameter(&"sanctuary", sanctuary)
					_folds.set_shader_parameter(&"parting", parting)
					_folds.set_shader_parameter(&"after_strike", _after_strike)
					_folds.set_shader_parameter(&"keel", keel)
					_folds.set_shader_parameter(&"blades", blades)
					_folds.set_shader_parameter(&"since_catch", since_catch)
					_folds.set_shader_parameter(&"clearing",
							material.get_shader_parameter(&"beacon_front"))
					_folds.set_shader_parameter(&"burning", 1.0 if clearing_burns else 0.0)
		if absf(seen_from - _camera_distance) > 0.5:
			_camera_distance = seen_from
			_apply_fog()
	# Lamps or a cue can hand the evening back short of dusk: the night needs it.
	if night > 0.0 and evening != null and not evening.is_dusk() and not evening.is_easing():
		evening.snap_to(evening.dusk_step())


## Where the fog wall comes from: the beacon, or out to sea north of the
## island without one.
func fog_origin() -> Vector3:
	if beacon != null and beacon.is_inside_tree():
		return beacon.global_position
	return global_position + Vector3(0.0, 0.0, -120.0)


## How far from [method fog_origin] the front of the fog has come: closed in,
## it is past [member front_to] and deep over every lamp.
func fog_front() -> float:
	var furthest: float = -INF
	if evening != null:
		for lantern: Lantern in evening.lanterns():
			furthest = maxf(furthest, _distance_of(lantern.global_position))
	var closed: float = maxf(front_to, furthest + drown_depth)
	return lerpf(front_from, closed, smoothstep(0.0, 0.85, fog))


## The fog's colour as the night has it now.
func fog_tint() -> Color:
	return fog_colour.lerp(night_fog_colour, night)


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
	if _lightning != null:
		_lightning.strike()


## Brings every dial still easing to where it was going, at once: a skipped
## cutscene lands where it would have ended.
func finish_easing() -> void:
	for dial: StringName in _tweens.keys():
		var tween: Tween = _tweens[dial]
		if tween != null and tween.is_valid():
			tween.custom_step(1.0e6)
	settle()


## Says the dials are where a skipped scene leaves them, so what follows the
## weather slowly (the puddles) gets there at once too.
func settle() -> void:
	settled.emit()


## Whether any dial is still easing.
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
	_cover_the_sky_for_rain()
	_blow(rain)


# The evening has written its whole look again (a cue, an errand, the fog
# drowning a lamp): the overcast and the fog's colour go back over it, so
# neither depends on what moved last. Only the colours: laying the fog again
# would ask the evening to write its look once more.
func _after_the_evening() -> void:
	_cover_the_sky_for_rain()
	if not _ready_done or _environment == null or fog <= 0.0:
		return
	_environment.fog_light_color = _fog_light().lerp(closed_fog_light, _closing)
	_close_the_shell(_shut)


func _cover_the_sky_for_rain() -> void:
	if not _ready_done:
		return
	if _sky != null and _home.has("cloud_cover"):
		var cover: float = _home["cloud_cover"]
		_sky.set_shader_parameter(&"cloud_cover", lerpf(cover, storm_cloud, rain))
	_cover_the_sky(rain)


# Eases the sky's [member storm_sky] settings by [param amount] from the sky
# the evening has given the scene (dusk or night).
func _cover_the_sky(amount: float) -> void:
	if _sky == null:
		return
	for setting: StringName in storm_sky:
		var key: String = "sky:" + String(setting)
		# From the sky as the evening has it now (dusk or night), else the scene's own.
		var given: Variant = evening.written(key) if evening != null else null
		if typeof(given) == TYPE_FLOAT or _home.has(key):
			var was: float = given if typeof(given) == TYPE_FLOAT else _home[key]
			_sky.set_shader_parameter(setting, lerpf(was, storm_sky[setting], amount))


func _apply_fog() -> void:
	if not _ready_done:
		return
	# The bank comes in first; the fog everywhere thickens only as it arrives,
	# so the island is swallowed from the sea inwards rather than all at once.
	var arriving: float = smoothstep(0.0, 0.7, fog)
	var origin: Vector3 = fog_origin()
	var front: float = fog_front()
	if _camera_distance == 0.0:
		_camera_distance = _distance_of(_camera_at())
	var closing: float = smoothstep(-30.0, 30.0, front - _camera_distance) if fog > 0.0 else 0.0
	# The far distance is gone once the fog is all the way in, wherever you
	# stand: the front can stop short of the camera at the island's far side.
	var shut: float = maxf(closing, smoothstep(0.8, 1.0, fog))
	if closing_seconds > 0.0:
		# The first of it hides the most, so it gathers as it comes.
		closing = move_toward(_closing, closing, _close_step * (0.3 + 1.6 * _closing))
		shut = move_toward(_shut, shut, _close_step * (0.3 + 1.6 * _shut))
	if evening != null:
		evening.drown_lamps(origin, front if fog > 0.0 else -INF, drown_depth)
	if bank != null:
		var heading: Vector3 = _heading()
		bank.global_basis = Basis.looking_at(heading)
		bank.global_position = Vector3(origin.x, global_position.y + bank.size.y * 0.5 - bank_floor,
				origin.z) + heading * (front - bank.size.z * 0.5)
		bank.visible = fog > 0.0
	if wall != null:
		var facing: Vector3 = _heading()
		wall.global_basis = Basis.looking_at(facing)
		var quad: QuadMesh = wall.mesh as QuadMesh
		var half_height: float = quad.size.y * 0.5 if quad != null else 30.0
		wall.global_position = Vector3(origin.x, global_position.y + half_height, origin.z) \
				+ facing * front
		# Over the land real fog shows, and a flat sheet would cut the
		# island in two: the painted face is for the water.
		var shore: float = _shore()
		var showing: float = smoothstep(0.0, 0.15, fog) * (1.0 - closing) \
				* (1.0 - smoothstep(shore - 25.0, shore + 15.0, front))
		wall.visible = showing > 0.0
		var painted: ShaderMaterial = wall.material_override as ShaderMaterial
		if painted != null:
			painted.set_shader_parameter(&"thickness", showing)
			var tint: Color = fog_colour.lerp(night_wall, night)
			painted.set_shader_parameter(&"colour", tint)
			painted.set_shader_parameter(&"sunlit", tint.lightened(0.15))
		var bank_material: ShaderMaterial = bank.material as ShaderMaterial
		if bank_material != null:
			bank_material.set_shader_parameter(&"density", bank_density * smoothstep(0.0, 0.25, fog))
			bank_material.set_shader_parameter(&"albedo", fog_tint())
			bank_material.set_shader_parameter(&"night", night)
			bank_material.set_shader_parameter(&"emission", night_glow * night)
	if _environment == null:
		return
	var home_density: float = _home["fog_density"]
	var thick: float = lerpf(home_density, closed_depth_fog, closing * closing)
	_fade_far(maxf(night, arriving))
	if home != null:
		home.fog_floor = thick if fog > 0.0 else 0.0
		home.set_horizon(lerpf(1.0, night_horizon, night), shut, arriving)
	else:
		_environment.fog_density = thick
	_environment.volumetric_fog_enabled = fog > 0.0
	_glow_the_spirits(closing)
	# Closed in, the fog hides the sky as it hides the sea: no horizon between.
	var home_sky: float = _home["fog_sky_affect"]
	var home_height: float = _home["fog_height_density"]
	var home_aerial: float = _home["fog_aerial_perspective"]
	_environment.fog_sky_affect = lerpf(home_sky, 1.0, shut)
	_environment.fog_height_density = lerpf(home_height, 0.0, shut)
	_environment.fog_aerial_perspective = lerpf(home_aerial, 0.0, shut)
	_environment.volumetric_fog_length = lerpf(fog_reach, closed_fog_reach, closing) \
			if fog > 0.0 else _home["volumetric_fog_length"]
	_environment.volumetric_fog_density = closed_volume_fog * closing
	_environment.volumetric_fog_albedo = fog_tint()
	_environment.volumetric_fog_emission = night_glow * night
	# Before the fog comes in the evening's own fog colour stands, at any step.
	if fog > 0.0 or _fog_shown:
		_environment.fog_light_color = _fog_light().lerp(closed_fog_light, closing)
	_fog_shown = fog > 0.0
	_closing = closing
	_shut = shut
	_close_the_shell(shut)


# The murk's far side shown by [param amount]: 0 gone, 1 nothing beyond it.
func _close_the_shell(amount: float) -> void:
	if amount <= 0.0:
		if _shell != null:
			_shell.visible = false
		return
	if _shell == null:
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = closed_shell_reach
		ball.height = closed_shell_reach * 2.0
		_shell_paint = StandardMaterial3D.new()
		_shell_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shell_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shell_paint.cull_mode = BaseMaterial3D.CULL_FRONT
		# Just after the painted finish, which redraws the screen from a copy
		# taken before anything see-through, and before every other
		# see-through thing, as its centre is the camera's.
		_shell_paint.render_priority = PaintedPicture.FILTER_PRIORITY + 1
		ball.material = _shell_paint
		_shell = MeshInstance3D.new()
		_shell.name = "FogShell"
		_shell.mesh = ball
		_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shell.extra_cull_margin = closed_shell_reach
		add_child(_shell)
		var volume: ShaderMaterial = bank.material as ShaderMaterial if bank else null
		if volume != null:
			_folds = ShaderMaterial.new()
			_folds.shader = FOLDS
			_folds.render_priority = 4
			_folds.set_shader_parameter(&"bank_noise", volume.get_shader_parameter(&"billows"))
			_folds.set_shader_parameter(&"sea_level", global_position.y)
	if _folds != null:
		_shell.material_overlay = _folds if night > 0.0 else null
		_folds.set_shader_parameter(&"amount", amount * night)
	_shell.visible = true
	_shell.global_position = _camera_at()
	# The fog's own colour: however much fog covers it, it stays that colour.
	var colour: Color = _environment.fog_light_color if _environment != null else fog_tint()
	colour.a = amount
	_shell_paint.albedo_color = colour


# Level, from the fog's origin towards the island.
func _heading() -> Vector3:
	var origin: Vector3 = fog_origin()
	var toward: Vector3 = Vector3(global_position.x - origin.x, 0.0, global_position.z - origin.z)
	return toward.normalized() if toward.length() > 0.01 else Vector3.BACK


# How far from the fog's origin the island begins: a little short of its
# nearest lamp.
func _shore() -> float:
	var nearest: float = INF
	if evening != null:
		for lantern: Lantern in evening.lanterns():
			nearest = minf(nearest, _distance_of(lantern.global_position))
	return nearest - 15.0 if nearest < INF else _distance_of(global_position) * 0.6


# Level distance from the fog's origin to [param at].
func _distance_of(at: Vector3) -> float:
	var origin: Vector3 = fog_origin()
	return Vector2(at.x - origin.x, at.z - origin.z).length()


func _camera_at() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera.global_position if camera != null else global_position


# Fades the far ships and isles by [param gone] (0 as built, 1 not there).
func _fade_far(gone: float) -> void:
	for i: int in _far.size():
		if is_instance_valid(_far[i]):
			_far[i].transparency = lerpf(_far_transparency[i], 1.0, gone)


# The far fog's colour as the evening and the night have it, before the bank.
func _fog_light() -> Color:
	var key: String = "env:fog_light_color"
	# Whatever the evening wrote last, at whichever step it stands.
	var now: Variant = evening.written(key) if evening != null else null
	if typeof(now) == TYPE_COLOR:
		return now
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
		_home["fog_sky_affect"] = _environment.fog_sky_affect
		_home["fog_height_density"] = _environment.fog_height_density
		_home["fog_aerial_perspective"] = _environment.fog_aerial_perspective
	if _sky != null:
		var cover: Variant = _sky.get_shader_parameter(&"cloud_cover")
		if typeof(cover) == TYPE_FLOAT:
			_home["cloud_cover"] = cover
		for setting: StringName in storm_sky:
			var was: Variant = _sky.get_shader_parameter(setting)
			if was == null and _sky.shader != null:
				# Left at the shader's own default, which the material doesn't store.
				was = RenderingServer.shader_get_parameter_default(_sky.shader.get_rid(), setting)
			if typeof(was) == TYPE_FLOAT:
				_home["sky:" + String(setting)] = was


# The sky is shared with every scene that loads it, and the rain's wetness is
# a global: leave them as they were.
# The wind blown up towards [member storm_wind] by [param amount] (0 as it was).
func _blow(amount: float) -> void:
	var wind: WindModel = WindModel.shared
	if is_nan(_wind_was):
		if is_zero_approx(amount):
			return
		_wind_was = wind.target_strength
	wind.set_target(lerpf(_wind_was, maxf(_wind_was, storm_wind), amount), 3.0)
	var falling: RainEffect = weather.rain if weather != null else null
	if falling != null:
		if is_nan(_slant_was):
			_slant_was = falling.wind_speed
		falling.wind_speed = lerpf(_slant_was, maxf(_slant_was, storm_rain_slant), amount)


# The spirits' lights glow in the fog by [param closing] (0 as they were).
func _glow_the_spirits(closing: float) -> void:
	if not _spirits_found and is_inside_tree():
		_spirits_found = true
		for spirit: Node in get_tree().root.find_children("*", "LanternSpirit", true, false):
			var light: OmniLight3D = spirit.get_node_or_null(^"Light") as OmniLight3D
			if light != null:
				_spirit_lights.append(light)
				_spirit_glows.append(light.light_volumetric_fog_energy)
	for i: int in _spirit_lights.size():
		if is_instance_valid(_spirit_lights[i]):
			_spirit_lights[i].light_volumetric_fog_energy = lerpf(_spirit_glows[i],
					maxf(_spirit_glows[i], spirit_fog_glow), closing)


func _put_back() -> void:
	# Lighting the lamps again below re-applies the evening; it must not cover
	# the sky for the rain again once the sky is put back.
	if evening != null and is_instance_valid(evening) \
			and evening.applied.is_connected(_after_the_evening):
		evening.applied.disconnect(_after_the_evening)
	if _sky != null and _home.has("cloud_cover"):
		_sky.set_shader_parameter(&"cloud_cover", _home["cloud_cover"])
	_cover_the_sky(0.0)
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
		_environment.fog_sky_affect = _home["fog_sky_affect"]
		_environment.fog_height_density = _home["fog_height_density"]
		_environment.fog_aerial_perspective = _home["fog_aerial_perspective"]
	_fade_far(0.0)
	_glow_the_spirits(0.0)
	if _shell != null:
		_shell.visible = false
	if not is_nan(_wind_was):
		_blow(0.0)
	if evening != null and is_instance_valid(evening):
		evening.drown_lamps(Vector3.ZERO, -INF, drown_depth)
	if not is_zero_approx(rain):
		RenderingServer.global_shader_parameter_set(Weather.WETNESS, 0.0)
