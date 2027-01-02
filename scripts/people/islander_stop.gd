@tool
class_name IslanderStop
extends Marker3D
## One place on an islander's round (#885): the bed they water, the wall they
## mend. Put these, in order, under the node the islander's [Islander] names as
## [member Islander.stops]: they go from one to the next, then home, and round
## again. Drag one to move where they stand; its -Z (the blue arrow's tail) is
## the way they face.

## The animation they do here (a name in their cast file). Empty keeps the idle
## they have at home.
@export var animation: StringName = &""
## How long they stay, in seconds: somewhere between.
@export var seconds: Vector2 = Vector2(12.0, 25.0)
## They only come here while this holds: a flag or fact, or several joined by
## [code]and[/code]. Empty means always.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var when: StringName = &"":
	set(value):
		when = value
		update_configuration_warnings()
## Something they pick up on getting here. They keep it until a stop that
## [member puts_down] it, so the two can be the same stop or a walk apart.
@export var takes: HeldProp
## Something they must already have in their hands to come here: the can, to water
## a second bed. Without it they pass this by.
@export var needs: HeldProp
## Something they put back where it rests before they leave.
@export var puts_down: HeldProp
## Where they put it, if not back where they found it. It stays there until
## it's next moved.
@export var puts_at: Marker3D
## A mattress: they lie down on it here and sleep ([BedRest]). Its -Z points towards the feet.
@export var bed: Node3D
@export_group("Steadying hand")
## A mark on something fixed here that a hand closes on while they stay: a bell
## rope, the edge of a bench. Green arrow along it towards the thumb, blue out
## of the palm.
@export var steadies: Marker3D
## How thick that is (its radius, in metres), and which hand.
@export var steadies_radius: float = 0.015
@export var steadies_left: bool = true
@export_group("")
## Whether they run here.
@export var hurries: bool = false
## Whether they've come for the company: they chat with whoever stands near
## ([Greetings]).
@export var company: bool = false


## Whether they'd come here now, for the story in [param state].
func is_open(state: DialogueState) -> bool:
	return DialogueCondition.holds(String(when), state)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	var problem: String = StoryEntityId.condition_problem(
			StoryRegistry.load_default(), String(when))
	if not problem.is_empty():
		warnings.append("when: %s." % problem)
	return warnings
