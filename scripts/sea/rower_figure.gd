class_name RowerFigure
extends Node3D
## You in the rowing boat (#278): the kid sits on the thwart facing aft, the
## way you row, a hand on each oar's handle, so the arms pull as the oars
## swing. [BuoyTending] stands them up to climb the buoy ([method stand_up])
## and sits them down again after ([method sit_down]).
##
## The body rows from a rowing clip (#291): each frame the character shows
## the clip ([member StrokeData.clip]) at the moment the [member boat]'s
## stroke is at ([method Rowboat.stroke_time]), so the body and the oars keep
## the same time. A [RowingRig] then puts the hands on the handles and the
## feet on the brace with Godot's two-bone IK, and closes the fingers. On
## top of the clip the shoulders twist into a turn, and resting, it breathes.
##
## The [member character] is a [CharacterModel]: without the art it shows
## the greybox figure instead, which leans the same way, and none of this
## changes anything you do.

## The kid.
@export var character: CharacterModel
## The oars' handles: the port oar's and the starboard oar's. Facing aft, the
## left hand holds the starboard one.
@export var port_grip: Node3D
@export var starboard_grip: Node3D
## How far above a grip's point the middle of the palm rests, in metres. The
## oar's handle is thick (about 7.5 cm), so the grip sits on its shaft just
## inboard of the knob and the palm rides on top of it. Measured on the real
## oars (the fingers' joints stay outside the shaft through a stroke); the
## port grip marker is 3 cm higher because the right hand sits that much lower.
@export var grip_lift: float = 0.075
## How far the fingers close round the handle, as a share of a full grip:
## well short of a fist, so the fingertips rest on the shaft, not in it.
@export_range(0.0, 1.0) var finger_grip: float = 0.5
## Where the kid sits, in this node's space: on the thwart, forward of the
## oarlocks, so the handles come back to the chest at the end of a stroke.
@export var seat: Vector3 = Vector3.ZERO
## The moves: sitting at the oars, and standing on the buoy.
@export var sitting_animation: StringName = &"Sitting_Idle"
@export var standing_animation: StringName = &"Idle"
## The boat whose oars set the stroke. Empty, the parent, if it's a [Rowboat].
@export var boat: Rowboat
## What each elbow bends towards, left then right: behind, below and out
## from it, the way elbows go drawing oars in.
@export var left_elbow_pole: Node3D
@export var right_elbow_pole: Node3D
## Where each foot is braced, and what each knee bends towards (above and
## ahead of it).
@export var left_foot_brace: Node3D
@export var right_foot_brace: Node3D
@export var left_knee_pole: Node3D
@export var right_knee_pole: Node3D
## What the head keeps its eyes on while rowing: a point astern at eye
## height, so the head stays steady as the body swings.
@export var look_astern: Node3D

@export_group("Body")
## How far the shoulders twist towards the oar pulling harder in a full
## turn, in degrees.
@export var twist_degrees: float = 9.0
## How quickly the breath fades as rowing starts, and comes back at rest,
## per second.
@export var settle_rate: float = 4.0
## Resting: how far the breath sways the body, in degrees, and how long one
## breath takes, in seconds.
@export var breath_degrees: float = 1.6
@export var breath_seconds: float = 3.6
## Where the greybox figure bends from, in this node's space: its hips.
@export var greybox_hips: Vector3 = Vector3(0.0, 0.15, 0.0)

## Whether the kid is sitting at the oars.
var seated: bool:
	get:
		return _seated

var _seated: bool = false
## How much the stroke shows, against resting: eased between 0 and 1.
var _rowing: float = 0.0
var _time: float = 0.0
## How far the body leans forward (radians; negative back) and twists to
## its right into a turn: the greybox shows them, and the twist goes to the
## kid on top of the clip.
var _lean: float = 0.0
var _twist: float = 0.0
## The greybox figure's pieces as placed, to lean from.
var _greybox_rest: Dictionary[Node3D, Transform3D] = {}
## What holds the hands and feet, rowing from the clip.
var _rig: RowingRig = null
# A clip acted in the seat instead of the stroke, and how far through it is.
var _act: StringName = &""
var _act_time: float = 0.0


func _ready() -> void:
	if boat == null:
		boat = get_parent() as Rowboat
	if character != null:
		for stand_in: VisualInstance3D in character.stand_ins:
			if stand_in != null and stand_in.get_parent() == self:
				_greybox_rest[stand_in] = stand_in.transform
		_add_rig()
	sit_down()


func _process(delta: float) -> void:
	_time += delta
	if character != null:
		character.shown_clip = boat.stroke.clip if _seated and boat != null else &""
		if _act != &"":
			_act_time += delta
			character.shown_clip = _act
			character.shown_at = minf(_act_time, character.clip_length(_act) - 0.01)
		elif _seated and boat != null:
			character.shown_at = boat.stroke_time()
	if _rig != null:
		_rig.place_targets()
	if _seated and boat != null:
		var stroke: StrokeData = boat.stroke
		var reach: float = stroke.reach_at(boat.stroke_time())
		_lean = deg_to_rad(lerpf(stroke.finish_lean_degrees, stroke.catch_lean_degrees, reach))
		_twist = deg_to_rad(twist_degrees) * boat.turning()
	else:
		_lean = 0.0
		_twist = 0.0
	# Resting, it breathes; rowing, the clip carries the body.
	var stroking: bool = _seated and boat != null and boat.is_stroking()
	_rowing = lerpf(_rowing, 1.0 if stroking else 0.0, 1.0 - exp(-settle_rate * delta))
	if _rig != null:
		var cycle: float = sin(TAU * _time / breath_seconds) if breath_seconds > 0.0 else 0.0
		_rig.set_body(_twist, deg_to_rad(breath_degrees) * cycle * (1.0 - _rowing))
	_lean_greybox()


## The rig holding the hands and feet (rowing from the clip), or null.
func rig() -> RowingRig:
	return _rig


## Leaves the oars for a moment to act [param clip] in the seat, holding its
## last frame. Its right hand stays on its handle if it is a [param one_handed]
## one. Does nothing without it (the clips are private art).
func act(clip: StringName, one_handed: bool = false) -> void:
	if character == null or character.clip_length(clip) <= 0.0:
		return
	_act = clip
	_act_time = 0.0
	_hold_the_oars(false)
	if one_handed and _rig != null and _rig.arms() != null:
		_rig.arms().influence = 1.0
		_rig.free_hand(0, true)
		_rig.free_hand(1, false)


## Takes up the oars again after [method act].
func back_to_the_oars() -> void:
	if _act == &"":
		return
	_act = &""
	_hold_the_oars(true)


func _hold_the_oars(holding: bool) -> void:
	if _rig == null:
		return
	var much: float = 1.0 if holding else 0.0
	if _rig.arms() != null:
		_rig.arms().influence = much
	for side: int in _rig.hands().size():
		_rig.free_hand(side, false)
		_rig.hands()[side].influence = much
	if _rig.head() != null:
		_rig.head().influence = _rig.head_steady * much


## Sits the kid at the oars, facing aft, hands on the handles.
func sit_down() -> void:
	_seated = true
	if character == null:
		return
	character.walks = false
	character.idle_animation = sitting_animation
	character.position = seat
	# The character faces -Z, the bow; turned round it faces aft.
	character.rotation = Vector3(0.0, PI, 0.0)
	if _rig != null:
		_rig.active = true
	character.play(CharacterModel.Pose.IDLE)


## Stands the kid up off the thwart, hands free, facing the way this node
## faces: walking if [param moving] (climbing), else standing still.
func stand_up(moving: bool = false) -> void:
	_seated = false
	if character == null:
		return
	character.idle_animation = standing_animation
	character.shown_clip = &""
	character.position = Vector3.ZERO
	character.rotation = Vector3.ZERO
	character.grip = 0.0
	if _rig != null:
		_rig.active = false
	character.walks = moving
	character.play(CharacterModel.Pose.WALK if moving else CharacterModel.Pose.IDLE)


# Adds the rig that holds the hands on the handles and the feet on the brace.
func _add_rig() -> void:
	_rig = RowingRig.new()
	_rig.name = "RowingRig"
	_rig.character = character
	# Facing aft, the left hand holds the starboard oar.
	_rig.grips = [starboard_grip, port_grip]
	_rig.elbow_poles = [left_elbow_pole, right_elbow_pole]
	if left_foot_brace != null and right_foot_brace != null:
		_rig.foot_braces = [left_foot_brace, right_foot_brace]
		_rig.knee_poles = [left_knee_pole, right_knee_pole]
	_rig.look_at = look_astern
	_rig.grip_lift = grip_lift
	_rig.finger_grip = finger_grip
	add_child(_rig)


# Leans the greybox figure's pieces the way the character would lean, from
# its hips, while it's the one showing. Faces aft, as the character does:
# forward is +Z here, and its right is -X.
func _lean_greybox() -> void:
	if _greybox_rest.is_empty() or (character != null and character.character != null):
		return
	var bend: Basis = Basis(Vector3.UP, -_twist) * Basis(Vector3.RIGHT, _lean)
	var pivot: Transform3D = Transform3D(Basis.IDENTITY, greybox_hips) \
			* Transform3D(bend, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -greybox_hips)
	for piece: Node3D in _greybox_rest:
		piece.transform = pivot * _greybox_rest[piece]
