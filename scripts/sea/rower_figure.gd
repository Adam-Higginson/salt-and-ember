class_name RowerFigure
extends Node3D
## You in the rowing boat (#278): the kid sits on the thwart facing aft, the
## way you row, a hand on each oar's handle, so the arms pull as the oars
## swing. [BuoyTending] stands them up to climb the buoy ([method stand_up])
## and sits them down again after ([method sit_down]).
##
## The [member character] is a [CharacterModel]: without the art it shows
## the greybox figure instead, and none of this changes anything you do.

## The kid.
@export var character: CharacterModel
## The oars' handles: the port oar's and the starboard oar's. Facing aft, the
## left hand holds the starboard one.
@export var port_grip: Node3D
@export var starboard_grip: Node3D
## Where the kid sits, in this node's space: on the thwart, forward of the
## oarlocks, so the handles come back to the chest at the end of a stroke.
@export var seat: Vector3 = Vector3.ZERO
## The moves: sitting at the oars, and standing on the buoy.
@export var sitting_animation: StringName = &"Sitting_Idle"
@export var standing_animation: StringName = &"Idle"

## Whether the kid is sitting at the oars.
var seated: bool:
	get:
		return _seated

var _seated: bool = false


func _ready() -> void:
	sit_down()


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
	character.grip_left = starboard_grip
	character.grip_right = port_grip
	character.grip = 1.0
	character.play(CharacterModel.Pose.IDLE)


## Stands the kid up off the thwart, hands free, facing the way this node
## faces: walking if [param moving] (climbing), else standing still.
func stand_up(moving: bool = false) -> void:
	_seated = false
	if character == null:
		return
	character.idle_animation = standing_animation
	character.position = Vector3.ZERO
	character.rotation = Vector3.ZERO
	character.grip = 0.0
	character.walks = moving
	character.play(CharacterModel.Pose.WALK if moving else CharacterModel.Pose.IDLE)
