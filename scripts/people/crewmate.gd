class_name Crewmate
extends StaticBody3D
## Somebody aboard you can talk to. Stand in front of them and Interact, and
## the conversation named in [member talk] begins; they turn to face you
## while you talk, and back to what they were doing after.
##
## Who they are is data: a [Person] for their name, and a dialogue script
## for what they say. Nothing about any one character lives here.

## The group every crewmate joins, so a cutscene can find them by name.
const GROUP: StringName = &"crew"

## Who this is: their name shows on the prompt and in the dialogue box.
@export var person: Person
## The conversation Interact starts: a file in [code]data/dialogue[/code].
@export var talk: StringName = &""
## How fast they turn to face you, in degrees a second.
@export var turn_speed: float = 240.0
## Whether they start at a knife swung near them, things thrown at them and you
## flying past (#949, see [Onlooker]). On for everybody: turning it off is the
## deliberate act.
@export var reacts: bool = true

## Their head, where their words come from: what they say in passing floats
## up beside it in a speech bubble (see [Speaker] and [Chatter]).
var head: Speaker:
	get:
		return _head

## A cutscene is directing them (#328): their routine waits, whether it's an
## [Islander]'s round or a [ScheduleRunner]'s rows. A cue that names them in
## [ActorCues] sets it, and it stays on after the cutscene ends so they keep
## standing where it left them; [code]@home[/code] clears it.
var directed: bool = false:
	set(value):
		directed = value
		# Whoever takes them in hand has all of them, until they say otherwise.
		at_ease = false
## Set for somebody [member directed] who has nothing left to perform: a finished
## cutscene has only left them standing there. Their routine still waits, but they
## start at things like anybody else ([Onlooker]).
var at_ease: bool = false
## They carry something no [HandClasp] is holding for them, which would be left
## hanging if they swung round: startled, only their head turns.
var hands_full: bool = false
## They only look at their work: startled, they look up from it at once, rather
## than keeping their eyes where a script has put them.
var looks_up: bool = false

## In a seat they look round at you, and the body stays where the seat has it.
var keeps_seat: bool = false
## Asleep where you can see them ([BedRest]): nobody greets them, and noise doesn't wake them.
var asleep: bool = false

## The way the model is turning to face, as a turn about the up axis in the
## body's own space. 0 is the way they stand when left alone.
var _facing: float = 0.0

@onready var _model: Node3D = $Model
@onready var _reach: Interactable3D = $Reach
@onready var _head: Speaker = $Head


func _ready() -> void:
	add_to_group(GROUP)
	_reach.interacted.connect(start_talking)
	_reach.describe_interact = func(_player: Player3D) -> String: return prompt()
	if reacts and not has_node(^"Onlooker"):
		var onlooker: Onlooker = Onlooker.new()
		onlooker.name = "Onlooker"
		add_child(onlooker)


func _process(delta: float) -> void:
	_model.rotation.y = rotate_toward(_model.rotation.y, _facing,
			deg_to_rad(turn_speed) * delta)


## What Interact would do, for the HUD: "Talk to Captain".
func prompt() -> String:
	if talk == &"" or person == null:
		return ""
	return "Talk to %s" % person.display_name


## Starts this crewmate's conversation with [param player]. Returns whether
## it started.
func start_talking(player: Player3D) -> bool:
	var conversation: Conversation = Conversation.find(self)
	if conversation == null or talk == &"":
		return false
	return conversation.begin(talk, player, self)


## Counts every time somebody turns them, so whoever turned them knows whether
## they've been turned since.
var turns: int = 0


## Turns to face [param point], a place in the world.
func face_towards(point: Vector3) -> void:
	if keeps_seat:
		return
	var away: Vector3 = to_local(point)
	if Vector2(away.x, away.z).length() < 0.01:
		return
	_facing = atan2(-away.x, -away.z)
	turns += 1


## Finishes the turn at once, for somebody placed where nobody saw them arrive.
func snap_turn() -> void:
	_model.rotation.y = _facing


## The turn from how they stand, in radians: what [method face_towards] sets,
## so it can be put back.
var facing: float:
	get:
		return _facing
	set(angle):
		_facing = angle
		turns += 1


## Whether they've finished turning, to within [param near] radians.
func has_turned(near: float) -> bool:
	return absf(angle_difference(_model.rotation.y, _facing)) <= near


## Turns back to how they stand when left alone.
func rest() -> void:
	_facing = 0.0


## Whether they've turned from the way they stand, to face somebody.
func is_turned_away() -> bool:
	return absf(angle_difference(_model.rotation.y, 0.0)) > 0.25


## Whether they're about. Away, they can't be seen, bumped into or talked
## to, as if they'd left the room: a cutscene uses this to bring someone in.
func set_present(present: bool) -> void:
	visible = present
	# A disabled body is also taken out of the physics world.
	process_mode = Node.PROCESS_MODE_INHERIT if present else Node.PROCESS_MODE_DISABLED


## Whether a cutscene or a script is busy with them just now.
func is_performing() -> bool:
	return directed and not at_ease


## Whether they're about (see [method set_present]).
func is_present() -> bool:
	return visible and process_mode != Node.PROCESS_MODE_DISABLED
