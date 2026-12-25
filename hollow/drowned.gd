class_name DrownedPlace
extends Node3D
## Where the Hollow takes you when it has looked at you: Nell's front door,
## just out of reach over black water, past a ring of lamps. Something wears its
## face beneath.
##
## It carries its own air, given to the player's camera by [method enter], so it
## can stand in the same world as the island and share none of its weather.

const Hollow = preload("res://hollow/hollow.gd")
const PARTS: PackedScene = preload("res://hollow/hollow.glb")
const Splash = preload("res://hollow/splash.gd")
const WATER: Shader = preload("res://hollow/black_water.gdshader")
const FACE: Shader = preload("res://hollow/under_face.gdshader")
const FOG: Shader = preload("res://hollow/fog_wall.gdshader")
const LAMPS: Array[PackedScene] = [
	preload("res://assets/placeholder/grave/dead_lantern_onion.glb"),
	preload("res://assets/placeholder/grave/dead_lantern_hexagon.glb"),
	preload("res://assets/placeholder/grave/dead_lantern_tall.glb"),
]
const FOG_DREAD: AudioStreamOggVorbis = preload("res://assets/audio/grave/fog_dread.ogg")
const DEEP_DREAD: AudioStreamOggVorbis = preload("res://assets/audio/grave/deep_dread.ogg")
const HEART: AudioStreamOggVorbis = preload("res://assets/audio/grave/heart.ogg")
const KNOCK: AudioStream = preload("res://assets/audio/combat/impactWood_light_000.ogg")
const STIR: AudioStream = preload("res://assets/audio/grave/stir.ogg")
const FLAME: Color = Color("ff9a45")
## How far out the lamps stand, in metres, and how far you can walk.
const RING: float = 12.0
const EDGE: float = 11.2
const LAMP_COUNT: int = 9
## How far to one side it first shows itself: one eye, and not the rest.
const ASIDE: float = 7.0
## Where Nell's door stands: past the lamps, seen and never reached.
const DOOR: Vector3 = Vector3(0.0, 0.0, -14.2)
const DOOR_SCENE: PackedScene = preload("res://scenes/prototype/dressing/nells_front_door.tscn")
## The other doors: how far out they come to rest, how far off they start, and
## the gaps between the lamps they stand in, counted round from Nell's.
const DOORS_AT: float = 13.1
const DOORS_FROM: float = 25.0
const DOOR_GAPS: Array[int] = [2, 4, 5, 7]
## What shows round the edge of a door it is behind.
const COLD: Color = Color("aebfd0")
## How plain the face is while it only waits, and when it rises.
const DOUBT: float = 0.07
const RISEN: float = 1.0
## How much of that is ever let through: it is something you are not sure you saw.
const FAINT: float = 0.15
## How far down the bottom is: under all of the face, however it lies.
const BED: float = 60.0
const STRIDE: float = 0.72
## How far the lens moves over while you are locked on.
const SIDESTEP: float = 0.55
## A lamp nearer the lens than this would only be in the way, so it isn't drawn.
const CROWDED: float = 3.0
## Seconds the face shows itself for when the mask is cut.
const FLINCH: float = 1.8
## What is under the water or lies on it, left out of the picture the mirror takes.
const UNDER_LAYER: int = 19
## What the lamps are made of, which their own light would only burn white.
const LAMP_LAYER: int = 17
## The mirror's size, as a share of the screen's.
const MIRROR_SIZE: float = 0.6
## The fog's colour with most of the lamps lit, and with one.
const DUSK: Color = Color(0.09, 0.08, 0.13)
const DARK: Color = Color(0.035, 0.032, 0.055)
## How many blows the water can still be showing at once: black_water.gdshader has as many.
const SHOCKS: int = 4
## How fast the swell goes out, in metres a second, and how long a lamp gutters as it passes.
const SWELL: float = 8.0
const GUTTER: float = 0.55
## How heavy a blow has to be for a controller to feel it.
const HEAVY: float = 0.6

## The air here: near-black, and closing in.
@export var air: Environment

@export_group("The face below")
## How many times larger than the Hollow's mask it is: too big to take in, but not
## so big that you can't see what's done to it.
@export var face_scale: float = 46.0
## How far below the water it lies, how far ahead of you, and how far it's tipped up to
## see you, in radians.
@export var face_depth: float = 11.0
@export var face_ahead: float = 15.5
@export var face_tip: float = 0.8

var _player: Player3D
var _foe: Node3D
var _spirit: LanternSpirit
var _focus_was: Vector2
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _field: NoiseTexture2D = NoiseTexture2D.new()
var _water: ShaderMaterial = ShaderMaterial.new()
var _face: Node3D = Node3D.new()
var _bone: ShaderMaterial = ShaderMaterial.new()
var _mirror: SubViewport = SubViewport.new()
var _mirror_eye: Camera3D = Camera3D.new()
var _mirror_air: Environment
var _folds: Array[ShaderMaterial] = []
var _halos: Array[StandardMaterial3D] = []
var _aside: float = ASIDE
var _treads: PackedVector4Array = []
var _next_tread: int = 0
# Where blows have come down, what each threw up, and which is next to be used again.
var _shocks: PackedVector4Array = []
var _splashes: Array[Splash] = []
var _next_shock: int = 0
var _last_step: Dictionary[Node3D, Vector3] = {}
var _lights: Array[OmniLight3D] = []
var _glasses: Array[StandardMaterial3D] = []
var _lit: Array[float] = []
var _way: Vector3 = Vector3.FORWARD
var _shown: float = DOUBT
# How hard it still feels the last cut, and how hurt it was by then.
var _struck: float = 0.0
var _hurt: int = 0
var _posts: Array[Node3D] = []
var _rising: Tween
var _doors: Array[Node3D] = []
var _cracks: Array[StandardMaterial3D] = []
var _spills: Array[OmniLight3D] = []
var _leaves: Array[Node3D] = []
var _knocks: Array[AudioStreamPlayer3D] = []
var _home_leaf: Node3D
var _bed: StandardMaterial3D = StandardMaterial3D.new()
var _home_glow: StandardMaterial3D
var _home_light: OmniLight3D
var _doors_out: float = DOORS_FROM
var _gliding: Tween
var _burning: Tween
## How far everything has hushed for a blow about to fall, from 0 to 1.
var _hush: float = 0.0
var _heart: AudioStreamPlayer
var _shoulder: Marker3D = Marker3D.new()
var _time: float = 0.0
var _drone: AudioStreamPlayer
var _deep: AudioStreamPlayer
var _groan: AudioStreamPlayer
var _next_groan: float = 9.0


func _ready() -> void:
	_random.seed = 876
	air = air.duplicate() as Environment
	add_child(_shoulder)
	# After the camera has moved, or the mirror is always a frame behind.
	process_priority = 100
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	_field.seamless = true
	_field.width = 512
	_field.height = 512
	_field.generate_mipmaps = true
	_field.noise = noise
	_make_mirror()
	_make_water()
	for i: int in SHOCKS:
		var splash: Splash = Splash.new()
		splash.prepare(_field)
		add_child(splash)
		_splashes.append(splash)
	_make_face()
	_make_door()
	for i: int in DOOR_GAPS.size():
		_make_other_door()
	_place_doors(DOORS_FROM)
	for i: int in LAMP_COUNT:
		_make_lamp(i)
	_make_fingers()
	_make_fog()
	_drone = _voice(FOG_DREAD, true)
	_deep = _voice(DEEP_DREAD, true)
	_groan = _voice(STIR, false)
	_heart = _voice(HEART, true)
	set_process(false)
	set_physics_process(false)


## Brings [param player] into this air, with [param foe] to tread beside them.
func enter(player: Player3D, foe: Node3D = null) -> void:
	_player = player
	_foe = foe
	if foe is Hollow and not (foe as Hollow).came_down.is_connected(_on_came_down):
		(foe as Hollow).came_down.connect(_on_came_down)
	for splash: Splash in _splashes:
		splash.rehearse(global_position)
	_last_step.clear()
	_look_up(1000.0)
	_player.camera_rig.camera.environment = air
	# From one side of the lamps to the other is further than a duel usually is.
	var focus: LockOn = _player.get_node(^"LockOn") as LockOn
	_focus_was = Vector2(focus.reach, focus.release_distance)
	focus.reach = 14.0
	focus.release_distance = 24.0
	_spirit = _player.get_node_or_null(^"LanternSpirit") as LanternSpirit
	if _spirit != null:
		_spirit.hold_at(_shoulder)
	_drone.play()
	_deep.play()
	_drone.volume_db = -60.0
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_aside = ASIDE
	set_process(true)
	set_physics_process(true)
	rise(1.5)


## Gives the player's camera back to the world.
func leave() -> void:
	if is_instance_valid(_player):
		_player.camera_rig.camera.environment = null
		_player.camera_rig.camera.h_offset = 0.0
		var focus: LockOn = _player.get_node(^"LockOn") as LockOn
		focus.reach = _focus_was.x
		focus.release_distance = _focus_was.y
	if is_instance_valid(_spirit):
		_spirit.let_go()
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for sound: AudioStreamPlayer in [_drone, _deep, _groan, _heart]:
		sound.stop()
	if is_instance_valid(_foe) and _foe is Hollow \
			and (_foe as Hollow).came_down.is_connected(_on_came_down):
		(_foe as Hollow).came_down.disconnect(_on_came_down)
	set_process(false)
	set_physics_process(false)


func _exit_tree() -> void:
	if is_processing():
		leave()


func _process(delta: float) -> void:
	_time += delta
	for i: int in _treads.size():
		_treads[i].z += delta
	_tread(_player, 1.0)
	if is_instance_valid(_foe):
		_tread(_foe, 1.5)
	_water.set_shader_parameter(&"treads", _treads)
	for i: int in _shocks.size():
		_shocks[i].z += delta
	_water.set_shader_parameter(&"shocks", _shocks)
	# Locked on, you stand to one side of the picture, and what you face has the middle.
	var own: Camera3D = _player.camera_rig.camera
	own.h_offset = lerpf(own.h_offset, SIDESTEP if _player.lock_target != null else 0.0,
			1.0 - exp(-delta * 4.0))
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	for post: Node3D in _posts:
		post.visible = post.global_position.distance_to(eye - Vector3.UP * 1.2) > CROWDED
	_look_up(delta)
	_reflect()
	if not is_instance_valid(_foe):
		_water.set_shader_parameter(&"gathered", 0.0)
	elif _foe is Hollow:
		var mark: Dictionary[StringName, Variant] = (_foe as Hollow).mark()
		for part: StringName in mark:
			_water.set_shader_parameter(part, mark[part])
	for i: int in _lights.size():
		_lights[i].light_energy = (3.0 + 0.35 * sin(_time * 1.7 + i * 2.1) * sin(_time * 0.9 + i)) \
				* _lit[i] * _guttering(_posts[i].global_position)
		_halos[i].albedo_color.a = 0.2 * _lights[i].light_energy / 3.0
	# Just before a blow the drone stops, and what is under you looks away.
	var foe: Crab = null
	if is_instance_valid(_foe):
		foe = _foe as Crab
	# What is done to the one is done to the other, and it shows itself as it feels it.
	_struck = move_toward(_struck, 0.0, delta / FLINCH)
	if foe != null:
		if foe.cycle.damage_taken > _hurt:
			_struck = 1.0
		_hurt = foe.cycle.damage_taken
		_bone.set_shader_parameter(&"struck", _struck * _struck)
		_bone.set_shader_parameter(&"crack", float(foe.cycle.damage_taken) / maxf(1.0, foe.cycle.health))
	var braced: bool = foe != null and foe.cycle.state == CrabCycle.State.WINDUP
	_hush = move_toward(_hush, 1.0 if braced else 0.0, delta * (4.0 if braced else 1.0))
	_drone.volume_db = move_toward(_drone.volume_db, -60.0 if braced else -8.0,
			delta * (150.0 if braced else 24.0))


## The face comes up out of the doubt, slowly, looks, and goes down again.
func rise(after: float = 0.0) -> void:
	if _rising != null:
		_rising.kill()
	_rising = create_tween()
	_rising.tween_interval(maxf(after, 0.01))
	_rising.tween_callback(func() -> void:
		_groan.pitch_scale = 0.5
		_groan.volume_db = -6.0
		_groan.play())
	_rising.tween_property(self, "_shown", RISEN, 5.0).set_trans(Tween.TRANS_SINE)
	_rising.tween_interval(3.0)
	_rising.tween_property(self, "_shown", DOUBT, 6.0).set_trans(Tween.TRANS_SINE)
	# From then on, all of it.
	_rising.tween_callback(func() -> void: _aside = 0.0)


## The mask has fallen, so the face below breaks up with it, until there's nothing there.
func shatter() -> void:
	if _rising != null:
		_rising.kill()
	_aside = 0.0
	_bone.set_shader_parameter(&"crack", 1.0)
	_groan.pitch_scale = 0.42
	_groan.volume_db = -3.0
	_groan.play()
	_rising = create_tween()
	_rising.tween_property(self, "_shown", RISEN, 1.1).set_trans(Tween.TRANS_SINE)
	_rising.tween_interval(0.7)
	_rising.tween_method(func(gone: float) -> void:
		_bone.set_shader_parameter(&"erosion", gone), 0.0, 1.0, 4.2)
	_rising.tween_callback(_face.hide)


## Leaves [param count] lamps burning, the rest going out over [param seconds].
## The dark comes in as they go, and the last one reaches further.
func leave_lit(count: int, seconds: float = 1.6) -> void:
	if _burning != null:
		_burning.kill()
	_burning = create_tween().set_parallel()
	var change: Tween = _burning
	for i: int in _lights.size():
		var on: float = 1.0 if i < count else 0.0
		change.tween_method(_burn.bind(i), _lit[i], on, seconds)
		_lights[i].omni_range = 12.0 if count == 1 and i == 0 else 7.5
	change.tween_method(_darken, air.fog_light_color, DARK if count == 1 else DUSK, seconds)
	change.tween_property(air, "ambient_light_energy",
			lerpf(0.2, 0.42, float(count) / _lights.size()), seconds)


## Doors come in out of the fog and stand among the lamps, or go back to it.
func gather_doors(here: bool, seconds: float = 4.0) -> void:
	if _gliding != null:
		_gliding.kill()
	_gliding = create_tween()
	_gliding.tween_method(_place_doors, _doors_out, DOORS_AT if here else DOORS_FROM, seconds) \
			.set_trans(Tween.TRANS_SINE)


## Something knocks three times behind door [param which], and a cold light
## comes up round the edge of it and goes again.
func knock(which: int) -> void:
	var crack: StandardMaterial3D = _cracks[which]
	var light: Tween = create_tween()
	light.tween_property(crack, "emission_energy_multiplier", 2.2, 0.5)
	light.parallel().tween_property(_spills[which], "light_energy", 1.6, 0.5)
	# On the last knock it comes ajar, and there is nothing behind it.
	light.tween_property(_leaves[which], "rotation:y", PI - 0.75, 0.55).set_delay(0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	light.tween_interval(1.2)
	light.tween_property(crack, "emission_energy_multiplier", 0.0, 1.2)
	light.parallel().tween_property(_spills[which], "light_energy", 0.0, 1.2)
	light.parallel().tween_property(_leaves[which], "rotation:y", PI, 1.2)
	var raps: Tween = create_tween()
	for i: int in 3:
		raps.tween_callback(_knocks[which].play)
		raps.tween_interval(0.42)


func door_count() -> int:
	return _doors.size()


## Where whatever is behind door [param which] steps out.
func doorstep(which: int) -> Vector3:
	return to_global(_door_way(which) * (EDGE - 0.4))


## Nell's own door opens, and the kitchen's light comes out over the water.
func open_the_door(seconds: float) -> void:
	var swing: Tween = create_tween().set_parallel()
	swing.tween_property(_home_leaf, "rotation:y", PI - 1.75, seconds) \
			.set_trans(Tween.TRANS_SINE)
	swing.tween_property(_home_glow, "emission_energy_multiplier", 1.9, seconds)
	swing.tween_property(_home_light, "light_energy", 5.0, seconds)
	swing.tween_property(_home_light, "omni_range", 13.0, seconds)


## A heartbeat, for the end of it.
func beat(on: bool) -> void:
	if on and not _heart.playing:
		_heart.volume_db = -9.0
		_heart.play()
	elif not on:
		_heart.stop()


func _door_way(which: int) -> Vector3:
	var angle: float = -PI * 0.5 + TAU * DOOR_GAPS[which] / LAMP_COUNT
	return Vector3(cos(angle), 0, sin(angle))


func _place_doors(out: float) -> void:
	_doors_out = out
	for i: int in _doors.size():
		var way: Vector3 = _door_way(i)
		var turn: Basis = Basis(Vector3.UP, atan2(-way.x, -way.z))
		_doors[i].transform = Transform3D(turn, way * out)
		_doors[i].visible = out < DOORS_FROM - 0.1
		_knocks[i].position = way * out + Vector3.UP * 1.2


func _burn(strength: float, i: int) -> void:
	_lit[i] = strength
	_glasses[i].emission_energy_multiplier = 4.0 * strength
	_glasses[i].albedo_color = Color("14131a").lerp(FLAME, strength)


# The lamps are as far as anyone goes. A limit and not a wall, or the camera
# would be pushed off it into your back.
func _physics_process(_delta: float) -> void:
	var walkers: Array[Node3D] = [_player]
	if is_instance_valid(_foe):
		walkers.append(_foe)
	for walker: Node3D in walkers:
		var out_from: Vector3 = walker.global_position - global_position
		out_from.y = 0.0
		var over: float = out_from.length() - EDGE
		if over > 0.0:
			walker.global_position -= out_from.normalized() * over


# It lies ahead of wherever you look, and is always a little late: turn round,
# and it is still arriving.
func _look_up(delta: float) -> void:
	var eye: Vector3 = to_local(_player.global_position)
	var ahead: Vector3 = -_player.camera_rig.camera.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.05 else Vector3.FORWARD
	var settle: float = 1.0 - exp(-delta * 0.38)
	_way = _way.slerp(ahead, settle).normalized() if _way.dot(ahead) > -0.98 \
			else _way.rotated(Vector3.UP, 0.05)
	var under: Vector3 = Vector3(eye.x, 0.0, eye.z) + _way * face_ahead \
			+ _way.cross(Vector3.UP) * _aside
	under.y = -face_depth + 0.8 * sin(_time * 0.21) + 2.0 * (_shown - DOUBT)
	_face.position = _face.position.lerp(under, settle)
	var gaze: Vector3 = Vector3.UP * cos(face_tip) - _way * sin(face_tip)
	_face.basis = Basis.looking_at(gaze, _way).rotated(Vector3.UP, 0.09 * sin(_time * 0.13))
	_bone.set_shader_parameter(&"shown", maxf(_shown * FAINT * (1.0 - 0.6 * _hush), 0.12 * _struck))
	_deep.volume_db = lerpf(-30.0, -12.0, _shown)
	_next_groan -= delta
	if _next_groan <= 0.0 and _groan != null and not _groan.playing:
		_next_groan = _random.randf_range(15.0, 27.0)
		_groan.pitch_scale = _random.randf_range(0.5, 0.62)
		_groan.volume_db = -14.0
		_groan.play()
	# The lantern keeps to your shoulder here, out of the way of what you face.
	var facing: Vector3 = _player.facing
	_shoulder.global_position = _player.global_position + Vector3.UP * 1.45 \
			+ facing.cross(Vector3.UP) * -0.85 - facing * 0.15


# It comes down as hard on the water as it would have on you.
func _on_came_down(blow: HollowMove, at: Vector3) -> void:
	at.y = global_position.y
	_shocks[_next_shock] = Vector4(at.x, at.z, 0.0, blow.impact_weight)
	var way: Vector3 = -_foe.global_basis.z
	_splashes[_next_shock].burst(blow, at, atan2(-way.x, -way.z))
	_next_shock = (_next_shock + 1) % SHOCKS
	# One that hurt you has already thrown the camera back, away from it.
	if not (_foe as Hollow).drew_blood:
		_player.camera_rig.shake(blow.impact_shake)
	if blow.impact_weight >= HEAVY:
		HookLauncher.rumble(0.35, blow.impact_weight, 0.28)


# How much of a lamp's light is left as the swell of a blow goes by it, from 0 to 1.
func _guttering(lamp: Vector3) -> float:
	var left: float = 1.0
	for shock: Vector4 in _shocks:
		var late: float = shock.z - Vector2(lamp.x - shock.x, lamp.z - shock.y).length() / SWELL
		if late > 0.0 and late < GUTTER:
			var through: float = late / GUTTER
			left = minf(left, 1.0 - 0.75 * shock.w * sin(PI * sqrt(through)))
	return left


func _tread(walker: Node3D, weight: float) -> void:
	var at: Vector3 = walker.global_position
	var before: Vector3 = _last_step.get(walker, Vector3.INF)
	if before.is_finite() and LockOn.flat_distance(before, at) < STRIDE:
		return
	_last_step[walker] = at
	_treads[_next_tread] = Vector4(at.x, at.z, 0.0, weight)
	_next_tread = (_next_tread + 1) % _treads.size()


func _make_water() -> void:
	_treads.resize(12)
	_treads.fill(Vector4(0, 0, 99, 0))
	_shocks.resize(SHOCKS)
	_shocks.fill(Vector4(0, 0, 99, 0))
	_water.set_shader_parameter(&"shocks", _shocks)
	_water.shader = WATER
	_water.render_priority = -20
	_water.set_shader_parameter(&"field", _field)
	_water.set_shader_parameter(&"treads", _treads)
	_water.set_shader_parameter(&"mist", air.fog_light_color)
	_water.set_shader_parameter(&"mist_begin", air.fog_depth_begin)
	_water.set_shader_parameter(&"mist_end", air.fog_depth_end)
	_water.set_shader_parameter(&"mist_curve", air.fog_depth_curve)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(130, 130)
	plane.material = _water
	var surface: MeshInstance3D = _show(plane, self)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.layers = 1 << (UNDER_LAYER - 1)
	# The bottom. The water can be seen into, and there may be a whole island under it.
	var bed: PlaneMesh = PlaneMesh.new()
	bed.size = Vector2.ONE * 400.0
	_bed.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bed.disable_fog = true
	_bed.albedo_color = air.background_color
	bed.material = _bed
	var bottom: MeshInstance3D = _show(bed, self)
	bottom.position.y = -BED
	bottom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bottom.layers = 1 << (UNDER_LAYER - 1)
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(60, 1, 60)
	_solid(floor_box, Vector3(0, -0.5, 0))


func _make_face() -> void:
	add_child(_face)
	_face.position = Vector3(0, -face_depth, 0)
	_face.basis = Basis.looking_at(Vector3.UP, Vector3.BACK)
	_bone.shader = FACE
	_bone.set_shader_parameter(&"field", _field)
	var hollow: StandardMaterial3D = StandardMaterial3D.new()
	hollow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# The water's own dark, or its eyes would show before it does.
	hollow.albedo_color = Color(0.012, 0.013, 0.024)
	hollow.disable_fog = true
	var source: Node = PARTS.instantiate()
	for part: Node in source.find_children("*", "MeshInstance3D", true, false):
		if part.name in [&"Mask", &"Depth"]:
			var piece: MeshInstance3D = _show((part as MeshInstance3D).mesh, _face)
			piece.scale = Vector3.ONE * face_scale
			piece.layers = 1 << (UNDER_LAYER - 1)
			piece.material_override = _bone if part.name == &"Mask" else hollow
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.free()


# A camera as far under the water as yours is over it, for the water to show.
func _make_mirror() -> void:
	_mirror_air = air.duplicate() as Environment
	# Your own camera does these to the water as it draws it. Twice is too much.
	_mirror_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_mirror_air.glow_enabled = false
	_mirror.use_hdr_2d = true
	_mirror.msaa_3d = Viewport.MSAA_2X
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.positional_shadow_atlas_size = 0
	add_child(_mirror)
	_mirror_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mirror_eye.environment = _mirror_air
	_mirror_eye.cull_mask = 0xFFFFF & ~(1 << (UNDER_LAYER - 1)) & ~(1 << (LockArrow.LAYER - 1))
	_mirror.add_child(_mirror_eye)
	_mirror_eye.make_current()
	_water.set_shader_parameter(&"mirror", _mirror.get_texture())


func _reflect() -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null:
		return
	var window: Window = get_viewport() as Window
	var pixels: Vector2 = Vector2(window.size) if window != null \
			else get_viewport().get_visible_rect().size
	var wanted: Vector2i = Vector2i(pixels * MIRROR_SIZE).maxi(2)
	if _mirror.size != wanted:
		_mirror.size = wanted
	_mirror_eye.global_transform = mirrored(eye.global_transform, global_position.y)
	_mirror_eye.fov = eye.fov
	_mirror_eye.keep_aspect = eye.keep_aspect
	_mirror_eye.near = eye.near
	_mirror_eye.far = eye.far
	_mirror_air.background_color = air.background_color
	_mirror_air.fog_light_color = air.fog_light_color
	_mirror_air.ambient_light_energy = air.ambient_light_energy


## Where an eye at [param eye] is, in water lying at [param level]. Its picture is upside down,
## because a camera can't be turned inside out.
static func mirrored(eye: Transform3D, level: float) -> Transform3D:
	var flat: Vector3 = Vector3(1, -1, 1)
	return Transform3D(Basis(eye.basis.x * flat, -eye.basis.y * flat, eye.basis.z * flat),
			Vector3(eye.origin.x, 2.0 * level - eye.origin.y, eye.origin.z))


func _darken(colour: Color) -> void:
	air.background_color = colour
	air.fog_light_color = colour
	_bed.albedo_color = colour
	_water.set_shader_parameter(&"mist", colour)
	for folds: ShaderMaterial in _folds:
		folds.set_shader_parameter(&"mist", colour)
		folds.set_shader_parameter(&"pale", colour * 1.65)


func _make_door() -> void:
	var timber: StandardMaterial3D = _paint(Color("3d3029"), 0.9)
	var stone: StandardMaterial3D = _paint(Color("4b4a52"), 0.95)
	# The light of the kitchen behind it, all round the edges of the leaf.
	_home_glow = _glow(FLAME, 0.55)
	_home_leaf = _hang_door(self, DOOR, _home_glow, timber, stone)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = FLAME.lerp(Color("ff7a24"), 0.5)
	light.light_energy = 1.5
	light.light_specular = 0.0
	light.omni_range = 5.5
	add_child(light)
	light.position = DOOR + Vector3(0, 0.7, 0.9)
	_home_light = light


# The same door again, with nobody's kitchen behind it.
func _make_other_door() -> void:
	var timber: StandardMaterial3D = _paint(Color("23222b"), 0.95)
	var stone: StandardMaterial3D = _paint(Color("34343d"), 0.95)
	var crack: StandardMaterial3D = _glow(COLD, 0.0)
	crack.albedo_color = Color("08080c")
	var side: Node3D = Node3D.new()
	add_child(side)
	var leaf: Node3D = _hang_door(side, Vector3.ZERO, _paint(Color("030305"), 1.0), timber, stone)
	for part: Node in leaf.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = timber
	# Light finds its way round a door that doesn't fit, more in some places than in others.
	for strip: Array in [[-0.5, 1.55, 0.05, 1.1], [-0.505, 0.55, 0.07, 0.7], [0.5, 1.75, 0.06, 0.75],
			[0.5, 0.8, 0.045, 1.0], [-0.2, 2.2, 0.55, 0.045], [0.3, 2.195, 0.35, 0.06],
			[0.05, 0.15, 0.85, 0.06]]:
		var x: float = strip[0]
		var y: float = strip[1]
		var wide: float = strip[2]
		var tall: float = strip[3]
		_block(side, Vector3(x, y, 0.05), Vector3(wide, tall, 0.02), crack)
	var spill: OmniLight3D = OmniLight3D.new()
	spill.light_color = COLD
	spill.light_energy = 0.0
	spill.light_specular = 0.0
	spill.omni_range = 4.5
	side.add_child(spill)
	spill.position = Vector3(0, 0.6, 0.9)
	_spills.append(spill)
	_leaves.append(leaf)
	_doors.append(side)
	_cracks.append(crack)
	var rap: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	rap.stream = KNOCK
	rap.pitch_scale = 0.46
	rap.unit_size = 14.0
	rap.volume_db = 4.0
	if AudioServer.get_bus_index(&"SFX") >= 0:
		rap.bus = &"SFX"
	add_child(rap)
	_knocks.append(rap)


func _hang_door(side: Node3D, at: Vector3, behind: Material, timber: Material,
		stone: Material) -> Node3D:
	var leaf: Node3D = DOOR_SCENE.instantiate() as Node3D
	side.add_child(leaf)
	leaf.transform = Transform3D(Basis(Vector3.UP, PI), at + Vector3(0.5, 0.13, 0.0))
	_block(side, at + Vector3(0, 1.16, -0.05), Vector3(1.05, 2.16, 0.02), behind)
	for x: float in [-0.59, 0.59]:
		_block(side, at + Vector3(x, 1.16, 0), Vector3(0.19, 2.1, 0.22), timber)
	_block(side, at + Vector3(0, 2.28, 0), Vector3(1.5, 0.2, 0.26), timber)
	_block(side, at + Vector3(0, 0.06, 0.2), Vector3(1.5, 0.14, 0.75), stone)
	return leaf


func _make_lamp(i: int) -> void:
	var angle: float = -PI * 0.5 + TAU * (i + 0.5) / LAMP_COUNT + _random.randf_range(-0.09, 0.09)
	var at: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (RING + _random.randf_range(-0.3, 0.5))
	var lean: Basis = Basis(Vector3(sin(i * 2.3), 0, cos(i * 1.7)).normalized(),
			_random.randf_range(0.02, 0.11)) * Basis(Vector3.UP, angle)
	var iron: StandardMaterial3D = _paint(Color("201e25"), 0.55)
	var glow: StandardMaterial3D = _glow(FLAME, 4.0)
	_glasses.append(glow)
	_lit.append(1.0)
	var post: Node3D = Node3D.new()
	add_child(post)
	post.transform = Transform3D(lean, at)
	_posts.append(post)
	_block(post, Vector3(0, 0.85, 0), Vector3(0.075, 2.1, 0.075), iron)
	_block(post, Vector3(-0.2, 1.93, 0), Vector3(0.5, 0.05, 0.05), iron)
	var lamp: Node3D = LAMPS[i % LAMPS.size()].instantiate() as Node3D
	post.add_child(lamp)
	lamp.position = Vector3(-0.38, 1.5, 0)
	for glass: Node in lamp.find_children("Glass*", "MeshInstance3D", true, false):
		(glass as MeshInstance3D).material_override = glow
	for part: Node in lamp.find_children("*", "VisualInstance3D", true, false):
		(part as VisualInstance3D).layers = 1 << (LAMP_LAYER - 1)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = FLAME
	light.omni_range = 7.5
	light.light_specular = 0.0
	light.omni_attenuation = 1.3
	light.light_cull_mask &= ~(1 << (LAMP_LAYER - 1))
	add_child(light)
	light.position = at + lean * Vector3(-0.38, 1.5, 0)
	_lights.append(light)
	_make_halo(light.position)


# The fog round a lit lamp.
func _make_halo(at: Vector3) -> void:
	var fade: Gradient = Gradient.new()
	fade.offsets = [0.0, 0.18, 0.5, 1.0]
	fade.colors = [Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)]
	var disc: GradientTexture2D = GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.disable_fog = true
	paint.albedo_texture = disc
	paint.albedo_color = Color(FLAME, 0.2)
	paint.render_priority = 1
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = Vector2.ONE * 3.0
	sheet.material = paint
	var glow: MeshInstance3D = _show(sheet, self)
	glow.position = at
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halos.append(paint)


# Two hands, if you count them. Nobody is told to.
func _make_fingers() -> void:
	var skin: StandardMaterial3D = _paint(Color("0b0b12"), 1.0)
	var spread: Array[float] = [-0.86, -0.27, 0.0, 0.25, 0.49]
	var lengths: Array[float] = [0.5, 0.88, 1.0, 0.92, 0.7]
	for hand: int in 2:
		for i: int in 5:
			var way: float = 1.0 if hand == 0 else -1.0
			var angle: float = hand * PI + spread[i] * way + (0.2 if hand == 0 else -0.2)
			var out_from: Vector3 = Vector3(cos(angle), 0, sin(angle))
			var foot: Vector3 = out_from * (28.0 + (2.4 if i == 0 else 0.7 * absf(i - 2.0)))
			var size: float = lengths[i]
			var bones: Curve3D = Curve3D.new()
			for joint: Array in [[0.0, -3.0, 3.0], [3.4, 9.4 * size, 3.2], [1.2, 16.2 * size, 2.4],
					[-7.0, 17.4 * size, 2.0]]:
				var out: float = joint[0]
				var height: float = joint[1]
				var soft: float = joint[2]
				# Along the way it is going there: straighter in the bone, bent at the knuckle.
				var lean: Vector3 = (Vector3.UP if height < 12.0 * size
						else Vector3.UP * 0.6 - out_from if out > 0.0
						else -out_from - Vector3.UP * 0.7).normalized() * soft * size
				bones.add_point(foot + out_from * out + Vector3.UP * height, -lean, lean)
			var finger: MeshInstance3D = _show(_grow_finger(bones, lerpf(1.1, 1.45, size)), self)
			finger.material_override = skin


# One finger along [param bones]: it swells at its knuckles and thins to a nail.
func _grow_finger(bones: Curve3D, girth: float) -> ArrayMesh:
	const RINGS: int = 40
	const SIDES: int = 14
	var skin: SurfaceTool = SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length: float = bones.get_baked_length()
	var knuckles: Array[float] = [bones.get_closest_offset(bones.get_point_position(1)) / length,
		bones.get_closest_offset(bones.get_point_position(2)) / length]
	for ring: int in RINGS + 1:
		var along: float = float(ring) / RINGS
		var turn: Transform3D = bones.sample_baked_with_rotation(along * length, true)
		var thick: float = girth * lerpf(1.0, 0.6, along) * sqrt(1.0 - pow(along, 7.0))
		for knuckle: float in knuckles:
			thick *= 1.0 + 0.24 * exp(-pow((along - knuckle) / 0.045, 2.0))
		for side: int in SIDES + 1:
			var angle: float = TAU * side / SIDES
			# Tendons down the length of it, so it isn't a pipe.
			var rough: float = 1.0 + 0.05 * sin(angle * 3.0 + along * 5.0) + 0.03 * sin(angle * 5.0)
			skin.set_smooth_group(0)
			skin.add_vertex(turn * (Vector3(cos(angle), sin(angle), 0.0) * thick * rough))
	for ring: int in RINGS:
		for side: int in SIDES:
			var at: int = ring * (SIDES + 1) + side
			for corner: int in [0, SIDES + 1, 1, 1, SIDES + 1, SIDES + 2]:
				skin.add_index(at + corner)
	skin.generate_normals()
	return skin.commit()


func _make_fog() -> void:
	for i: int in 3:
		var folds: ShaderMaterial = ShaderMaterial.new()
		folds.shader = FOG
		folds.render_priority = -3 - i
		folds.set_shader_parameter(&"field", _field)
		folds.set_shader_parameter(&"mist", air.fog_light_color)
		folds.set_shader_parameter(&"drift", [0.006, -0.0042, 0.003][i])
		folds.set_shader_parameter(&"thick", [0.4, 0.55, 0.65][i])
		_folds.append(folds)
		var wall: CylinderMesh = CylinderMesh.new()
		wall.top_radius = [16.6, 18.0, 24.0][i]
		wall.bottom_radius = [15.8, 17.5, 24.0][i]
		wall.height = [3.4, 5.5, 10.0][i]
		wall.radial_segments = 48
		wall.cap_top = false
		wall.cap_bottom = false
		wall.material = folds
		var curtain: MeshInstance3D = _show(wall, self)
		curtain.position.y = wall.height * 0.5 - 0.05
		curtain.rotation.y = i * 2.0


func _solid(shape: Shape3D, at: Vector3, yaw: float = 0.0) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	body.position = at
	body.rotation.y = yaw


func _show(mesh: Mesh, parent: Node3D) -> MeshInstance3D:
	var shape: MeshInstance3D = MeshInstance3D.new()
	shape.mesh = mesh
	parent.add_child(shape)
	return shape


func _block(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	box.material = paint
	_show(box, parent).position = at


func _paint(colour: Color, roughness: float) -> StandardMaterial3D:
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = colour
	paint.roughness = roughness
	return paint


func _glow(colour: Color, energy: float) -> StandardMaterial3D:
	var paint: StandardMaterial3D = _paint(colour, 0.6)
	paint.emission_enabled = true
	paint.emission = colour
	paint.emission_energy_multiplier = energy
	return paint


func _voice(stream: AudioStream, loops: bool) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	if loops:
		(stream as AudioStreamOggVorbis).loop = true
	player.stream = stream
	if AudioServer.get_bus_index(&"SFX") >= 0:
		player.bus = &"SFX"
	add_child(player)
	return player
