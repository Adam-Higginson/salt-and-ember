@tool
class_name ScheduleRow
extends Node
## One line of an NPC's day (#326): "when this holds, go to a spot that
## does this". Add rows as children of the NPC's [ScheduleRunner]; drag to
## reorder them in the Scene dock.
##
## A row matches when its [member when] condition holds and the time of day is
## in its [member window]. Leave either open to ignore it. The home island runs
## on flags ([member when]); the time windows are for ships and later islands.

## A stretch of the day, on the game clock (6:00 am to 2:00 am).
enum DayPart {
	## Any time.
	ANY,
	## 6:00 to 12:00.
	MORNING,
	## 12:00 to 18:00.
	AFTERNOON,
	## 18:00 to 22:00.
	EVENING,
	## 22:00 to the end of the day.
	NIGHT,
}

## This entity's name, filled in when you drop it into a scene.
@export_custom(PROPERTY_HINT_NONE, "story:id")
var id: StringName = &"":
	set(value):
		id = value
		if value == &"" and Engine.is_editor_hint() and is_inside_tree():
			_fill_id.call_deferred()
		update_configuration_warnings()
## Only matches if this holds: a flag or fact, or several joined by
## [code]and[/code] ([code]home_fish and not home_stew[/code]). Empty ignores
## it. The LAST matching row wins (like RPG Maker's event pages), so put the
## everyday row first and the exceptions below it.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var when: StringName = &"":
	set(value):
		when = value
		update_configuration_warnings()
## Only matches in this part of the day. Any ignores the time.
@export var window: DayPart = DayPart.ANY
## The tag of the [ActivitySpot] to go to. Empty means no activity (they
## stay where they are).
@export_custom(PROPERTY_HINT_NONE, "story:activity")
var activity: StringName = &"":
	set(value):
		activity = value
		update_configuration_warnings()


func _ready() -> void:
	if Engine.is_editor_hint():
		_fill_id.call_deferred()


## For [StoryEntityId]: this entity's id.
func story_id() -> StringName:
	return id


## Whether this row applies now, for the story in [param state] at
## [param minutes] on the game clock.
func matches(state: DialogueState, minutes: int) -> bool:
	if not DialogueCondition.holds(String(when), state):
		return false
	return window == DayPart.ANY or part_of(minutes) == window


## The part of the day [param minutes] (since the midnight the day started on)
## falls in.
static func part_of(minutes: int) -> DayPart:
	if minutes < 12 * 60:
		return DayPart.MORNING
	if minutes < 18 * 60:
		return DayPart.AFTERNOON
	if minutes < 22 * 60:
		return DayPart.EVENING
	return DayPart.NIGHT


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = StoryEntityId.warnings_for(self, id)
	var problem: String = StoryEntityId.condition_problem(
			StoryRegistry.load_default(), String(when))
	if not problem.is_empty():
		warnings.append("when: %s." % problem)
	if activity == &"":
		warnings.append("activity is empty: this row sends them nowhere.")
	elif not _any_spot_has(activity):
		warnings.append("No ActivitySpot in this scene has the activity '%s'." % activity)
	if not get_parent() is ScheduleRunner:
		warnings.append("Add this row under a ScheduleRunner.")
	return warnings


# Whether a spot in the edited scene does [param tag] (a spot in another scene
# can't be seen from here: [StoryCheck] looks across them all).
func _any_spot_has(tag: StringName) -> bool:
	var root: Node = owner
	if root == null and is_inside_tree():
		root = get_tree().edited_scene_root
	if root == null:
		return true
	var seen_any: bool = false
	for node: Node in root.find_children("*", "ActivitySpot", true, false):
		seen_any = true
		if (node as ActivitySpot).activity == tag:
			return true
	# A scene with no spots at all is the NPC on its own: the map has them.
	return not seen_any


# Only assigns when there is a new id: assigning an empty one again would run the
# setter, which schedules this again, for ever (a prefab root has no owner).
func _fill_id() -> void:
	var made: StringName = StoryEntityId.filled(self, id)
	if made != id:
		id = made
