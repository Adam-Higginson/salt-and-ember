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
## feet on the brace with Godot's two-bone IK, and closes the fingers.
##
## [member code_rowing] switches back to the rowing this replaced (#278): a
## sitting clip bent by [RowingPose] to a [RowingStance] worked out from the
## stroke, the arms reaching with [ArmReach]. It stays only to compare the
## two in the Animation Lab, and goes once the clip has been judged.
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
## Today's rowing before the clip (#278), to compare in the Animation Lab.
## Set before the rower is ready. Goes once the clip has been judged.
@export var code_rowing: bool = false

@export_group("Code rowing (#278)")
## How far the body leans forward at the catch, and back at the end of the
## drive (negative: past upright), in degrees.
@export var catch_lean_degrees: float = 20.0
@export var finish_lean_degrees: float = -13.0
## How far the shoulders roll forward at the catch (and back at the finish),
## and the head's bob with each stroke, in degrees.
@export var shoulder_roll_degrees: float = 6.0
@export var head_bob_degrees: float = 4.0
## How far the shoulders twist towards the oar pulling harder in a full
## turn, in degrees.
@export var twist_degrees: float = 9.0
## How quickly the body follows the stroke, per second, and settles into
## rowing or rest.
@export var follow_rate: float = 12.0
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
## The stance as shown when there's no character to show it (the greybox).
var _stance: RowingStance = RowingStance.new()
## The greybox figure's pieces as placed, to lean from.
var _greybox_rest: Dictionary[Node3D, Transform3D] = {}
## What holds the hands and feet, rowing from the clip.
var _rig: RowingRig = null


func _ready() -> void:
	if boat == null:
		boat = get_parent() as Rowboat
	if character != null:
		if code_rowing:
			_stance = character.rowing
		for stand_in: VisualInstance3D in character.stand_ins:
			if stand_in != null and stand_in.get_parent() == self:
				_greybox_rest[stand_in] = stand_in.transform
		if not code_rowing:
			_add_rig()
	sit_down()


func _process(delta: float) -> void:
	_time += delta
	if code_rowing:
		_row_by_code(delta)
		return
	if character != null:
		character.shown_clip = boat.stroke.clip if _seated and boat != null else &""
		if _seated and boat != null:
			character.shown_at = boat.stroke_time()
	if _rig != null:
		_rig.place_targets()
	if _seated and boat != null:
		var stroke: StrokeData = boat.stroke
		var reach: float = stroke.reach_at(boat.stroke_time())
		_stance.lean = deg_to_rad(lerpf(stroke.finish_lean_degrees, stroke.catch_lean_degrees,
				reach))
		_stance.twist = deg_to_rad(twist_degrees) * boat.turning()
	else:
		_stance.lean = 0.0
		_stance.twist = 0.0
	# Resting, it breathes; rowing, the clip carries the body.
	var stroking: bool = _seated and boat != null and boat.is_stroking()
	_rowing = lerpf(_rowing, 1.0 if stroking else 0.0, 1.0 - exp(-settle_rate * delta))
	if _rig != null:
		var cycle: float = sin(TAU * _time / breath_seconds) if breath_seconds > 0.0 else 0.0
		_rig.set_body(_stance.twist, deg_to_rad(breath_degrees) * cycle * (1.0 - _rowing))
	_lean_greybox()


## The rig holding the hands and feet (rowing from the clip), or null.
func rig() -> RowingRig:
	return _rig


# Today's rowing before the clip (#278): the body bent to a stance worked out
# from the stroke, easing after it.
func _row_by_code(delta: float) -> void:
	var stroking: bool = _seated and boat != null and boat.is_stroking()
	var settle: float = 1.0 - exp(-settle_rate * delta)
	_rowing = lerpf(_rowing, 1.0 if stroking else 0.0, settle)
	var wanted: RowingStance = RowingStance.new()
	if _seated:
		wanted = rest_stance(_time, deg_to_rad(breath_degrees), breath_seconds)
		if boat != null:
			var drive: float = boat.stroke.finish / boat.stroke.length
			var stroke: RowingStance = stroke_stance(boat.stroke_phase(), drive,
					deg_to_rad(catch_lean_degrees), deg_to_rad(finish_lean_degrees),
					deg_to_rad(shoulder_roll_degrees), deg_to_rad(head_bob_degrees))
			wanted.blend_towards(stroke, _rowing)
			wanted.twist = deg_to_rad(twist_degrees) * boat.turning()
	_stance.blend_towards(wanted, 1.0 - exp(-follow_rate * delta))
	_lean_greybox()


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
	if code_rowing:
		character.grip_left = starboard_grip
		character.grip_right = port_grip
		character.grip_lift = grip_lift
		character.finger_grip = finger_grip
		character.grip = 1.0
	elif _rig != null:
		_rig.active = true
	character.play(CharacterModel.Pose.IDLE)


## How the body sits at [param phase] through a stroke (0 the catch,
## [param drive] the end of the drive, then the recovery back to 1), leaning
## [param catch_lean] forward at the catch and [param finish_lean] at the
## finish (radians), the shoulders rolling [param roll] and the head bobbing
## [param bob]. Each part moves in its turn: legs, body, then arms on the
## drive; arms, body, then legs on the recovery (the arms follow the oars).
static func stroke_stance(phase: float, drive: float, catch_lean: float, finish_lean: float,
		roll: float, bob: float) -> RowingStance:
	var stance: RowingStance = RowingStance.new()
	var through: float = clampf(phase, 0.0, 1.0)
	if through < drive:
		var t: float = through / drive
		stance.legs = lerpf(-1.0, 1.0, smoothstep(0.0, 0.55, t))
		stance.lean = lerpf(catch_lean, finish_lean, smoothstep(0.15, 0.8, t))
		stance.shoulders = lerpf(roll, -roll, smoothstep(0.35, 1.0, t))
	else:
		var u: float = (through - drive) / (1.0 - drive)
		stance.shoulders = lerpf(-roll, roll, smoothstep(0.0, 0.5, u))
		stance.lean = lerpf(finish_lean, catch_lean, smoothstep(0.15, 0.7, u))
		stance.legs = lerpf(1.0, -1.0, smoothstep(0.4, 1.0, u))
	# The head dips as the drive bites and lifts through the recovery.
	stance.nod = bob * sin(TAU * through)
	return stance


## How the body sits resting at the oars, [param seconds] in: breathing,
## swaying [param sway] (radians) forward and back once every
## [param breath] seconds.
static func rest_stance(seconds: float, sway: float, breath: float) -> RowingStance:
	var stance: RowingStance = RowingStance.new()
	var cycle: float = sin(TAU * seconds / breath) if breath > 0.0 else 0.0
	stance.lean = sway * cycle
	stance.shoulders = -sway * 0.6 * cycle
	stance.nod = -sway * 0.3 * cycle
	return stance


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
	var bend: Basis = Basis(Vector3.UP, -_stance.twist) * Basis(Vector3.RIGHT, _stance.lean)
	var pivot: Transform3D = Transform3D(Basis.IDENTITY, greybox_hips) \
			* Transform3D(bend, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -greybox_hips)
	for piece: Node3D in _greybox_rest:
		piece.transform = pivot * _greybox_rest[piece]
