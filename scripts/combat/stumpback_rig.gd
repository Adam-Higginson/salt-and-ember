extends Node3D
## The briarthorn's body: a rooted, ten-bone puppet. The film poses it with [method pose];
## the fight plays the clips made for it in Blender (tools/anim/briarthorn) with [method act].

const BODY: String = "res://assets/third_party/tripo/stumpback/Stumpback.glb"
const MOVES: PackedScene = preload("res://assets/placeholder/briar/moves.glb")
const RIM: Shader = preload("res://scripts/combat/briar_rim.gdshader")
const Dust = preload("res://scripts/combat/briar_dust.gd")
const SOUNDS: Dictionary[StringName, AudioStream] = {
	&"flutter": preload("res://assets/audio/briar/flutter.wav"),
	&"roots": preload("res://assets/audio/briar/roots.wav"),
	&"eyes": preload("res://assets/audio/briar/eyes.wav"),
	&"blow": preload("res://assets/audio/briar/blow.wav"),
	&"split": preload("res://assets/audio/briar/split.wav"),
	&"draw": preload("res://assets/audio/briar/draw.wav"),
	&"mist": preload("res://assets/audio/briar/mist.wav"),
}
## Its own fight (tools/audio/briar_fight.py), a take of each at random, never the
## same one twice running.
const FIGHT: Dictionary[StringName, Array] = {
	&"lift": [preload("res://assets/audio/briar/fight/lift_1.ogg"),
			preload("res://assets/audio/briar/fight/lift_2.ogg")],
	&"punch": [preload("res://assets/audio/briar/fight/punch_1.ogg"),
			preload("res://assets/audio/briar/fight/punch_2.ogg")],
	&"paw": [preload("res://assets/audio/briar/fight/paw_1.ogg"),
			preload("res://assets/audio/briar/fight/paw_2.ogg")],
	&"gallop": [preload("res://assets/audio/briar/fight/gallop_1.ogg"),
			preload("res://assets/audio/briar/fight/gallop_2.ogg"),
			preload("res://assets/audio/briar/fight/gallop_3.ogg")],
	&"charge": [preload("res://assets/audio/briar/fight/charge_1.ogg"),
			preload("res://assets/audio/briar/fight/charge_2.ogg")],
	&"skid": [preload("res://assets/audio/briar/fight/skid_1.ogg"),
			preload("res://assets/audio/briar/fight/skid_2.ogg")],
	&"ram": [preload("res://assets/audio/briar/fight/ram_1.ogg")],
	&"slam": [preload("res://assets/audio/briar/fight/slam_1.ogg"),
			preload("res://assets/audio/briar/fight/slam_2.ogg")],
	&"dazed": [preload("res://assets/audio/briar/fight/dazed_1.ogg")],
	&"crack": [preload("res://assets/audio/briar/fight/crack_1.ogg"),
			preload("res://assets/audio/briar/fight/crack_2.ogg"),
			preload("res://assets/audio/briar/fight/crack_3.ogg")],
	&"plunge": [preload("res://assets/audio/briar/fight/plunge_1.ogg")],
	&"rumble": [preload("res://assets/audio/briar/fight/rumble_1.ogg")],
	&"burst": [preload("res://assets/audio/briar/fight/burst_1.ogg"),
			preload("res://assets/audio/briar/fight/burst_2.ogg")],
	&"wrench": [preload("res://assets/audio/briar/fight/wrench_1.ogg"),
			preload("res://assets/audio/briar/fight/wrench_2.ogg")],
	&"step": [preload("res://assets/audio/briar/fight/step_1.ogg"),
			preload("res://assets/audio/briar/fight/step_2.ogg"),
			preload("res://assets/audio/briar/fight/step_3.ogg"),
			preload("res://assets/audio/briar/fight/step_4.ogg")],
	&"topple": [preload("res://assets/audio/briar/fight/topple_1.ogg")],
	&"land": [preload("res://assets/audio/briar/fight/land_1.ogg")],
}
## The clips that go round.
const LOOPS: Array[StringName] = [&"stand", &"circle", &"walk", &"stuck", &"charge", &"tired",
		&"dazed", &"rooted"]
const TRUNK: StringName = &"Trunk"
const CALM: Color = Color("66ffce")
## The edge of low sun on it by day, so it stands off the wood behind it.
const SUNLIT: Color = Color(1.0, 0.82, 0.5)
const ANGRY: Color = Color("ffb02e")
const REST: Vector3 = Vector3(0, 0.551, 0)

## The patch of bark under the carrier, in rig coordinates.
var crown: Vector3
## Seat the eyes under the bark fringe in the side-on woodland close-up.
var eye_inset := 0.0
var dust: Dust = Dust.new()
## How lit its eyes are with what it's about to do, from 0 to 1.
var anger: float = 0.0

var _rest: float = 0.45
var _flash: float = 0.0
var _held: AudioStreamPlayer
static var _last: Dictionary[StringName, int] = {}

var _bones: Skeleton3D
var _skin: MeshInstance3D
var _rim: ShaderMaterial
var _edge: Color = SUNLIT
var _edge_rest: float = 0.95
var _edge_in: float = 0.0
var _stump: MeshInstance3D
var _eyes: Node3D = Node3D.new()
var _glow: OmniLight3D = OmniLight3D.new()
var _light: StandardMaterial3D = StandardMaterial3D.new()
var _clips: Dictionary[StringName, Animation] = {}
# What it is playing, how far the last pose has given way to it, and that pose.
var _clip: StringName = &""
var _mix: float = 1.0
var _from: Dictionary[StringName, Quaternion] = {}
var _from_root: Vector3 = REST
var _now: Dictionary[StringName, Quaternion] = {}
var _root: Vector3 = REST


func _ready() -> void:
	_read_clips()
	if ResourceLoader.exists(BODY):
		var scene: PackedScene = load(BODY) as PackedScene
		var skin: Node3D = scene.instantiate() as Node3D
		add_child(skin)
		_bones = skin.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	else:
		_stump = MeshInstance3D.new()
		_stump.mesh = CylinderMesh.new()
		_stump.scale = Vector3(0.94, 0.56, 0.94)
		_stump.position.y = 0.6
		add_child(_stump)
	if _bones != null:
		_skin = skin_of(_bones)
	if _skin != null:
		_skin.layers = GladeSun.SOFTER
	add_child(dust)
	add_child(_eyes)
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.albedo_color = Color(1.1, 2.8, 2.1)
	for side: int in [-1, 1]:
		var eye: MeshInstance3D = MeshInstance3D.new()
		eye.mesh = SphereMesh.new()
		eye.material_override = _light
		eye.position.x = side * 0.092
		eye.scale = Vector3(0.065, 0.041, 0.047)
		eye.rotation.z = side * 0.23
		_eyes.add_child(eye)
	_glow.light_color = CALM
	_glow.omni_range = 0.87
	add_child(_glow)


## Lights it for the dark: a wider glow at its feet and a cold edge all round.
func by_night(on: bool) -> void:
	_glow.omni_range = 2.4 if on else 0.87
	_rest = 1.2 if on else 0.45
	if _skin == null:
		return
	_edge = CALM if on else SUNLIT
	_edge_rest = 0.35 if on else 0.95
	_rim = ShaderMaterial.new()
	_rim.shader = RIM
	_rim.set_shader_parameter(&"sunlit", 0.0 if on else 1.0)
	_edge_in = 0.0
	Soaking.lay_over(_skin, _rim)


static func skin_of(bones: Skeleton3D) -> MeshInstance3D:
	for part: Node in bones.find_children("*", "MeshInstance3D", true, false):
		return part as MeshInstance3D
	return null


## The film's own pose, made from sums.
func pose(t: float, wind: float = 0.0, smash: float = 0.0, stride: float = 0.0,
		hurt: float = 0.0, asleep: float = 0.0, open: float = 1.0) -> void:
	var breath: float = 0.017 * sin(t * 3.4)
	var lean: float = breath + 0.66 * smash - 0.32 * wind - hurt * 0.26
	var twist: float = 0.46 * wind - 0.52 * smash
	_root = Vector3(0, REST.y + breath - 0.13 * smash
			- 0.38 * asleep + 0.075 * absf(stride), 0)
	_turn(TRUNK, Vector3(lean, twist, stride * 0.07))
	_turn(&"Bud", Vector3(-lean * 0.8, 0, 0.2 * sin(t * 5.0) + hurt))
	for side: int in [-1, 1]:
		var suffix: String = "L" if side == 1 else "R"
		var swing: float = 1.0 if side == -1 else 0.28
		_turn(StringName("Arm" + suffix), Vector3(-0.25 - 2.16 * wind * swing - 0.84 * smash * swing
				+ stride * side * 0.36, -side * (0.44 + smash * 0.86),
				side * (breath * 3.0 + wind * 0.5 - asleep * 0.48)))
		_turn(StringName("Fist" + suffix), Vector3(-0.56 * wind - hurt * 0.22, 0, 0))
		_turn(StringName("Leg" + suffix), Vector3(-lean - stride * side * 0.49, -twist, 0))
		_turn(StringName("Foot" + suffix), Vector3(stride * side * 0.31, 0, 0))
	_clip = &""
	_mix = 1.0
	_glow.light_color = CALM
	_wear(open, open * (0.42 + wind + breath * 3.0))


## Where [param clip] is [param at] seconds in, taking [param blend] seconds to get there from
## the last one. A clip that goes round is given the time since it began.
func act(clip: StringName, at: float, delta: float = 0.0, blend: float = 0.1,
		open: float = 1.0) -> void:
	if clip != _clip:
		_clip = clip
		_mix = 0.0
		_from = _now.duplicate()
		_from_root = _root
	_mix = 1.0 if blend <= 0.0 else minf(1.0, _mix + delta / blend)
	var shot: Animation = _clips[clip]
	var time: float = fposmod(at, shot.length) if shot.loop_mode != Animation.LOOP_NONE \
			else clampf(at, 0.0, shot.length)
	var ease_in: float = smoothstep(0.0, 1.0, _mix)
	for track: int in shot.get_track_count():
		var bone: StringName = shot.track_get_path(track).get_concatenated_subnames()
		if shot.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var turned: Quaternion = shot.rotation_track_interpolate(track, time)
			_now[bone] = _from[bone].slerp(turned, ease_in) if _from.has(bone) else turned
		elif shot.track_get_type(track) == Animation.TYPE_POSITION_3D and bone == TRUNK:
			_root = _from_root.lerp(shot.position_track_interpolate(track, time), ease_in)
	_flash = move_toward(_flash, 0.0, delta / 0.28)
	_glow.light_color = CALM.lerp(ANGRY, anger)
	_light.albedo_color = Color(1.1, 2.8, 2.1).lerp(Color(4.2, 2.0, 0.5), anger)
	_edge_in = move_toward(_edge_in, 1.0, delta / 0.6)
	if _rim != null:
		_rim.set_shader_parameter(&"colour", _edge.lerp(ANGRY, anger))
		_rim.set_shader_parameter(&"strength", (_edge_rest + anger * 0.35) * _edge_in)
	_wear(open, open * (_rest + anger * 2.4 + _flash * 4.0))


## Its eyes flare once: here it comes.
func flash() -> void:
	_flash = 1.0


## How long [param clip] is, in seconds.
func length_of(clip: StringName) -> float:
	return _clips[clip].length


func sound(cue: StringName, volume: float = -7.0, pitch: float = 1.0) -> void:
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.stream = take_of(cue)
	voice.volume_db = volume
	voice.pitch_scale = pitch
	if AudioServer.get_bus_index(&"SFX") >= 0:
		voice.bus = &"SFX"
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


## The same, but heard from where it stands: its feet, and what it does while you aren't looking.
func sound_here(cue: StringName, volume: float = -7.0, pitch: float = 1.0) -> void:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = take_of(cue)
	voice.volume_db = volume
	voice.pitch_scale = pitch
	voice.unit_size = 9.0
	if AudioServer.get_bus_index(&"SFX") >= 0:
		voice.bus = &"SFX"
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


## Keeps [param cue] going until [method hush].
func hold(cue: StringName, volume: float) -> void:
	hush()
	_held = AudioStreamPlayer.new()
	_held.stream = take_of(cue)
	_held.volume_db = volume
	if AudioServer.get_bus_index(&"SFX") >= 0:
		_held.bus = &"SFX"
	add_child(_held)
	_held.play()


func hush() -> void:
	if _held == null:
		return
	var going: AudioStreamPlayer = _held
	_held = null
	if not is_inside_tree():
		going.queue_free()
		return
	var fade: Tween = create_tween()
	fade.tween_property(going, "volume_db", -60.0, 0.12)
	fade.tween_callback(going.queue_free)


## One of the recordings of [param cue].
static func take_of(cue: StringName) -> AudioStream:
	if SOUNDS.has(cue):
		return SOUNDS[cue]
	var takes: Array = FIGHT[cue]
	var pick: int = randi() % takes.size()
	if takes.size() > 1 and pick == _last.get(cue, -1):
		pick = (pick + 1) % takes.size()
	_last[cue] = pick
	var one: AudioStream = takes[pick]
	return one


func _read_clips() -> void:
	var source: Node = MOVES.instantiate()
	var player: AnimationPlayer = \
			source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for clip: StringName in player.get_animation_list():
		var shot: Animation = player.get_animation(clip)
		if clip in LOOPS:
			shot.loop_mode = Animation.LOOP_LINEAR
		_clips[clip] = shot
	source.free()


func _turn(bone: StringName, angles: Vector3) -> void:
	_now[bone] = Quaternion.from_euler(angles)


# Puts the pose on whichever body it has, and the eyes and the crown with it.
func _wear(open: float, glow: float) -> void:
	var torso: Basis = Basis(_now[TRUNK]) if _now.has(TRUNK) else Basis.IDENTITY
	crown = _root + torso * Vector3(-0.158, 0.849, 0.085)
	_eyes.position = _root + torso * Vector3(0, 0.27, 0.432 - eye_inset)
	_eyes.basis = torso.scaled_local(Vector3(1, maxf(open, 0.001), 1) * (1.0 + 0.9 * _flash))
	_eyes.visible = open > 0.02
	_glow.position = _eyes.position + torso.z * 0.1
	_glow.light_energy = glow
	if _bones == null:
		crown = Vector3.UP * 1.16
		_stump.transform = Transform3D(torso.scaled_local(Vector3(0.94, 0.56, 0.94)), _root)
		return
	_bones.set_bone_pose_position(_bones.find_bone(TRUNK), _root)
	for bone: StringName in _now:
		_bones.set_bone_pose_rotation(_bones.find_bone(bone), _now[bone])
