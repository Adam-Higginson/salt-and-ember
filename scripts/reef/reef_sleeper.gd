class_name ReefSleeper
extends Node3D
## The Starback, asleep at the end of the Dark Cut (#1143), and what she makes of you. Swim gently and
## she never knows. A hard kick makes her stir; another, and she turns over: the lantern goes out and the
## water carries you back to the ravine. Hang still by the lantern and it wakes, and so does she.
##
## Her movements are made in Blender, by tools/anim/starback_clips.py. This only chooses between them.

signal stirred
signal turned_over
signal woke
## She has risen out through the roof and is out of sight.
signal went

enum Mood { ASLEEP, STIRRING, TURNING, LEFT_ALONE, WAKING, GONE }

const WHALE: String = "res://assets/third_party/tripo/starback/Starback_01.glb"
const MOVES: String = "res://assets/placeholder/anims/reef/starback.glb"
const SOUNDS: String = "res://assets/audio/reef/"
const COAT: Shader = preload("res://shaders/reef/reef_sleeper.gdshader")
const EYE: Shader = preload("res://shaders/reef/reef_sleeper_eye.gdshader")
const CLIPS: Dictionary[Mood, StringName] = {
	Mood.ASLEEP: &"Starback_Sleep", Mood.STIRRING: &"Starback_Stir", Mood.TURNING: &"Starback_Turn",
	Mood.LEFT_ALONE: &"Starback_Sleep", Mood.WAKING: &"Starback_Rise",
}
## How long each lasts, in seconds: the clips' own lengths.
const STIR: float = 6.6
const TURN: float = 8.6
const RISE: float = 27.0

## Kicking hard for this long is one kick she feels, in seconds. A touch of the button isn't.
const HARD_FOR: float = 0.35
## She feels a kick from this near, in metres, measured from the length of her.
const FEELS: float = 13.0
## Once she stirs you have this long to notice before another kick counts, in seconds.
const GRACE: float = 1.8
## How long she stays easily woken after stirring, and how long the lantern stays out after she turns.
const RESTLESS: float = 12.0
const LEFT_FOR: float = 20.0
## Hanging still this near the lantern, for this long, wakes it.
const LANTERN_NEAR: float = 4.5
const STILL_FROM: float = 1.0
const STILL_FOR: float = 4.5
## The water she moves when she turns: when it comes after she starts, how long it runs, how hard.
const SWELL_AT: float = 2.5
const SWELL_FOR: float = 6.1
const SWELL: float = 5.8
## Where her eyes are in her resting shape. She isn't quite the same on both sides.
const EYES: Array[Vector3] = [Vector3(2.08, 1.02, 5.88), Vector3(-2.15, 1.02, 5.88)]
const EYE_SIZE: Vector3 = Vector3(0.17, 0.21, 0.27)
## The warm light an open eye throws on her own cheek, so that it is seen from the lantern.
const EYE_LIGHT: float = 2.6
## Her gold specks, breathed out and breathed in. Under about 1.2 the dark takes them.
const SPECKS: Vector2 = Vector2(1.5, 2.9)

## The lantern beside her.
@export var lantern: ReefLantern

var mood: Mood = Mood.ASLEEP
## Seconds in this mood.
var since: float = 0.0

var _hard: float = 0.0
var _restless: float = 0.0
var _body: Node3D
var _clip: AnimationPlayer
var _coat: ShaderMaterial
var _solid: CollisionShape3D
var _eyes: Array[ShaderMaterial] = []
var _eye_lights: Array[OmniLight3D] = []
var _breathing: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D
var _swell: ReefStream


func _ready() -> void:
	_lay_her_down()
	_breathing = _speaker(-4.0)
	var breath: AudioStreamOggVorbis = (load(SOUNDS + "asleep.ogg") as AudioStreamOggVorbis) \
			.duplicate() as AudioStreamOggVorbis
	breath.loop = true
	_breathing.stream = breath
	_voice = _speaker(0.0)
	_swell = ReefStream.new()
	_swell.name = "Swell"
	_swell.speed = 0.0
	_swell.round = 8.0
	_swell.curve = Curve3D.new()
	# It starts well past her tail: a stream is slack for its first few metres.
	for spot: Vector3 in [Vector3(41.0, -23.5, -60.5), Vector3(27.0, -23.5, -60.5), Vector3(18.0, -22.8, -60.0), ReefCut.DARKEST,
			ReefCut.MOUTH, Vector3(-4.0, -16.5, -56.0)]:
		_swell.curve.add_point(spot)
	_swell.top_level = true
	add_child(_swell)


## What she makes of this tick: where the swimmer is, whether they are kicking hard,
## and how long they have kept still. [param inside] is whether they are in the cut at all.
func feel(delta: float, here: Vector3, kicks: bool, still_for: float, inside: bool) -> void:
	since += delta
	_restless = maxf(_restless - delta, 0.0)
	_hard = _hard + delta if inside and kicks and _far_from_her(here) < FEELS else 0.0
	var kicked: bool = _hard >= HARD_FOR
	var coaxed: float = 0.0
	match mood:
		Mood.ASLEEP:
			if kicked:
				_be(Mood.TURNING if _restless > 0.0 else Mood.STIRRING)
			elif inside and lantern != null and here.distance_to(lantern.light_at()) < LANTERN_NEAR:
				coaxed = clampf((still_for - STILL_FROM) / (STILL_FOR - STILL_FROM), 0.0, 1.0)
				if coaxed >= 1.0:
					_be(Mood.WAKING)
		Mood.STIRRING:
			if kicked and since > GRACE:
				_be(Mood.TURNING)
			elif since >= STIR:
				_restless = RESTLESS
				_be(Mood.ASLEEP)
		Mood.TURNING:
			if since >= TURN:
				_be(Mood.LEFT_ALONE)
		Mood.LEFT_ALONE:
			if since >= LEFT_FOR:
				_be(Mood.ASLEEP)
		Mood.WAKING:
			if since >= RISE:
				_be(Mood.GONE)
	if lantern != null:
		lantern.coaxed = coaxed
	_swell.speed = swell_at(since) if mood == Mood.TURNING else 0.0


## How hard the water runs, [param seconds] after she starts to turn.
static func swell_at(seconds: float) -> float:
	var on: float = seconds - SWELL_AT
	return SWELL * smoothstep(0.0, 0.8, on) * (1.0 - smoothstep(SWELL_FOR - 1.5, SWELL_FOR, on))


## Whether she is still down there.
func is_here() -> bool:
	return mood != Mood.GONE


## Her part of the picture and the sound. [param heard] is whether anybody is near enough to hear.
func show_her(heard: bool) -> void:
	var sleeping: bool = CLIPS.get(mood, &"") == &"Starback_Sleep"
	var breathes: bool = heard and sleeping
	if _breathing.playing != breathes:
		_breathing.playing = breathes
		if breathes and _clip != null:
			_clip.seek(0.0)
	if _coat == null:
		return
	var shine: float = lerpf(SPECKS.x, SPECKS.y,
			ReefCut.breath_at(_breathing.get_playback_position() if breathes else 0.0))
	var open: float = 0.0
	if mood == Mood.STIRRING or mood == Mood.TURNING:
		# A flare as she is touched, gone before she settles.
		var length: float = STIR if mood == Mood.STIRRING else TURN
		shine += 2.2 * smoothstep(0.2, 0.9, since) * (1.0 - smoothstep(1.4, length - 0.5, since))
	elif mood == Mood.WAKING:
		shine = lerpf(SPECKS.x, 3.8, smoothstep(0.5, 5.0, since))
		open = eye_at(since)
	_coat.set_shader_parameter(&"shine", shine)
	# Awake, she can be seen all the way up and out.
	var seen: float = smoothstep(4.0, 9.0, since) if mood == Mood.WAKING else 0.0
	_coat.set_shader_parameter(&"lost", Vector2(21.0, 15.0).lerp(Vector2(70.0, 45.0), seen))
	for eye: ShaderMaterial in _eyes:
		eye.set_shader_parameter(&"open", open)
	for light: OmniLight3D in _eye_lights:
		light.visible = open > 0.01
		light.light_energy = EYE_LIGHT * open


## How far open her eye is, [param seconds] into waking: slowly, as if it were heavy, and one blink.
static func eye_at(seconds: float) -> float:
	var opened: float = 0.45 * smoothstep(1.2, 2.6, seconds) + 0.55 * smoothstep(3.0, 4.4, seconds)
	var blink: float = smoothstep(6.0, 6.35, seconds) * (1.0 - smoothstep(6.45, 7.0, seconds))
	return opened * (1.0 - blink)


## Whether going from one mood to another begins a new movement. Left alone and asleep are the same
## sleep: begun again, her body would fall out of time with the sound of her breath.
static func moves_anew(from: Mood, to: Mood) -> bool:
	return CLIPS.has(to) and CLIPS.get(from, &"") != CLIPS[to]


func _be(next: Mood) -> void:
	var anew: bool = moves_anew(mood, next)
	mood = next
	since = 0.0
	_hard = 0.0
	if _clip != null and anew:
		_clip.play(CLIPS[next], 0.5)
		_clip.seek(0.0)
	if _solid != null:
		# Nobody is caught by her as she goes, or pinned against her by the swell.
		_solid.set_deferred(&"disabled", next in [Mood.TURNING, Mood.WAKING, Mood.GONE])
	match next:
		Mood.STIRRING:
			_say("starback_stir.wav", -5.0)
			stirred.emit()
		Mood.TURNING:
			_say("starback_turn.wav", -2.0)
			if lantern != null:
				lantern.go_out()
			turned_over.emit()
		Mood.ASLEEP:
			if lantern != null:
				lantern.kindle()
		Mood.WAKING:
			if lantern != null:
				lantern.wake_up()
			_say("starback_wake.wav", -3.0)
			woke.emit()
		Mood.GONE:
			if _body != null:
				_body.hide()
				_clip.stop(true)
			went.emit()


func _far_from_her(here: Vector3) -> float:
	var nose: Vector3 = ReefCut.BED + Vector3(-9.0, 0.0, 0.0)
	return here.distance_to(Geometry3D.get_closest_point_to_segment(here, nose,
			ReefCut.BED + Vector3(9.0, 0.0, 0.0)))


func _say(sound: String, volume: float) -> void:
	_voice.stream = load(SOUNDS + sound) as AudioStream
	_voice.volume_db = volume
	_voice.play()


func _speaker(volume: float) -> AudioStreamPlayer3D:
	var speaker: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	speaker.position = ReefCut.BED + Vector3(-6.0, 0.0, 0.0)
	speaker.unit_size = 7.0
	speaker.max_distance = 45.0
	speaker.max_db = 0.0
	speaker.volume_db = volume
	speaker.attenuation_filter_cutoff_hz = 20500.0
	add_child(speaker)
	return speaker


# Her model isn't on every machine: without it the room is empty, and all the rest still happens.
func _lay_her_down() -> void:
	if not ResourceLoader.exists(WHALE):
		return
	_body = (load(WHALE) as PackedScene).instantiate() as Node3D
	_body.name = "Sleeper"
	add_child(_body)
	_body.position = ReefCut.BED
	_body.rotation.y = ReefCut.HEADING
	for node: Node in _body.find_children("*", "MeshInstance3D", true, false):
		var drawn: MeshInstance3D = node as MeshInstance3D
		var own: StandardMaterial3D = drawn.get_active_material(0) as StandardMaterial3D
		if own == null:
			continue
		_coat = ShaderMaterial.new()
		_coat.shader = COAT
		_coat.set_shader_parameter(&"skin", own.albedo_texture)
		_coat.set_shader_parameter(&"embers", own.emission_texture)
		drawn.material_override = _coat
		# She leaves her resting place by a long way, and must not be left out of the picture for it.
		drawn.extra_cull_margin = 60.0
	_clip = _body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var bones: Skeleton3D = _body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_teach(_clip)
	_open_her_eyes(bones)
	var middle: BoneAttachment3D = _held_by(bones, "Chest")
	var solid: AnimatableBody3D = AnimatableBody3D.new()
	solid.sync_to_physics = false
	_solid = CollisionShape3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 2.2
	shape.height = 19.0
	_solid.shape = shape
	solid.add_child(_solid)
	middle.add_child(solid)
	solid.transform = _rest_of(bones, "Chest").affine_inverse() \
			* Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)
	_clip.play(CLIPS[Mood.ASLEEP])


func _teach(player: AnimationPlayer) -> void:
	var made: Node = (load(MOVES) as PackedScene).instantiate()
	var from: AnimationPlayer = made.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var library: AnimationLibrary = player.get_animation_library(&"").duplicate() as AnimationLibrary
	player.remove_animation_library(&"")
	for clip: StringName in from.get_animation_list():
		var move: Animation = from.get_animation(clip).duplicate() as Animation
		move.loop_mode = Animation.LOOP_LINEAR if clip == CLIPS[Mood.ASLEEP] else Animation.LOOP_NONE
		library.add_animation(clip, move)
	player.add_animation_library(&"", library)
	made.free()


func _open_her_eyes(bones: Skeleton3D) -> void:
	var head: BoneAttachment3D = _held_by(bones, "Head")
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	for spot: Vector3 in EYES:
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = EYE
		_eyes.append(paint)
		var eye: MeshInstance3D = MeshInstance3D.new()
		eye.mesh = ball
		eye.material_override = paint
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.extra_cull_margin = 60.0
		head.add_child(eye)
		eye.transform = _rest_of(bones, "Head").affine_inverse() * Transform3D(
				Basis.from_scale(EYE_SIZE), spot)
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = Color(1.0, 0.72, 0.36)
		light.omni_range = 4.5
		light.visible = false
		head.add_child(light)
		light.transform = _rest_of(bones, "Head").affine_inverse() * Transform3D(Basis.IDENTITY,
				spot + Vector3(signf(spot.x) * 0.9, 0.1, 0.2))
		_eye_lights.append(light)


func _held_by(bones: Skeleton3D, bone: String) -> BoneAttachment3D:
	var held: BoneAttachment3D = BoneAttachment3D.new()
	held.name = "At" + bone
	bones.add_child(held)
	held.bone_name = bone
	return held


func _rest_of(bones: Skeleton3D, bone: String) -> Transform3D:
	return bones.get_bone_global_rest(bones.find_bone(bone))
