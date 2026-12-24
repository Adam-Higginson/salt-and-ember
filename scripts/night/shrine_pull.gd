extends Node3D
## The fog takes hold of Clem and the player holds on (#771): six quick shots,
## recorded as poses, camera and lights. Holding the button hauls at full
## strength. While it's up their hands slide and the moment drags, but the grip
## always catches: nobody can lose Clem here.

signal held_on
## The button counts from now.
signal asked

const FILM: AnimationLibrary = preload("res://data/art/night/shrine_pull.res")
## The two on their knees: finishing the tune, then huddled under the light.
const KNEELING: AnimationLibrary = preload("res://data/art/night/shrine_kneel.res")
## The hands closed on each other, shot by shot and for either twin as the
## player: tools/anim/shrine_grip.py, which says how to make it again.
const GRIP: AnimationLibrary = preload("res://data/art/night/shrine_grip.res")
const FilmPose = preload("res://scripts/night/film_pose.gd")
const FogRope = preload("res://scripts/night/fog_rope.gd")
const Takes = preload("res://scripts/night/night_recordings.gd")
const ShirtSeam = preload("res://scripts/night/shirt_seam.gd")
const SHOTS: Array[StringName] = [&"wrap", &"yank", &"catch", &"boots", &"brace", &"hold"]
## The first shot the player's button matters in: the catch.
const HOLD_FROM: int = 2
## How fast the pull runs while the button is up.
const SLACK: float = 0.4
## How long their hands take to slide, and to haul back, in seconds.
const GIVES: float = 0.35
const HAULS: float = 0.16
## The two jerks in the last shot, when the grip slips.
const JERKS: Array[float] = [1.4, 2.04]
## Seconds between one soft buzz of the pad and the next.
const BUZZ: float = 0.12
const SOUNDS: Dictionary[StringName, AudioStream] = {
	&"cloth": preload("res://assets/audio/combat/cloth1.ogg"),
	&"thump": preload("res://assets/audio/combat/impactPunch_medium_000.ogg"),
	&"belt": preload("res://assets/audio/combat/clothBelt.ogg"),
	&"boot": preload("res://assets/audio/combat/footstep03.ogg"),
	&"scuff": preload("res://assets/audio/combat/footstep01.ogg"),
	&"strain": preload("res://assets/audio/combat/cloth3.ogg"),
	&"tug": preload("res://assets/audio/combat/cloth2.ogg"),
	&"last": preload("res://assets/audio/combat/cloth4.ogg"),
	&"blow": preload("res://assets/audio/briar/blow.wav"),
	&"draw": preload("res://assets/audio/briar/draw.wav"),
}
## What is heard in each shot: [seconds in, sound, decibels, pitch].
const CUES: Dictionary[StringName, Array] = {
	&"wrap": [[0.1, &"draw", -21.0, 0.8], [0.44, &"gasp", 2.0, 1.0], [0.44, &"cloth", -8.0, 1.2]],
	&"yank": [[0.2, &"blow", -9.0, 0.9], [0.22, &"cloth", 2.0, 1.0]],
	&"catch": [[0.34, &"belt", 2.0, 1.0], [0.36, &"thump", -8.0, 0.8]],
	&"boots": [[0.13, &"boot", -6.0, 1.0], [0.45, &"scuff", -8.0, 1.0]],
	&"brace": [[0.2, &"blow", -12.0, 0.68]],
	&"hold": [[0.59, &"strain", 0.0, 1.0], [1.4, &"tug", 2.0, 1.0], [2.04, &"last", 4.0, 1.0]],
	&"free": [[0.05, &"tug", 0.0, 0.85], [0.42, &"snap", 0.0, 1.0], [0.43, &"blow", -7.0, 1.3],
			[0.72, &"belt", 0.0, 1.0], [0.92, &"thump", -9.0, 0.7], [0.98, &"scuff", -5.0, 0.8]],
}

## Whether the pull is running.
var playing: bool = false
## Which of [constant SHOTS] is up.
var shot: int = 0

## How far their hands have slid, 0 to 1, for want of a haul.
var give: float = 0.0
## What Clem's catch of breath sounds like, if there is one.
var gasp: AudioStream
## Whether [constant GRIP] is laid over the recording. Off only to measure the
## recording itself.
var gripping: bool = true

var _camera: Camera3D
var _called: StringName
var _buzzed: float = 0.0
var _straining: AudioStreamPlayer = AudioStreamPlayer.new()
var _home: Transform3D
var _at: float = 0.0
var _take: Animation
var _bodies: Dictionary[String, CharacterModel] = {}
var _poses: Dictionary[String, FilmPose] = {}
var _shirts: Dictionary[MeshInstance3D, Mesh] = {}
var _hidden: Array[Node3D] = []
var _lens: CameraAttributesPractical = CameraAttributesPractical.new()
var _rim: OmniLight3D = OmniLight3D.new()
var _fill: OmniLight3D = OmniLight3D.new()
var _rope: FogRope = FogRope.new()


func _init() -> void:
	set_process(false)
	# Its own from the start, so they go with it if the night is left before the pull.
	add_child(_rope)
	_rope.hide()
	add_child(_straining)
	_straining.finished.connect(_straining.play)
	for lamp: OmniLight3D in [_rim, _fill]:
		add_child(lamp)
		lamp.omni_range = 4.0
		lamp.light_volumetric_fog_energy = 0.3
		lamp.light_energy = 0.0
	_rim.light_color = Color("a9d3ff")
	_rim.shadow_enabled = true
	_fill.light_color = Color("ffd8b4")


## Dresses the two for the pull. [param home] is the foot of the stone: across
## the picture, up, and towards the camera.
func ready_up(hero: CharacterModel, clem: CharacterModel, home: Transform3D) -> void:
	_home = home
	_straining.stream = Takes.clip(Takes.HOLDING)
	_bodies = {"Hero": hero, "Clem": clem}
	for who: String in _bodies:
		var rig: Skeleton3D = _bodies[who].skeleton if _bodies[who] != null else null
		var shirt: MeshInstance3D = ShirtSeam.body_of(rig)
		# The recording is for the twins' own bodies. Without them (no art) the
		# shots still play and the scene still goes on.
		if shirt == null:
			continue
		_shirts[shirt] = shirt.mesh
		shirt.mesh = ShirtSeam.loosened(shirt, rig)
		for held: Node in _bodies[who].find_children("*", "BoneAttachment3D", true, false):
			var item: Node3D = held as Node3D
			if item.visible:
				item.hide()
				_hidden.append(item)
		var pose: FilmPose = FilmPose.new()
		pose.home = home
		pose.join(rig)
		_poses[who] = pose


## Starts the pull through [param camera].
func begin(camera: Camera3D) -> void:
	_camera = camera
	_camera.attributes = _lens
	for who: String in _poses:
		_poses[who].home = _home
	_rope.show()
	playing = true
	_cut(0)
	set_process(true)


## Takes up a shot that isn't part of the pull, or goes back to one; [method
## wind] then moves through it.
func rest_on(which: StringName) -> void:
	_take_up(which)
	wind(0.0)


## Shows the moment [param seconds] into the shot that's up.
func wind(seconds: float) -> void:
	_hear(_at, seconds)
	_at = clampf(seconds, 0.0, _take.length)
	_show()


## Puts the two in one of the kneeling poses, leaving the camera alone;
## [method settle] then moves them through it.
func kneel(which: StringName) -> void:
	for who: String in _poses:
		_poses[who].home = _home
		_poses[who].cut_to(KNEELING.get_animation(which), who)


## Puts them through [param which] where each of them stands now, on their own feet.
func stand(which: StringName) -> void:
	for who: String in _poses:
		_poses[who].home = _bodies[who].skeleton.global_transform
		_poses[who].cut_to(KNEELING.get_animation(which), who)


## Shows the kneeling pose [param seconds] in.
func settle(seconds: float) -> void:
	for who: String in _poses:
		_poses[who].at = seconds


## Lets go of the camera's lens and the lights, but not of the two bodies.
func loose_camera() -> void:
	if is_instance_valid(_camera):
		_camera.attributes = null
	_camera = null
	_straining.stop()
	_rim.light_energy = 0.0
	_fill.light_energy = 0.0
	_rope.hide()


## Gives the bodies back to their own animation.
func free_bodies() -> void:
	for who: String in _poses:
		if is_instance_valid(_poses[who]):
			_poses[who].queue_free()
	_poses.clear()


## Puts everything back, at any point in the pull.
func stop() -> void:
	playing = false
	set_process(false)
	loose_camera()
	free_bodies()
	for shirt: MeshInstance3D in _shirts:
		if is_instance_valid(shirt):
			shirt.mesh = _shirts[shirt]
	_shirts.clear()
	for item: Node3D in _hidden:
		if is_instance_valid(item):
			item.show()
	_hidden.clear()


func _process(delta: float) -> void:
	advance(delta, Input.is_action_pressed(&"interact"))


## Runs the pull on by [param delta] seconds, at full strength if
## [param holding].
func advance(delta: float, holding: bool) -> void:
	if not playing:
		return
	var counts: bool = shot >= HOLD_FROM
	var step: float = delta * (1.0 if holding or not counts else SLACK)
	give = move_toward(give, 0.0 if holding or not counts else 1.0,
			delta / (HAULS if holding else GIVES))
	_strain(holding, delta)
	_hear(_at, _at + step)
	_at += step
	if _at >= _take.length:
		if shot + 1 >= SHOTS.size():
			playing = false
			set_process(false)
			_at = _take.length
			_straining.stop()
			_show()
			held_on.emit()
			return
		_cut(shot + 1)
	_show()


# What it feels like to hang on: a low steady hum in the pad while hauling, a
# light flutter as it slides, and a thud at each jerk.
func _strain(hauling: bool, delta: float) -> void:
	if shot < HOLD_FROM:
		return
	# Never silent: being pulled is work too.
	_straining.volume_db = lerpf(-5.0, -9.0, give)
	if not _straining.playing and _straining.stream != null:
		_straining.play()
	_buzzed -= delta
	if _buzzed > 0.0:
		return
	_buzzed = BUZZ
	var jerk: bool = _called == &"hold" and JERKS.any(
			func(when: float) -> bool: return _at >= when - 0.04 and _at < when + 0.16)
	if jerk:
		HookLauncher.rumble(0.2, 0.55, BUZZ * 1.3)
	elif hauling:
		HookLauncher.rumble(0.0, 0.16, BUZZ * 1.3)
	else:
		HookLauncher.rumble(0.12, 0.0, BUZZ * 0.6)


func _cut(to: int) -> void:
	shot = to
	_take_up(SHOTS[to])
	if to == HOLD_FROM:
		asked.emit()


func _take_up(which: StringName) -> void:
	_at = 0.0
	_called = which
	_take = FILM.get_animation(which)
	var loose: StringName = which + &"_loose"
	for who: String in _poses:
		_poses[who].cut_to(_take, who)
		if FILM.has_animation(loose):
			_poses[who].blend_with(FILM.get_animation(loose))
		_lay_hands(which, who)
	if _camera != null:
		_camera.fov = _dial(&"fov")
		_camera.near = 0.02
	_lens.exposure_multiplier = _dial(&"exposure")
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_far_distance = _dial(&"focus")
	_lens.dof_blur_far_transition = 0.6
	_lens.dof_blur_amount = 0.09
	_rim.light_energy = _dial(&"rim")
	_fill.light_energy = _dial(&"fill")
	for who: String in _bodies:
		var face: FacePerformer = FacePerformer.of(_bodies[who])
		if face != null:
			var mood: StringName = _take.get_meta(&"mood")
			face.set_mood(mood, _dial(&"mood_much"), 0.05)
			face.gaze_ahead(0.0)


func _lay_hands(which: StringName, who: String) -> void:
	var twin: String = "girl" if Game.look == PlayerLook.Body.GIRL else "boy"
	var held: StringName = StringName("%s_%s" % [which, twin])
	if not gripping or not GRIP.has_animation(held):
		return
	var loose: StringName = StringName("%s_loose_%s" % [which, twin])
	_poses[who].grip_with(GRIP.get_animation(held),
			GRIP.get_animation(loose) if GRIP.has_animation(loose) else null, who)


func _dial(called: StringName) -> float:
	return _take.get_meta(called)


func _show() -> void:
	var slid: float = smoothstep(0.0, 1.0, give)
	for who: String in _poses:
		_poses[who].at = _at
		_poses[who].share = slid
	if _camera != null:
		_camera.global_transform = _home * Transform3D(
				Basis(_take.rotation_track_interpolate(_track(^"Camera", Animation.TYPE_ROTATION_3D), _at)),
				_spot(^"Camera"))
	_rim.global_position = _home * _spot(^"Rim")
	_fill.global_position = _home * _spot(^"Fill")
	if _rope.visible and _poses.has("Clem"):
		_rope.reach = _level(^"Fog:reach", 1.0)
		_rope.coil = _level(^"Fog:coil")
		_rope.tight = maxf(_level(^"Fog:tight"), slid)
		_rope.thickness = _level(^"Fog:coil_a") * (1.0 + slid)
		_rope.snap = _level(^"Fog:snap")
		# Every moment nobody hauls, it has more of Clem's arm.
		_rope.grab = 1.25 * slid
		var rig: Skeleton3D = _bodies["Clem"].skeleton
		var arm: Vector3 = _bone(rig, "LeftLowerArm").origin
		var wrist: Vector3 = _bone(rig, "LeftHand").origin
		_rope.lay(arm, wrist + (wrist - arm) * 0.3, _home * Vector3(3.0, 0.45, 1.5),
				_bone(rig, "LeftUpperArm").origin)


# Where a bone of Clem's is in this shot. A modifier's pose is gone by the time
# anyone else looks, so work it out from the recording.
func _bone(rig: Skeleton3D, called: String) -> Transform3D:
	var chain: Array[int] = []
	var bone: int = rig.find_bone(called)
	var hips: int = rig.find_bone("Hips")
	while bone >= 0 and bone != hips:
		chain.push_front(bone)
		bone = rig.get_bone_parent(bone)
	var at: Transform3D = _home * Transform3D(Basis(_turn("Clem:Hips")), _spot(^"Clem:Hips"))
	at.basis = at.basis.scaled_local(rig.global_basis.get_scale())
	for link: int in chain:
		at *= Transform3D(Basis(_turn("Clem:" + rig.get_bone_name(link))), rig.get_bone_rest(link).origin)
	return at


func _track(path: NodePath, kind: Animation.TrackType) -> int:
	return _take.find_track(path, kind)


func _spot(path: NodePath) -> Vector3:
	return _take.position_track_interpolate(_track(path, Animation.TYPE_POSITION_3D), _at)


func _turn(path: String) -> Quaternion:
	return _take.rotation_track_interpolate(_track(NodePath(path), Animation.TYPE_ROTATION_3D), _at)


func _level(path: NodePath, otherwise: float = 0.0) -> float:
	var track: int = _track(path, Animation.TYPE_VALUE)
	return _take.value_track_interpolate(track, _at) if track >= 0 else otherwise


func _hear(from: float, to: float) -> void:
	for cue: Array in CUES.get(_called, []):
		var when: float = cue[0]
		if when < from or when >= to:
			continue
		var called: StringName = cue[1]
		var heard: AudioStream = _sound_of(called)
		if heard == null:
			continue
		var sound: AudioStreamPlayer = AudioStreamPlayer.new()
		sound.stream = heard
		sound.volume_db = cue[2]
		sound.pitch_scale = cue[3]
		add_child(sound)
		sound.finished.connect(sound.queue_free)
		sound.play()


# The ones that may not be on this machine are silent without.
func _sound_of(called: StringName) -> AudioStream:
	if called == &"gasp":
		return gasp
	if called == &"snap":
		return Takes.clip(Takes.FOG_SNAP)
	return SOUNDS[called]
