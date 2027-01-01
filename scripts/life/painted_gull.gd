extends Node3D
## Plays the private gull's in-place clips. Only this visual child levels out for
## contact. The flight controller owns steering, state changes and the perch.

const Feet = preload("res://scripts/life/gull_feet.gd")
const MODEL: String = "res://assets/third_party/meshy/herring_gull/candidates/002/model.glb"
const CLIPS: Array[StringName] = [
	&"Watch", &"Preen", &"Launch", &"Lift", &"Beat", &"Glide", &"Flare", &"Settle",
]
const TOUCHDOWN: float = 0.15
const FLARE_RANGE: float = 1.1
const HEAD: StringName = &"DEF-Head"
## Something held across its beak, from its head bone.
const BEAK: Transform3D = Transform3D(Vector3(-0.539, 0.837, 0.1), Vector3(0.773, 0.538, -0.336),
		Vector3(-0.335, -0.103, -0.937), Vector3(-0.1116, 0.1044, 0.0102))

var _player: AnimationPlayer
var _feet: Feet
var _clip: StringName
var _landed: bool = false
var _was_flying: bool = false
var _shift: Vector3 = Vector3.ZERO
var _level: float = 0.0
var _beak: BoneAttachment3D


## A checkout without the complete rig keeps the procedural gull.
func dress() -> bool:
	if not ResourceLoader.exists(MODEL):
		return false
	var scene: PackedScene = load(MODEL) as PackedScene
	if scene == null:
		return false
	var model: Node = scene.instantiate()
	add_child(model)
	var players: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if players.is_empty() or skeletons.is_empty() or meshes.is_empty():
		return false
	_player = players[0] as AnimationPlayer
	for clip: StringName in CLIPS:
		if not _player.has_animation(clip):
			return false
	_feet = Feet.new()
	if not _feet.bind(skeletons[0] as Skeleton3D, meshes[0] as MeshInstance3D):
		return false
	name = "GullArt"
	rotation.y = PI
	position = HomeGulls.REST_OFFSET
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return true


## Get ready to sit on [param spot], so the first landing doesn't stall a frame.
func prepare(spot: GullPerch) -> void:
	_feet.prepare(spot)


## Puts [param thing] in its beak, where it goes with the head.
func carry(thing: Node3D) -> void:
	if _beak == null:
		_beak = BoneAttachment3D.new()
		_beak.bone_name = HEAD
		(find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(_beak)
	thing.transform = Transform3D(BEAK.basis.orthonormalized().scaled_local(thing.scale), BEAK.origin)
	_beak.add_child(thing)


## Learns the clips in the file at [param path], made for this same rig, as well as its own.
## They go round and round.
func learn(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var lesson: Node = (load(path) as PackedScene).instantiate()
	var player: AnimationPlayer = lesson.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null and not _player.has_animation_library(&"learnt"):
		var clips: AnimationLibrary = player.get_animation_library(&"")
		for clip: StringName in clips.get_animation_list():
			clips.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		_player.add_animation_library(&"learnt", clips)
	lesson.free()


## Plays [param clip] in the air for a bird with plans of its own: one it has [method learn]ed, or
## [param instead] without that file.
func perform(clip: StringName, instead: StringName, delta: float, seed_value: int) -> void:
	var learnt: StringName = StringName("learnt/%s" % clip)
	_play(learnt if _player.has_animation(learnt) else instead, delta, 0.0, seed_value)


## Advance on the same clock as the flock, including paused shots and manual steps.
func pose(bird: Gull, delta: float, elapsed: float, flapping: bool) -> void:
	var spot: GullPerch = bird.perch
	# One coming down for food has nowhere to sit, so nothing to flare for.
	var approaching: bool = bird.state == Gull.State.LANDING and spot != null
	var distance: float = bird.position.distance_to(spot.point()) if approaching else INF
	var flare: float = 1.0 - smoothstep(TOUCHDOWN, FLARE_RANGE, distance)
	var grounded: bool = bird.is_perched()
	if bird.state == Gull.State.CIRCLING:
		# A boat can interrupt the flare. Ease out the last few centimetres of
		# visual correction while steering takes the bird back up.
		_shift = _shift.move_toward(Vector3.ZERO, 1.6 * delta)
		_level = move_toward(_level, 0.0, 8.0 * delta)
	else:
		_level = 1.0 if grounded else flare
		_shift = Vector3.ZERO
		if approaching:
			var brake: float = 1.0 - smoothstep(TOUCHDOWN, 0.55, distance)
			_shift = (spot.point() - bird.position) * brake
		elif bird.state == Gull.State.TAKING_OFF:
			_level = 1.0 - smoothstep(0.0, 0.09, elapsed)
	position = bird.basis.inverse() * (HomeGulls.REST_OFFSET + _shift)
	var upright: Basis = Basis(Vector3.UP, bird.rotation.y)
	basis = bird.basis.inverse() * bird.basis.slerp(upright, _level) * Basis(Vector3.UP, PI)
	if grounded and _was_flying:
		_landed = true
	elif not grounded:
		_landed = false
	_was_flying = not grounded
	var clip: StringName = &"Beat" if flapping else &"Glide"
	if grounded:
		clip = _rest_clip(bird.seed_value, elapsed)
	elif bird.state == Gull.State.TAKING_OFF:
		clip = &"Launch" if elapsed < _length(&"Launch") else &"Lift"
	elif approaching and distance <= FLARE_RANGE:
		clip = &"Flare"
	_feet.release()
	_play(clip, delta, flare, bird.seed_value)
	_feet.plant(spot, upright * Basis(Vector3.UP, PI), _level)


## Beats or glides for a bird that never lands: a far-off flock, which has no
## perch and is carried by whoever placed it.
func fly(delta: float, beating: bool, seed_value: int) -> void:
	_play(&"Beat" if beating else &"Glide", delta, 0.0, seed_value)


func _rest_clip(seed_value: int, elapsed: float) -> StringName:
	var settle: float = _length(&"Settle") if _landed else 0.0
	if elapsed < settle:
		return &"Settle"
	# Vary the time between grooming bouts without drawing from the flight RNG.
	var watch: float = (3 + posmod(seed_value, 4)) * _length(&"Watch")
	var cycle: float = fposmod(elapsed - settle, watch + _length(&"Preen"))
	return &"Watch" if cycle < watch else &"Preen"


func _length(clip: StringName) -> float:
	return _player.get_animation(clip).length


func _play(clip: StringName, delta: float, flare: float, seed_value: int) -> void:
	var first: bool = _clip.is_empty()
	if clip != _clip:
		var blend: float = 0.10
		if first or clip == &"Settle":
			blend = 0.0
		elif clip == &"Launch":
			blend = 0.04
		_player.play(clip, blend)
		_clip = clip
		if first and clip in [&"Watch", &"Beat", &"Glide"]:
			_player.seek(fposmod(seed_value * 0.713, _length(clip)))
	elif not _player.is_playing() and clip != &"Flare":
		_player.play(clip, 0.0)
	if clip == &"Flare":
		_player.seek(maxf(0.0, flare * _length(clip) - delta))
	_player.advance(delta)
