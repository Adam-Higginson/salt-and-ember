class_name DrownedPlace
extends Node3D
## Where the Hollow takes you when it has looked at you: Nell's front door,
## just out of reach over black water, past a ring of lamps. Something wears its
## face beneath.
##
## It carries its own air, given to the player's camera by [method enter], so it
## can stand in the same world as the island and share none of its weather.

const PARTS: PackedScene = preload("res://hollow/hollow.glb")
const Sinew = preload("res://hollow/sinew.gd")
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
## How far below the water the face lies, how far ahead of you, and how far it
## is tipped up to see you.
const AHEAD: float = 19.0
const TIP: float = 0.7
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
const DEPTH: float = 8.6
## How many times larger than the Hollow's mask it is.
const FACE_SCALE: float = 36.0
const STRIDE: float = 0.72

## The air here: near-black, and closing in.
@export var air: Environment

var _player: Player3D
var _foe: Node3D
var _spirit: LanternSpirit
var _focus_was: Vector2
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _field: NoiseTexture2D = NoiseTexture2D.new()
var _water: ShaderMaterial = ShaderMaterial.new()
var _face: Node3D = Node3D.new()
var _bone: ShaderMaterial = ShaderMaterial.new()
var _treads: PackedVector4Array = []
var _next_tread: int = 0
var _last_step: Dictionary[Node3D, Vector3] = {}
var _lights: Array[OmniLight3D] = []
var _glasses: Array[Array] = []
var _lit: Array[float] = []
var _way: Vector3 = Vector3.FORWARD
var _shown: float = DOUBT
var _rising: Tween
var _doors: Array[Array] = []
var _cracks: Array[StandardMaterial3D] = []
var _knocks: Array[AudioStreamPlayer3D] = []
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
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	_field.seamless = true
	_field.width = 512
	_field.height = 512
	_field.generate_mipmaps = true
	_field.noise = noise
	_make_water()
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
	set_process(true)
	set_physics_process(true)
	rise(1.5)


## Gives the player's camera back to the world.
func leave() -> void:
	if is_instance_valid(_player):
		_player.camera_rig.camera.environment = null
		var focus: LockOn = _player.get_node(^"LockOn") as LockOn
		focus.reach = _focus_was.x
		focus.release_distance = _focus_was.y
	if is_instance_valid(_spirit):
		_spirit.let_go()
	for sound: AudioStreamPlayer in [_drone, _deep, _groan, _heart]:
		sound.stop()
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
	_look_up(delta)
	for i: int in _lights.size():
		_lights[i].light_energy = (3.0 + 0.35 * sin(_time * 1.7 + i * 2.1) * sin(_time * 0.9 + i)) \
				* _lit[i]
	# Just before a blow the drone stops, and what is under you looks away.
	var foe: Crab = null
	if is_instance_valid(_foe):
		foe = _foe as Crab
	var braced: bool = foe != null and foe.cycle.state == CrabCycle.State.WINDUP
	_hush = move_toward(_hush, 1.0 if braced else 0.0, delta * (4.0 if braced else 1.0))
	_drone.volume_db = move_toward(_drone.volume_db, -60.0 if braced else -8.0,
			delta * (150.0 if braced else 24.0))


## The face comes up out of the doubt, slowly, looks, and goes down again; or
## with [param for_good], down until there is nothing there.
func rise(after: float = 0.0, for_good: bool = false) -> void:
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
	_rising.tween_property(self, "_shown", 0.0 if for_good else DOUBT, 6.0).set_trans(Tween.TRANS_SINE)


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
	light.tween_property(crack, "emission_energy_multiplier", 1.6, 0.7)
	light.tween_interval(1.4)
	light.tween_property(crack, "emission_energy_multiplier", 0.0, 1.2)
	var raps: Tween = create_tween()
	for i: int in 3:
		raps.tween_callback(_knocks[which].play)
		raps.tween_interval(0.42)


func door_count() -> int:
	return _doors.size()


## Where whatever is behind door [param which] steps out.
func doorstep(which: int) -> Vector3:
	return to_global(_door_way(which) * (EDGE - 0.4))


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
		for half: int in 2:
			var side: Node3D = _doors[i][half]
			side.transform = Transform3D(turn.scaled_local(Vector3(1, 1 if half == 0 else -1, 1)),
					way * out)
			side.visible = out < DOORS_FROM - 0.1
		_knocks[i].position = way * out + Vector3.UP * 1.2


func _burn(strength: float, i: int) -> void:
	_lit[i] = strength
	for paint: StandardMaterial3D in _glasses[i]:
		var full: float = paint.get_meta(&"full")
		paint.emission_energy_multiplier = full * strength
		paint.albedo_color = Color("14131a").lerp(FLAME, strength)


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
	var under: Vector3 = Vector3(eye.x, 0.0, eye.z) + _way * AHEAD
	under.y = -DEPTH + 0.5 * sin(_time * 0.21) + 0.7 * (_shown - DOUBT)
	_face.position = _face.position.lerp(under, settle)
	var gaze: Vector3 = Vector3.UP * cos(TIP) - _way * sin(TIP)
	_face.basis = Basis.looking_at(gaze, _way).rotated(Vector3.UP, 0.09 * sin(_time * 0.13))
	_bone.set_shader_parameter(&"shown", _shown * (1.0 - 0.6 * _hush))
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
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(60, 1, 60)
	_solid(floor_box, Vector3(0, -0.5, 0))


func _make_face() -> void:
	add_child(_face)
	_face.position = Vector3(0, -DEPTH, 0)
	_face.basis = Basis.looking_at(Vector3.UP, Vector3.BACK)
	_bone.shader = FACE
	_bone.set_shader_parameter(&"field", _field)
	var hollow: StandardMaterial3D = StandardMaterial3D.new()
	hollow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hollow.albedo_color = Color.BLACK
	hollow.disable_fog = true
	var source: Node = PARTS.instantiate()
	for part: Node in source.find_children("*", "MeshInstance3D", true, false):
		if part.name in [&"Mask", &"Depth"]:
			var piece: MeshInstance3D = _show((part as MeshInstance3D).mesh, _face)
			piece.scale = Vector3.ONE * FACE_SCALE
			piece.material_override = _bone if part.name == &"Mask" else hollow
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.free()


# Everything that stands on the water stands under it too, upside down: a
# mirror for the price of the same few shapes again.
func _stand() -> Array[Node3D]:
	var above: Node3D = Node3D.new()
	var below: Node3D = Node3D.new()
	add_child(above)
	add_child(below)
	below.scale = Vector3(1, -1, 1)
	return [above, below]


func _make_door() -> void:
	var timber: StandardMaterial3D = _paint(Color("3d3029"), 0.9)
	var stone: StandardMaterial3D = _paint(Color("4b4a52"), 0.95)
	var sides: Array[Node3D] = _stand()
	for i: int in 2:
		# The light of the kitchen behind it, all round the edges of the leaf.
		_hang_door(sides[i], DOOR, _glow(FLAME, 1.3 if i == 0 else 0.6), timber, stone)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = FLAME
	light.light_energy = 1.5
	light.light_specular = 0.0
	light.omni_range = 5.5
	add_child(light)
	light.position = DOOR + Vector3(0, 0.7, 0.9)


# The same door again, with nobody's kitchen behind it.
func _make_other_door() -> void:
	var timber: StandardMaterial3D = _paint(Color("23222b"), 0.95)
	var stone: StandardMaterial3D = _paint(Color("34343d"), 0.95)
	var crack: StandardMaterial3D = _glow(COLD, 0.0)
	crack.albedo_color = Color("08080c")
	var sides: Array[Node3D] = _stand()
	for side: Node3D in sides:
		_hang_door(side, Vector3.ZERO, crack, timber, stone)
		for part: Node in side.get_child(0).find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_override = timber
	_doors.append(sides)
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
		stone: Material) -> void:
	var leaf: Node3D = DOOR_SCENE.instantiate() as Node3D
	side.add_child(leaf)
	leaf.transform = Transform3D(Basis(Vector3.UP, PI), at + Vector3(0.5, 0.13, 0.0))
	_block(side, at + Vector3(0, 1.16, -0.05), Vector3(1.05, 2.16, 0.02), behind)
	for x: float in [-0.59, 0.59]:
		_block(side, at + Vector3(x, 1.16, 0), Vector3(0.19, 2.1, 0.22), timber)
	_block(side, at + Vector3(0, 2.28, 0), Vector3(1.5, 0.2, 0.26), timber)
	_block(side, at + Vector3(0, 0.06, 0.2), Vector3(1.5, 0.14, 0.75), stone)


func _make_lamp(i: int) -> void:
	var angle: float = -PI * 0.5 + TAU * (i + 0.5) / LAMP_COUNT + _random.randf_range(-0.09, 0.09)
	var at: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (RING + _random.randf_range(-0.3, 0.5))
	var lean: Basis = Basis(Vector3(sin(i * 2.3), 0, cos(i * 1.7)).normalized(),
			_random.randf_range(0.02, 0.11)) * Basis(Vector3.UP, angle)
	var iron: StandardMaterial3D = _paint(Color("201e25"), 0.55)
	var glow: Array[StandardMaterial3D] = [_glow(FLAME, 4.0), _glow(FLAME, 1.5)]
	for paint: StandardMaterial3D in glow:
		paint.set_meta(&"full", paint.emission_energy_multiplier)
	_glasses.append(glow)
	_lit.append(1.0)
	var sides: Array[Node3D] = _stand()
	for half: int in 2:
		var side: Node3D = sides[half]
		var post: Node3D = Node3D.new()
		side.add_child(post)
		post.transform = Transform3D(lean, at)
		_block(post, Vector3(0, 0.95, 0), Vector3(0.075, 1.9, 0.075), iron)
		_block(post, Vector3(-0.2, 1.93, 0), Vector3(0.5, 0.05, 0.05), iron)
		var lamp: Node3D = LAMPS[i % LAMPS.size()].instantiate() as Node3D
		post.add_child(lamp)
		lamp.position = Vector3(-0.38, 1.5, 0)
		for glass: Node in lamp.find_children("Glass*", "MeshInstance3D", true, false):
			(glass as MeshInstance3D).material_override = glow[half]
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = FLAME
	light.omni_range = 7.5
	light.light_specular = 0.0
	light.omni_attenuation = 1.3
	add_child(light)
	light.position = at + lean * Vector3(-0.38, 1.5, 0)
	_lights.append(light)


# Two hands, if you count them. Nobody is told to.
func _make_fingers() -> void:
	var skin: StandardMaterial3D = _paint(Color("0b0b12"), 1.0)
	var bone: ArrayMesh = Sinew.sculpt([1.12, 0.92, 0.74, 0.7, 0.76, 0.95, 1.15], 0.4, 0.06)
	var tip: ArrayMesh = Sinew.sculpt([1.1, 0.86, 0.78, 0.55, 0.05], 0.17, 0.2)
	var spread: Array[float] = [-0.86, -0.27, 0.0, 0.25, 0.49]
	var lengths: Array[float] = [0.5, 0.88, 1.0, 0.92, 0.7]
	for hand: int in 2:
		for i: int in 5:
			var way: float = 1.0 if hand == 0 else -1.0
			var angle: float = hand * PI + spread[i] * way + (0.2 if hand == 0 else -0.2)
			var out_from: Vector3 = Vector3(cos(angle), 0, sin(angle))
			var foot: Vector3 = out_from * (19.0 + (1.6 if i == 0 else 0.7 * absf(i - 2.0)))
			var size: float = lengths[i]
			var joints: Array[Vector3] = [foot + Vector3.DOWN * 1.5,
				foot + out_from * 1.7 + Vector3.UP * 3.6 * size,
				foot + out_from * 0.4 + Vector3.UP * 6.4 * size,
				foot - out_from * 3.3 + Vector3.UP * 6.7 * size]
			for joint: int in 3:
				var run: Vector3 = joints[joint + 1] - joints[joint]
				var piece: MeshInstance3D = _show(tip if joint == 2 else bone, self)
				piece.material_override = skin
				var girth: float = [0.78, 0.66, 0.56][joint] * lerpf(0.75, 1.0, size)
				piece.transform = Transform3D(Basis(Quaternion(Vector3.UP, run.normalized())) \
						.scaled_local(Vector3(girth, run.length() * 0.53, girth)),
						joints[joint].lerp(joints[joint + 1], 0.5))


func _make_fog() -> void:
	for i: int in 3:
		var folds: ShaderMaterial = ShaderMaterial.new()
		folds.shader = FOG
		folds.render_priority = -3 - i
		folds.set_shader_parameter(&"field", _field)
		folds.set_shader_parameter(&"mist", air.fog_light_color)
		folds.set_shader_parameter(&"drift", [0.006, -0.0042, 0.003][i])
		folds.set_shader_parameter(&"thick", [0.55, 0.75, 0.85][i])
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
