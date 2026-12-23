class_name DrownedPlace
extends Node3D
## Where the Hollow takes you when it has looked at you: Nell's front door,
## alone on black water, in a ring of lamps. Something wears its face beneath.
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
const STIR: AudioStream = preload("res://assets/audio/grave/stir.ogg")
const FLAME: Color = Color("ff9a45")
## How far out the lamps stand, in metres, and how far you can walk.
const RING: float = 12.0
const EDGE: float = 11.2
const LAMP_COUNT: int = 9
## How far below the water the face lies.
const DEPTH: float = 11.0
## How many times larger than the Hollow's mask it is.
const FACE_SCALE: float = 42.0
const STRIDE: float = 0.72

## The air here: near-black, and closing in.
@export var air: Environment

var _player: Player3D
var _foe: Node3D
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _field: NoiseTexture2D = NoiseTexture2D.new()
var _water: ShaderMaterial = ShaderMaterial.new()
var _face: Node3D = Node3D.new()
var _bone: ShaderMaterial = ShaderMaterial.new()
var _treads: PackedVector4Array = []
var _next_tread: int = 0
var _last_step: Dictionary[Node3D, Vector3] = {}
var _lights: Array[OmniLight3D] = []
var _time: float = 0.0
var _drone: AudioStreamPlayer
var _deep: AudioStreamPlayer
var _groan: AudioStreamPlayer
var _next_groan: float = 9.0


func _ready() -> void:
	_random.seed = 876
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
	for i: int in LAMP_COUNT:
		_make_lamp(i)
	_make_fingers()
	_make_fog()
	_drone = _voice(FOG_DREAD, true)
	_deep = _voice(DEEP_DREAD, true)
	_groan = _voice(STIR, false)
	set_process(false)
	set_physics_process(false)


## Brings [param player] into this air, with [param foe] to tread beside them.
func enter(player: Player3D, foe: Node3D = null) -> void:
	_player = player
	_foe = foe
	_last_step.clear()
	_player.camera_rig.camera.environment = air
	_drone.play()
	_deep.play()
	create_tween().tween_property(_drone, "volume_db", -8.0, 4.0).from(-50.0)
	set_process(true)
	set_physics_process(true)


## Gives the player's camera back to the world.
func leave() -> void:
	if is_instance_valid(_player):
		_player.camera_rig.camera.environment = null
	for sound: AudioStreamPlayer in [_drone, _deep, _groan]:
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
		_lights[i].light_energy = 3.0 + 0.35 * sin(_time * 1.7 + i * 2.1) * sin(_time * 0.9 + i)


# The lamps are as far as anyone goes. A limit and not a wall, or the camera
# would be pushed off it into your back.
func _physics_process(_delta: float) -> void:
	for walker: Node3D in [_player, _foe]:
		if not is_instance_valid(walker):
			continue
		var out_from: Vector3 = walker.global_position - global_position
		out_from.y = 0.0
		var over: float = out_from.length() - EDGE
		if over > 0.0:
			walker.global_position -= out_from.normalized() * over


# It keeps under you, a little behind, and turns to see you.
func _look_up(delta: float) -> void:
	var you: Vector3 = to_local(_player.global_position)
	var under: Vector3 = Vector3(you.x * 0.55, -DEPTH, you.z * 0.55)
	under.y += 0.7 * sin(_time * 0.21)
	_face.position = _face.position.lerp(under, 1.0 - exp(-delta * 0.22))
	var away: Vector3 = you - _face.position
	var gaze: Vector3 = Vector3(away.x * 0.6, DEPTH, away.z * 0.6).normalized()
	var turned: Basis = Basis.looking_at(gaze, Vector3(sin(_time * 0.017), 0.0, cos(_time * 0.017)))
	_face.basis = _face.basis.orthonormalized().slerp(turned, 1.0 - exp(-delta * 0.35))
	var nearness: float = 1.0 - clampf(Vector2(away.x, away.z).length() / 7.0, 0.0, 1.0)
	_deep.volume_db = lerpf(-34.0, -13.0, nearness)
	# It comes and goes: there, then only the thought that it was.
	var breath: float = 0.5 + 0.5 * sin(_time * 0.23)
	_bone.set_shader_parameter(&"shown", lerpf(0.22, 0.85, breath * breath))
	_next_groan -= delta
	if _next_groan <= 0.0:
		_next_groan = _random.randf_range(13.0, 24.0)
		_groan.pitch_scale = _random.randf_range(0.5, 0.62)
		_groan.volume_db = -9.0
		_groan.play()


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
	var paint: StandardMaterial3D = _paint(Color("35525a"), 0.7)
	var timber: StandardMaterial3D = _paint(Color("4a3a30"), 0.85)
	var iron: StandardMaterial3D = _paint(Color("1c1b20"), 0.5)
	var warm: StandardMaterial3D = _glow(FLAME, 3.2)
	for side: Node3D in _stand():
		for i: int in 5:
			_block(side, Vector3(-0.4 + i * 0.2, 1.06, 0), Vector3(0.192, 2.02, 0.07), paint)
		for x: float in [-0.6, 0.6]:
			_block(side, Vector3(x, 1.12, 0), Vector3(0.19, 2.24, 0.21), timber)
		_block(side, Vector3(0, 2.3, 0), Vector3(1.52, 0.2, 0.25), timber)
		_block(side, Vector3(0, 0.025, 0.04), Vector3(1.0, 0.035, 0.05), warm)
		for z: float in [-0.05, 0.05]:
			_block(side, Vector3(0, 1.62, z), Vector3(0.27, 0.27, 0.02), warm)
			_block(side, Vector3(0, 1.62, z * 1.2), Vector3(0.025, 0.3, 0.02), timber)
			_block(side, Vector3(0, 1.62, z * 1.2), Vector3(0.3, 0.025, 0.02), timber)
			_block(side, Vector3(0.33, 1.02, z), Vector3(0.05, 0.14, 0.05), iron)
	var leaf: BoxShape3D = BoxShape3D.new()
	leaf.size = Vector3(1.4, 2.4, 0.25)
	_solid(leaf, Vector3(0, 1.2, 0))
	for z: float in [-0.7, 0.7]:
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = FLAME
		light.light_energy = 1.7
		light.omni_range = 5.0
		add_child(light)
		light.position = Vector3(0, 0.55, z)


func _make_lamp(i: int) -> void:
	var angle: float = TAU * (i + 0.5) / LAMP_COUNT + _random.randf_range(-0.09, 0.09)
	var at: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (RING + _random.randf_range(-0.3, 0.5))
	var lean: Basis = Basis(Vector3(sin(i * 2.3), 0, cos(i * 1.7)).normalized(),
			_random.randf_range(0.02, 0.11)) * Basis(Vector3.UP, angle)
	var iron: StandardMaterial3D = _paint(Color("201e25"), 0.55)
	for side: Node3D in _stand():
		var post: Node3D = Node3D.new()
		side.add_child(post)
		post.transform = Transform3D(lean, at)
		_block(post, Vector3(0, 0.95, 0), Vector3(0.075, 1.9, 0.075), iron)
		_block(post, Vector3(-0.2, 1.93, 0), Vector3(0.5, 0.05, 0.05), iron)
		var lamp: Node3D = LAMPS[i % LAMPS.size()].instantiate() as Node3D
		post.add_child(lamp)
		lamp.position = Vector3(-0.38, 1.5, 0)
		for glass: Node in lamp.find_children("Glass*", "MeshInstance3D", true, false):
			(glass as MeshInstance3D).material_override = _glow(FLAME, 4.0)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = FLAME
	light.omni_range = 7.5
	light.omni_attenuation = 1.3
	add_child(light)
	light.position = at + lean * Vector3(-0.38, 1.5, 0)
	_lights.append(light)


# Two hands, if you count them. Nobody is told to.
func _make_fingers() -> void:
	var skin: StandardMaterial3D = _paint(Color("0b0b12"), 1.0)
	var bone: ArrayMesh = Sinew.sculpt([0.9, 1.0, 0.86, 0.75, 0.82, 0.98, 0.8], 0.4, 0.1)
	var tip: ArrayMesh = Sinew.sculpt([0.85, 0.92, 0.72, 0.45, 0.06], 0.17, 0.22)
	var lengths: Array[float] = [0.62, 0.9, 1.0, 0.93, 0.74]
	for hand: int in 2:
		for i: int in 5:
			var angle: float = hand * PI + (i - 2.0) * 0.36 + 0.42
			var out_from: Vector3 = Vector3(cos(angle), 0, sin(angle))
			var foot: Vector3 = out_from * (19.5 + 1.3 * absf(i - 2.0))
			var size: float = lengths[i]
			var joints: Array[Vector3] = [foot + Vector3.DOWN * 1.5,
				foot + out_from * 1.2 + Vector3.UP * 5.2 * size,
				foot - out_from * 0.6 + Vector3.UP * 9.6 * size,
				foot - out_from * 4.0 + Vector3.UP * 12.4 * size]
			for joint: int in 3:
				var way: Vector3 = joints[joint + 1] - joints[joint]
				var piece: MeshInstance3D = _show(tip if joint == 2 else bone, self)
				piece.material_override = skin
				var girth: float = [1.05, 0.86, 0.7][joint] * lerpf(0.8, 1.0, size)
				piece.transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())) \
						.scaled_local(Vector3(girth, way.length() * 0.54, girth)),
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
		wall.top_radius = [14.5, 17.5, 23.0][i]
		wall.bottom_radius = [13.6, 17.0, 23.0][i]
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
