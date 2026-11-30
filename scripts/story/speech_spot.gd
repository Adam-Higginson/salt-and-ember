@tool
class_name SpeechSpot
extends Marker3D
## A place where somebody says something as you come near (#326): a speech
## bubble over [member who], with no code. Drag in
## `scenes/story/speech_spot.tscn`, say who speaks, and either a line or a
## section of a dialogue file (a remark, like the ones in `ambient.dlg`).
##
## It goes off when the player comes within [member radius] and
## [member only_if] holds. [member once] makes it remember in its own flag
## ([code]once.<id>[/code], see [StoryEntityId]); otherwise it waits
## [member cooldown_seconds] before it can speak again. The speaker must be in
## the scene as a [Speaker] with the same [member Speaker.who].

## Emitted when it has spoken, with who said it and what (the section or the line).
signal spoke(spot: SpeechSpot, who: StringName, what: String)

## This entity's name, filled in when you drop it into a scene.
@export_custom(PROPERTY_HINT_NONE, "story:id")
var id: StringName = &"":
	set(value):
		id = value
		if value == &"" and Engine.is_editor_hint() and is_inside_tree():
			_fill_id.call_deferred()
		update_configuration_warnings()
## Who speaks: a person's id ([code]twin[/code], [code]gardener[/code]).
@export_custom(PROPERTY_HINT_NONE, "story:person")
var who: StringName = &"":
	set(value):
		who = value
		update_configuration_warnings()
## The dialogue file a section is in: a file in [code]data/dialogue[/code].
@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
var file: StringName = &"":
	set(value):
		file = value
		update_configuration_warnings()
## The section of that file to say (a remark: each line has its speaker).
## Leave empty to say [member line] instead.
@export_custom(PROPERTY_HINT_NONE, "story:section@file")
var section: StringName = &"":
	set(value):
		section = value
		update_configuration_warnings()
## One line for [member who] to say, when there's no section.
@export var line: String = "":
	set(value):
		line = value
		update_configuration_warnings()
## Only speaks if this holds: a flag or fact, or several joined by
## [code]and[/code]. Empty speaks any time.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var only_if: StringName = &"":
	set(value):
		only_if = value
		update_configuration_warnings()
## How close the player must come, in metres.
@export_range(1.0, 30.0, 0.5, "suffix:m") var radius: float = 5.0
## On: says it once, ever (remembered with the once-flag). Off: every
## [member cooldown_seconds].
@export var once: bool = false
## Seconds before it can speak again, when [member once] is off.
@export var cooldown_seconds: float = 60.0

var _cooldown: float = 0.0
var _check_in: float = 0.0
## Held so the remark isn't dropped while it plays.
var _playback: RemarkPlayback = null


func _ready() -> void:
	if Engine.is_editor_hint():
		_fill_id.call_deferred()
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _in_conversation():
		if _playback != null:
			_playback.stop()
		return
	_cooldown -= delta
	_check_in -= delta
	if _check_in > 0.0:
		return
	_check_in = 0.25
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	if player != null and global_position.distance_to(player.global_position) <= radius:
		speak()


## For [StoryEntityId]: this entity's id.
func story_id() -> StringName:
	return id


## Whether it could speak now: its condition holds, it hasn't used up its
## once-flag, and its cooldown is over.
func is_ready_to_speak() -> bool:
	if not DialogueCondition.holds(String(only_if), Game.dialogue):
		return false
	if once:
		return id == &"" or not Game.dialogue.is_set(StoryEntityId.once_flag(id))
	return _cooldown <= 0.0


## Says it, if it's ready and its speaker is about and not busy. Returns
## whether it spoke.
func speak() -> bool:
	if not is_ready_to_speak():
		return false
	if _in_conversation():
		return false
	var speakers: Dictionary[StringName, Speaker] = _speakers()
	var speaker: Speaker = speakers.get(who)
	if speaker == null or speaker.is_busy():
		return false
	if section != &"" and file != &"":
		var tree: DialogueTree = DialogueLibrary.find(file)
		if tree == null or not tree.has_section(section):
			return false
		var remark: Remark = Remark.from_section(tree, section)
		if not DialogueCondition.holds(remark.guard, Game.dialogue):
			return false
		for needed: StringName in remark.speakers:
			if not speakers.has(needed) or speakers[needed].is_busy():
				return false
		_playback = RemarkPlayback.new()
		if not _playback.start(remark, speakers, Game.dialogue):
			return false
	elif not line.is_empty():
		speaker.say(line)
	else:
		return false
	if once and id != &"":
		Game.dialogue.set_flag(StoryEntityId.once_flag(id))
	_cooldown = cooldown_seconds
	spoke.emit(self, who, String(section) if section != &"" else line)
	return true


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = StoryEntityId.warnings_for(self, id)
	if who == &"":
		warnings.append("who is empty: nobody speaks.")
	elif not FileAccess.file_exists("res://data/people/%s.tres" % who):
		warnings.append("There's no person data/people/%s.tres to speak." % who)
	if section == &"" and line.is_empty():
		warnings.append("Give it a line, or a file and a section.")
	if section != &"":
		if file == &"" or not FileAccess.file_exists("res://data/dialogue/%s.dlg" % file):
			warnings.append("There's no file data/dialogue/%s.dlg for the section." % file)
	var problem: String = StoryEntityId.condition_problem(
			StoryRegistry.load_default(), String(only_if))
	if not problem.is_empty():
		warnings.append("only_if: %s." % problem)
	return warnings


# Whether a conversation or cutscene is on: nothing is said over it.
func _in_conversation() -> bool:
	var conversation: Conversation = Conversation.find(self)
	return conversation != null and conversation.is_active()


# Everybody who could speak: every [Speaker] in the scene, by who.
func _speakers() -> Dictionary[StringName, Speaker]:
	var found: Dictionary[StringName, Speaker] = {}
	for node: Node in get_tree().get_nodes_in_group(Speaker.GROUP):
		var speaker: Speaker = node as Speaker
		# Somebody hidden (a person away, see Crewmate.set_present) is not there to speak.
		if speaker != null and speaker.who != &"" and speaker.can_process() \
				and speaker.is_visible_in_tree():
			found[speaker.who] = speaker
	return found


# Only assigns when there is a new id: assigning an empty one again would run the
# setter, which schedules this again, for ever (a prefab root has no owner).
func _fill_id() -> void:
	var made: StringName = StoryEntityId.filled(self, id)
	if made != id:
		id = made
