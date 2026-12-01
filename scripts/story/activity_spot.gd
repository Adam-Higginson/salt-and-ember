@tool
class_name ActivitySpot
extends Marker3D
## A place somebody does something (#326): the bench to sit on, the net to
## mend. Drag in `scenes/story/activity_spot.tscn`, give it an
## [member activity] tag and the [member animation] to play there. An NPC's
## [ScheduleRow] asks for a tag; the NPC walks to a free spot with it, faces
## the way this marker's -Z points, and plays the animation. One person at a
## time: while somebody is here it is occupied.

## The group every spot is in.
const GROUP: StringName = &"activity_spots"

## Emitted when somebody takes the spot or leaves it.
signal occupant_changed(occupant: Object)

## This entity's name, filled in when you drop it into a scene.
@export_custom(PROPERTY_HINT_NONE, "story:id")
var id: StringName = &"":
	set(value):
		id = value
		if value == &"" and Engine.is_editor_hint() and is_inside_tree():
			_fill_id.call_deferred()
		update_configuration_warnings()
## What happens here: [code]sit[/code], [code]mend_nets[/code]. A [ScheduleRow]
## asks for this tag.
@export_custom(PROPERTY_HINT_NONE, "story:spot")
var activity: StringName = &"":
	set(value):
		activity = value
		update_configuration_warnings()
## The animation played here (a name in the NPC's model file). Empty keeps
## their idle.
@export var animation: StringName = &""

## Who is here, or null. (Set by [method claim].)
var occupant: Object:
	get:
		return _occupant if is_instance_valid(_occupant) else null

var _occupant: Object = null


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if Engine.is_editor_hint():
		_fill_id.call_deferred()


## For [StoryEntityId]: this entity's id.
func story_id() -> StringName:
	return id


## Whether nobody is here.
func is_free() -> bool:
	return occupant == null


## Takes the spot for [param who]. Returns whether it was theirs to take
## (free, or already theirs).
func claim(who: Object) -> bool:
	if occupant != null and occupant != who:
		return false
	if occupant != who:
		_occupant = who
		occupant_changed.emit(who)
	return true


## Gives the spot up, if [param who] is the one here.
func release(who: Object) -> void:
	if occupant != null and occupant == who:
		_occupant = null
		occupant_changed.emit(null)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = StoryEntityId.warnings_for(self, id)
	if activity == &"":
		warnings.append("activity is empty: no schedule can ask for this spot.")
	return warnings


# Only assigns when there is a new id: assigning an empty one again would run the
# setter, which schedules this again, for ever (a prefab root has no owner).
func _fill_id() -> void:
	var made: StringName = StoryEntityId.filled(self, id)
	if made != id:
		id = made
