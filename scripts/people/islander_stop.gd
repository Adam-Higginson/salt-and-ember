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
