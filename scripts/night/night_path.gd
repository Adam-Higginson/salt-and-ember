extends Node3D
## The twins can cut corners or stop. Going down a side lane or leaving Clem
## behind lets the fog close in. Recover on ground the player actually walked.

## They have been turned back, and Clem is beside them again with this much of
## the way still to go.
signal turned_back(left: PackedVector3Array)

const Sounds = preload("res://scripts/night/night_pursuit_audio.gd")
const Voice = preload("res://scripts/night/night_voice.gd")
const VEIL: Shader = preload("res://scripts/night/shrine_veil.gdshader")
const FOG: Shader = preload("res://shaders/night_path.gdshader")
## How far in front Clem waits after they are turned back, in metres.
const WAITS: float = 2.4
## How long after that before it can have them again, in seconds.
const MERCY: float = 6.0
const FOE: PackedScene = preload("res://hollow/foe.tscn")

var sounds: Sounds = Sounds.new()
var _road: Curve3D = Curve3D.new()
var _player: Player3D
var _clem: Crewmate
var _voice: Voice
var _last_safe: Vector3
var _warning: bool = false
var _cooldown: float = 0.0
var _fog: ShaderMaterial = ShaderMaterial.new()
var _veil: ColorRect = ColorRect.new()
var _bank: FogVolume = FogVolume.new()
var _rim: OmniLight3D = OmniLight3D.new()
var _pressure: float = 0.0
var _mercy: float = 0.0


func begin(player: Player3D, clem: Crewmate, voice: Voice, road: PackedVector3Array) -> void:
	_player = player
	_clem = clem
	_voice = voice
	_last_safe = player.global_position
	for point: Vector3 in road:
		_road.add_point(point)
	add_child(sounds)
	sounds.setup()
	_rim.light_color = Color("a1bfff")
	_rim.light_energy = 0.79
	_rim.omni_range = 3.55
	_rim.light_volumetric_fog_energy = 0.0
	add_child(_rim)
	_fog.shader = FOG
	_bank.material = _fog
	_bank.size = Vector3.ONE * 44.0
	add_child(_bank)
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	layer.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color(0.045, 0.062, 0.12, 0)
	var cover: ShaderMaterial = ShaderMaterial.new()
	cover.shader = VEIL
	_veil.material = cover
	_update_fog(_last_safe)


func ahead() -> bool:
	return _road.get_closest_offset(_player.global_position) > \
			_road.get_closest_offset(_clem.global_position) + 1.5


## The lower bridge and upper switchback overlap in plan. Use full 3D distance.
static func danger(from_road: float, apart: float) -> float:
	return maxf(smoothstep(2.5, 5.5, from_road), smoothstep(8.5, 13.0, apart))


func step(delta: float) -> bool:
	var pos: Vector3 = _player.global_position
	var path: Vector3 = _road.get_closest_point(pos)
	var gap: float = pos.distance_to(path)
	# Catch a wrong turn down the cliff before the player falls out of view.
	gap += maxf(0.0, path.y - pos.y - .5) * 2.5
	var apart: float = pos.distance_to(_clem.global_position)
	var depth: float = danger(gap, apart)
	_cooldown = maxf(0.0, _cooldown - delta)
	_mercy = maxf(0.0, _mercy - delta)
	_pressure = move_toward(_pressure, depth, delta * 2.6)
	if depth < 0.1 and apart > 2.2 and not ahead():
		_player.camera_rig.follow_heading(_clem.global_position - pos, delta)
	_update_fog(pos)
	_veil.color.a = _pressure * .34
	sounds.step(_player.is_on_floor() and _player.velocity.length() > 1.0, delta)
	if gap < 1.8 and apart < 7.8 and _player.is_on_floor():
		_last_safe = pos
	if depth < 0.04:
		_warning = false
	elif depth > 0.16 and not _warning:
		_warning = true
		if _cooldown <= 0:
			_voice.cue(&"stay_close", 2.2)
			sounds.warning()
			_cooldown = 5.0
	if depth >= 1.0 and _mercy <= 0.0:
		_repel()
		return true
	return false


func _update_fog(pos: Vector3) -> void:
	var along: float = _road.get_closest_offset(pos)
	_rim.global_position = _clem.global_position + Vector3.UP * 1.42 + \
			(pos - _clem.global_position).limit_length(1.15)
	var trail: PackedVector3Array = PackedVector3Array()
	for i: int in range(-2, 3):
		trail.append(_road.sample_baked(clampf(along + i * 5.5, 0., _road.get_baked_length())))
	_bank.global_position = pos
	_fog.set_shader_parameter(&"trail", trail)
	_fog.set_shader_parameter(&"hero", pos + Vector3.UP)
	_fog.set_shader_parameter(&"eye", _player.camera_rig.camera.global_position)
	_fog.set_shader_parameter(&"pressure", _pressure)


static func apparition(parent: Node) -> Crab:
	var figure: Crab = FOE.instantiate() as Crab
	figure.collision_layer = 0
	figure.collision_mask = 0
	parent.add_child(figure)
	figure.remove_from_group(LockOn.GROUP)
	figure.set_physics_process(false)
	return figure


## Where Clem waits on [param road] for somebody put back at [param safe].
static func beside(road: Curve3D, safe: Vector3) -> Vector3:
	return road.sample_baked(minf(road.get_closest_offset(safe) + WAITS, road.get_baked_length()))


# What is left of the way from [param at] on.
func _rest_of_the_way(at: Vector3) -> PackedVector3Array:
	var left: PackedVector3Array = PackedVector3Array()
	var gone: float = _road.get_closest_offset(at) + 0.5
	for i: int in _road.point_count:
		if _road.get_closest_offset(_road.get_point_position(i)) > gone:
			left.append(_road.get_point_position(i))
	return left


func _repel() -> void:
	# Clem would run on through all of this, and be out of reach by the end of it.
	(_clem.get_node(^"Walker") as GroundWalker).stop()
	(_clem.get_node(^"Animator") as CrewAnimator).release_pose()
	_player.controls_enabled = false
	_player.reset_motion()
	var camera: Camera3D = _player.camera_rig.camera
	var figure: Crab = apparition(self)
	# Keep the mask just over the player's shoulder, even on the steep
	# embankment or with the camera pulled in against a wall.
	var forward: Vector3 = -camera.global_basis.z
	var eye: Vector3 = camera.global_position
	var shoulder: Vector3 = camera.global_basis.x * .56
	var base: Vector3 = eye - Vector3.UP * 1.46
	figure.global_position = base + forward * 4.4 + shoulder
	figure.look_at(Vector3(eye.x, figure.global_position.y, eye.z))
	figure.reset_physics_interpolation()
	var flash: OmniLight3D = OmniLight3D.new()
	flash.light_color = Color("8bacff")
	flash.light_volumetric_fog_energy = 0.
	flash.omni_range = 3.0
	flash.light_energy = 0.0
	figure.add_child(flash)
	flash.position = Vector3(.54, 1.91, -.82)
	sounds.lunge()
	var rush: Tween = create_tween().set_parallel()
	rush.tween_property(flash, "light_energy", 1.65, .21).set_delay(.12)
	rush.tween_callback(_player.camera_rig.shake.bind(.09)).set_delay(.43)
	rush.tween_property(figure, "global_position", base + forward * 1.1 + shoulder * .34, .49) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rush.tween_property(_veil, "color:a", 1.0, .2).set_delay(.52)
	await rush.finished
	figure.queue_free()
	_player.global_position = _last_safe
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_clem.global_position = beside(_road, _last_safe)
	_clem.reset_physics_interpolation()
	_clem.face_towards(_last_safe)
	turned_back.emit(_rest_of_the_way(_clem.global_position))
	_mercy = MERCY
	_warning = false
	var direction: Vector3 = _clem.global_position - _last_safe
	_player.camera_rig.look_along(direction)
	_player.face_towards(_clem.global_position)
	_pressure = 0.0
	_update_fog(_last_safe)
	_player.knock_back(direction.slide(Vector3.UP).normalized() * 2.4, .22)
	await create_tween().tween_property(_veil, "color:a", 0.0, .56).finished
	_player.controls_enabled = true


func finish() -> void:
	sounds.finish()
	_veil.hide()
	var fade: Tween = create_tween()
	var thin: Callable = func(strength: float) -> void:
		_fog.set_shader_parameter(&"strength", strength)
	fade.tween_method(thin, 1.0, 0.0, 0.8)
	fade.parallel().tween_property(_rim, "light_energy", 0., .45)
	fade.tween_callback(queue_free)
