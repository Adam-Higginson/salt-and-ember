class_name ShapeFace
extends FacePerformer
## Moves a face made of blend shapes (#409, the VRoid head on a Meshy body):
## it blinks, lets the eyes drift, and wears a mood that follows what the
## character is doing (a cut of the knife, a dodge, something held up).
## Put one beside a [CharacterModel] and point [member model] at it. On a
## character whose meshes have none of these shapes it does nothing.

## The moods, and the blend shape each one is.
const MOODS: Dictionary[StringName, StringName] = {
	&"joy": &"Fcl_ALL_Joy",
	&"fun": &"Fcl_ALL_Fun",
	&"sorrow": &"Fcl_ALL_Sorrow",
	&"angry": &"Fcl_ALL_Angry",
	&"surprised": &"Fcl_ALL_Surprised",
}
## The shape that shuts the eyes.
const BLINK_SHAPE: StringName = &"Fcl_EYE_Close"
const SPEECH_SHAPE: StringName = &"Fcl_MTH_A"
## The mouth of "oh" and of "ee", for a character who [member CharacterParts.speaks_in_vowels].
const ROUND_SHAPE: StringName = &"Fcl_MTH_O"
const WIDE_SHAPE: StringName = &"Fcl_MTH_E"
## The letters each of the two is for. Every other vowel is the open mouth.
const VOWEL_SHAPES: Dictionary[String, StringName] = {
	"o": ROUND_SHAPE, "u": ROUND_SHAPE, "w": ROUND_SHAPE,
	"e": WIDE_SHAPE, "i": WIDE_SHAPE, "y": WIDE_SHAPE,
}
## How quickly the lips go from one vowel's shape to the next: higher is sooner.
const LIP_SPEED: float = 24.0
## How long the lips stay on a vowel before the next letter can move them. The words are
## written out far faster than anybody talks, and lips that followed every letter would flutter.
const VOWEL_HELD: float = 0.12
## Moods that shut or narrow the eyes themselves: a blink on top would
## push the lids through the cheek, so it's held back by the mood's weight.
const EYES_OWN: Array[StringName] = [&"joy", &"fun"]
## The eye bones, and how far they drift, in degrees.
const EYE_BONES: Array[StringName] = [&"LeftEye", &"RightEye"]
const WANDER: Vector2 = Vector2(7.0, 3.0)
## The demo's keys: a mood on each, and 0 for none.
const DEMO_KEYS: Dictionary[Key, StringName] = {
	KEY_1: &"joy",
	KEY_2: &"fun",
	KEY_3: &"sorrow",
	KEY_4: &"angry",
	KEY_5: &"surprised",
	KEY_0: &"",
}

## Seconds between blinks: the least and the most.
@export var blink_every: Vector2 = Vector2(2.2, 5.5)
## Seconds a mood takes to come or go.
@export var mood_seconds: float = 0.18
## Seconds between the small smiles of a character standing idle: the least
## and the most. Each lasts [member smile_seconds].
@export var smile_every: Vector2 = Vector2(6.0, 12.0)
@export var smile_seconds: float = 2.5
## Lets the number keys set a mood, to try the face by hand, and 9 swap
## the twins.
@export var demo_keys: bool = false
## Seeds the blinks and the drifting, so tests can repeat them.
@export var chance_seed: int = 0:
	set(value):
		chance_seed = value
		_chance.seed = value

## Each mood's weight now.
var weights: Dictionary[StringName, float] = {}
## A personal material for a painted mouth that follows the jaw.
var mouth_material: ShaderMaterial
## Per actor, since two people wearing the same skin can look different ways.
var eye_material: ShaderMaterial
## How shut the eyes are now by blinking, 0 to 1.
var lid: float = 0.0
## Hold the normal blink closed during sleep. Releasing plays the opening half.
var eyes_closed: bool = false
## A sustained eye closure for a directed performance. Natural blinks continue underneath.
var closed_amount: float = 0.0
## A mood asked for by hand ([method express]): it wins over what the
## character is doing until it is cleared with an empty name.
var asked: StringName = &""
var asked_weight: float = 1.0
## What the eyes keep on, when a cutscene says so: a thing to look at, or
## straight ahead. Without either they drift.
var look_target: Node3D = null
var looks_ahead: bool = false

var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _blink_at: float = -1.0
var _next_blink: float = 2.0
var _next_smile: float = 4.0
var _smile_left: float = 0.0
var _gaze: Vector2 = Vector2.ZERO
var _gaze_wanted: Vector2 = Vector2.ZERO
var _gaze_rate: float = -1.0
var _mood_time: float = -1.0
var _mood_elapsed: float = 0.0
var _mood_from: Dictionary[StringName, float] = {}
var _next_gaze: float = 1.0
var _rig: Skeleton3D = null
var _meshes: Array[MeshInstance3D] = []
var _shapes: Array[Dictionary] = []
var _mouth: float = 0.0
var _opening: float = 0.0
var _voicing: bool = false
var _vowel: StringName = SPEECH_SHAPE
var _vowel_for: float = VOWEL_HELD
var _quiet_for: float = 0.0
var _lips: Dictionary[StringName, float] = {SPEECH_SHAPE: 0.0, ROUND_SHAPE: 0.0, WIDE_SHAPE: 0.0}


func _init() -> void:
	for mood: StringName in MOODS:
		weights[mood] = 0.0


func _ready() -> void:
	# An authored seed wins.
	if Seeding.is_on() and chance_seed == 0:
		_chance.seed = Seeding.seed_for(self, &"shape_face")


## Each neighbour starts at a different point in their first blink and glance.
func quiet_rest(identity: int) -> void:
	chance_seed = identity
	smile_seconds = 0.0
	_smile_left = 0.0
	_next_blink = _chance.randf_range(0.3, blink_every.y)
	_next_gaze = _chance.randf_range(0.1, 2.6)


func _process(delta: float) -> void:
	if model == null:
		return
	var mood: StringName = asked
	var weight: float = asked_weight
	if mood == &"":
		_smile_left = maxf(_smile_left - delta, 0.0)
		if smile_seconds > 0.0 and model.pose == CharacterModel.Pose.IDLE and model.hold_up <= 0.0:
			_next_smile -= delta
			if _next_smile <= 0.0:
				_next_smile = _chance.randf_range(smile_every.x, smile_every.y)
				_smile_left = smile_seconds
		mood = mood_for(model.pose, model.hold_up > 0.0, _smile_left > 0.0)
		weight = strength_for(model.pose, model.hold_up > 0.0)
	advance(delta, mood, weight)
	_find_face()
	_show()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not demo_keys or key == null or not key.pressed or key.echo:
		return
	if DEMO_KEYS.has(key.keycode):
		express(DEMO_KEYS[key.keycode])
	elif key.keycode == KEY_9:
		# The other twin, to compare the two faces in the same place.
		var girl: bool = Game.look == PlayerLook.Body.GIRL
		Game.set_look(PlayerLook.Body.BOY if girl else PlayerLook.Body.GIRL)


## Wears [param mood] (one of [constant MOODS]) at [param weight] until told
## otherwise; an empty name goes back to following what the character does.
func express(mood: StringName, weight: float = 1.0) -> void:
	_mood_time = -1.0
	asked = mood if MOODS.has(mood) else &""
	asked_weight = clampf(weight, 0.0, 1.0)


## A blend-shape face.
func kind() -> FaceMoods.Kind:
	return FaceMoods.Kind.SHAPES


## See [method FacePerformer.set_mood]. [code]neutral[/code] holds a calm face
## against whatever the character is doing; [code]auto[/code] lets it follow
## what the character does again. Others fade out, over [param seconds].
func set_mood(called: StringName, intensity: float = 1.0, seconds: float = -1.0) \
		-> FaceMoods.Support:
	var how: FaceMoods.Support = FaceMoods.support(FaceMoods.Kind.SHAPES, called)
	if how == FaceMoods.Support.NONE:
		return how
	_mood_time = seconds
	_mood_elapsed = 0.0
	if seconds > 0.0:
		_mood_from = weights.duplicate()
	if called == StringName(FaceMoods.AUTO):
		asked = &""
		asked_weight = 1.0
		return how
	var wanted: Dictionary = FaceMoods.target(FaceMoods.Kind.SHAPES, called, intensity)
	# Neutral holds a calm face: a name that is no mood's, so all ease away.
	asked = wanted["name"] if called != &"neutral" else &"calm"
	asked_weight = wanted["weight"]
	return how


## Looks at [param target] and goes on looking as it moves.
func gaze_at(target: Node3D, seconds: float = -1.0) -> void:
	look_target = target
	looks_ahead = false
	_gaze_rate = seconds


## Looks straight ahead and stops drifting.
func gaze_ahead(seconds: float = -1.0) -> void:
	look_target = null
	looks_ahead = true
	_gaze_rate = seconds


## Lets the eyes drift again and the mood follow what the character does.
func release() -> void:
	look_target = null
	looks_ahead = false
	_gaze_rate = -1.0
	_mood_time = -1.0
	asked = &""


## The eye bones' turn, in degrees, for a gaze from [method FacePerformer.gaze_towards]:
## positive x turns to the character's left, and positive y turns the eyes
## down (a turn about the character's side, with its face along +Z), which is
## the gaze's own sign: negative is up.
static func eyes_for(gaze: Vector2) -> Vector2:
	return Vector2(gaze.x * EYE_ASIDE_DEGREES, gaze.y * EYE_UP_DEGREES)


## Whether [param rig] carries a face of blend shapes
## this can move.
static func has_shapes(rig: Skeleton3D) -> bool:
	if rig == null:
		return false
	for child: Node in rig.get_children():
		var mesh_node: MeshInstance3D = child as MeshInstance3D
		var shaped: bool = mesh_node != null and mesh_node.mesh is ArrayMesh
		if shaped and mesh_node.find_blend_shape_by_name(BLINK_SHAPE) >= 0:
			return true
	return false


## The mood a character wears for what it is doing; empty for none.
static func mood_for(pose: CharacterModel.Pose, holding_up: bool, smiling: bool) -> StringName:
	if holding_up:
		return &"joy"
	match pose:
		CharacterModel.Pose.STRIKE, CharacterModel.Pose.CHARGE, CharacterModel.Pose.PARRY:
			return &"angry"
		CharacterModel.Pose.DODGE:
			return &"surprised"
		CharacterModel.Pose.RECOVER:
			return &"fun"
	return &"fun" if smiling else &""


## How strongly that mood is worn, 0 to 1.
static func strength_for(pose: CharacterModel.Pose, holding_up: bool) -> float:
	if holding_up:
		return 1.0
	match pose:
		CharacterModel.Pose.STRIKE, CharacterModel.Pose.CHARGE:
			return 0.85
		CharacterModel.Pose.DODGE:
			return 0.8
		CharacterModel.Pose.PARRY:
			return 0.5
	return 0.55


## Moves the numbers on by [param delta] seconds: [param mood] eases towards
## [param weight] and every other mood away, and the blinks come and go.
func advance(delta: float, mood: StringName, weight: float) -> void:
	_mouth = move_toward(_mouth, _opening, delta * 9.0)
	for shape: StringName in _lips:
		var parted: float = _opening if shape == _vowel else 0.0
		_lips[shape] = lerpf(_lips[shape], parted, 1.0 - exp(-LIP_SPEED * delta))
	_vowel_for += delta
	_quiet_for += delta
	# A vowel's shape is held while the words keep coming; a jaw that only opens and shuts is not.
	var held: bool = _speaks_in_vowels() and _quiet_for < VOWEL_HELD
	_opening = move_toward(_opening, 0.0, delta * (1.5 if held else 5.5))
	# A timed cue describes the whole gesture, even for a half-smile or
	# when another cue interrupts it. Keep spontaneous reactions rate-based.
	var timed: bool = _mood_time >= 0.0
	var progress: float = 1.0
	if _mood_time > 0.0:
		_mood_elapsed += delta
		progress = smoothstep(0.0, _mood_time, _mood_elapsed)
	var step: float = delta / maxf(mood_seconds, 0.001)
	for each: StringName in MOODS:
		var wanted: float = weight if each == mood else 0.0
		if not timed:
			weights[each] = move_toward(weights[each], wanted, step)
		elif progress < 1.0:
			weights[each] = lerpf(_mood_from[each], wanted, progress)
		else:
			weights[each] = wanted
	if timed and progress >= 1.0:
		_mood_time = -1.0
	if eyes_closed:
		_blink_at = FaceRig.BLINK_SHUT + FaceRig.BLINK_HELD
		lid = 1.0
	elif _blink_at >= 0.0:
		_blink_at += delta
		lid = FaceRig.blink_amount(_blink_at)
		if _blink_at > FaceRig.BLINK_SHUT + FaceRig.BLINK_HELD + FaceRig.BLINK_OPEN:
			_blink_at = -1.0
			lid = 0.0
	else:
		_next_blink -= delta
		if _next_blink <= 0.0:
			blink()
	_next_gaze -= delta
	if _next_gaze <= 0.0:
		_next_gaze = _chance.randf_range(0.8, 2.6)
		_gaze_wanted = Vector2(_chance.randf_range(-1.0, 1.0), _chance.randf_range(-1.0, 1.0)) * WANDER
	var wanted_gaze: Vector2 = _gaze_wanted
	if look_target != null and is_instance_valid(look_target):
		wanted_gaze = eyes_for(gaze_towards(model, look_point(look_target)))
	elif looks_ahead:
		wanted_gaze = Vector2.ZERO
	elif eye_material != null and model != null and is_instance_valid(model.watch):
		wanted_gaze = eyes_for(gaze_towards(model, look_point(model.watch)))
	var rate: float = 14.0 if _gaze_rate < 0.0 else 3.0 / maxf(_gaze_rate, 0.001)
	_gaze = _gaze.lerp(wanted_gaze, clampf(delta * rate, 0.0, 1.0))


## Blinks now.
func blink() -> void:
	_blink_at = 0.0
	_next_blink = _chance.randf_range(blink_every.x, blink_every.y)


## How far the blink shape is on now: the blink, held back by the moods that
## narrow the eyes themselves.
func blink_weight() -> float:
	var own: float = 0.0
	for mood: StringName in EYES_OWN:
		own = maxf(own, weights[mood])
	return maxf(closed_amount, lid * (1.0 - own))


## Open on vowels, then relax through the consonants and pauses between words.
func speak_letter(letter: String) -> void:
	if _speaks_in_vowels():
		_shape_letter(letter.to_lower())
		return
	if letter.to_lower() in ["a", "e", "i", "o", "u", "y"]:
		_voicing = true
		_opening = 0.82
		if _parts() != null:
			_opening = _parts().speech_opening
	elif letter.to_lower() in ["b", "m", "p", " "]:
		_opening = 0.0


## How far the mouth is in [param shape] now, for a character who speaks in vowels.
func lips(shape: StringName) -> float:
	return _lips.get(shape, 0.0)


func _speaks_in_vowels() -> bool:
	return _parts() != null and _parts().speaks_in_vowels


# The cast file they are drawn from: the one being tried on, if somebody is.
func _parts() -> CharacterParts:
	if not is_instance_valid(model) or model.parts_override == null:
		return null
	return model.chosen_parts(Game.look)


func _shape_letter(letter: String) -> void:
	_quiet_for = 0.0
	if letter in [".", "!", "?"]:
		_opening = 0.0
	elif _vowel_for < VOWEL_HELD:
		return
	elif letter in ["a", "e", "i", "o", "u", "w", "y"]:
		_voicing = true
		_vowel_for = 0.0
		_vowel = VOWEL_SHAPES.get(letter, SPEECH_SHAPE)
		_opening = _parts().speech_opening
	elif letter in ["b", "m", "p", " ", ","]:
		_opening = 0.0
	else:
		_opening *= 0.55


# The meshes with the face's shapes, looked for again when the character is rebuilt.
func _find_face() -> void:
	if model.skeleton == _rig and (_rig == null or not _meshes.is_empty()):
		return
	_rig = model.skeleton
	_meshes.clear()
	_shapes.clear()
	if _rig == null:
		return
	for child: Node in _rig.get_children():
		var mesh_node: MeshInstance3D = child as MeshInstance3D
		if mesh_node == null or not mesh_node.mesh is ArrayMesh:
			continue
		var found: Dictionary[StringName, int] = {}
		for shape: StringName in MOODS.values() + [BLINK_SHAPE, SPEECH_SHAPE, ROUND_SHAPE, WIDE_SHAPE]:
			var index: int = mesh_node.find_blend_shape_by_name(shape)
			if index >= 0:
				found[shape] = index
		if not found.is_empty():
			_meshes.append(mesh_node)
			_shapes.append(found)


func _show() -> void:
	if eye_material != null:
		var gaze: Vector2 = _gaze / Vector2(EYE_ASIDE_DEGREES, -EYE_UP_DEGREES)
		eye_material.set_shader_parameter(&"eye_motion", Vector3(gaze.x, gaze.y, blink_weight()))
	if _voicing and mouth_material != null:
		mouth_material.set_shader_parameter(&"fern_opening", _mouth)
	for at: int in _meshes.size():
		var mesh_node: MeshInstance3D = _meshes[at]
		if not is_instance_valid(mesh_node):
			_rig = null
			return
		var found: Dictionary[StringName, int] = _shapes[at]
		for mood: StringName in MOODS:
			if found.has(MOODS[mood]):
				mesh_node.set_blend_shape_value(found[MOODS[mood]], weights[mood])
		if found.has(BLINK_SHAPE):
			mesh_node.set_blend_shape_value(found[BLINK_SHAPE], blink_weight())
		if _voicing and _speaks_in_vowels():
			for shape: StringName in _lips:
				if found.has(shape):
					mesh_node.set_blend_shape_value(found[shape], _lips[shape])
		elif _voicing and found.has(SPEECH_SHAPE):
			mesh_node.set_blend_shape_value(found[SPEECH_SHAPE], _mouth)
	if _mouth == 0.0 and _opening == 0.0 and _lips.values().max() < 0.002:
		_voicing = false
	if _rig == null or _meshes.is_empty():
		return
	for bone_name: StringName in EYE_BONES:
		var bone: int = _rig.find_bone(bone_name)
		if bone < 0:
			continue
		# Turned from rest about the character's own up and side, whichever way the bone's axes lie.
		var rest_global: Basis = _rig.get_bone_global_rest(bone).basis.orthonormalized()
		var wanted: Basis = Basis(Vector3.UP, deg_to_rad(_gaze.x)) * Basis(Vector3.RIGHT, deg_to_rad(_gaze.y))
		var local: Basis = rest_global.inverse() * wanted * rest_global
		var rest: Quaternion = _rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(bone, rest * local.get_rotation_quaternion())
