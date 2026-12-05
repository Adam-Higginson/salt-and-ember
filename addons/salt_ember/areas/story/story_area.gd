@tool
class_name SeStoryArea
extends SeLazyArea
## Story: the chapters and their moments, the problems, the quests and the
## conversations. This registers the commands and keeps what is chosen. What is
## shown, and the work behind most commands, is [code]SeStoryPanel[/code]'s,
## loaded the first time it is wanted (see [SeLazyArea]).

const ORDER: int = 20
const TITLE: String = "Story"
const ICON: String = "Script"

const PLAY_COMMAND: StringName = &"story.play"
const OPEN_LOCATION_COMMAND: StringName = &"story.open_location"
const OPEN_CONVERSATION_COMMAND: StringName = &"story.open_conversation"
const TIMELINES_COMMAND: StringName = &"story.timelines"
const WRITE_COMMAND: StringName = &"story.write"
const PROBLEMS_COMMAND: StringName = &"story.problems"
const CHECK_COMMAND: StringName = &"story.check"
const NEW_COMMAND: StringName = &"story.new_moment"
const MAKE_COMMAND: StringName = &"story.make_moment"
const CANCEL_COMMAND: StringName = &"story.cancel_moment"
const UNDO_COMMAND: StringName = &"story.undo_moment"
const PANEL: String = "res://addons/salt_ember/areas/story/story_panel.gd"
## What fills the Quests part: see [method register_commands].
const QUESTS_SECTION: String = "res://addons/salt_ember/quests/quests_section.gd"

## What the card is about.
enum Focus { NONE, MOMENT, CONVERSATION }

## Which of the chosen moment and conversation was chosen last.
var focus: Focus = Focus.NONE
## The Quests part, or null if there is none.
var quests: Control = null


func setup(shared: SeServices) -> void:
	super(shared)
	services.workspace.moment_changed.connect(_on_moment_changed)
	services.workspace.conversation_changed.connect(_on_conversation_changed)


func panel_path() -> String:
	return PANEL


## The Quests part, if its section is there, is made now too, so it can add its
## commands: [code]setup(services)[/code] once, then [code]refresh()[/code] each
## time Story fills itself.
func register_commands(commands: SeCommands) -> void:
	commands.add(SeCommand.new(PLAY_COMMAND, "Play from here", play_current)
			.with_icon(&"Play").with_tooltip("start the game at this moment")
			.when(func() -> bool: return current_moment() != null))
	commands.add(SeCommand.new(OPEN_LOCATION_COMMAND, "Open location",
			ask.bind(&"open_current_location")).with_icon(&"World3D")
			.with_tooltip("open the place it happens in").when(_has_a_place))
	commands.add(SeCommand.new(OPEN_CONVERSATION_COMMAND, "Open conversation",
			_open_current_conversation).with_icon(&"Script")
			.with_tooltip("write what is said")
			.when(func() -> bool: return not wanted_conversation()[0].is_empty()))
	commands.add(SeCommand.new(TIMELINES_COMMAND, "Show timelines", ask.bind(&"show_timelines"))
			.with_icon(&"Animation").with_tooltip("show its moves in the Animation panel")
			.when(_has_a_place))
	commands.add(SeCommand.new(WRITE_COMMAND, "Write a conversation",
			ask.bind(&"show_conversations")).with_icon(&"Edit")
			.with_tooltip("find a conversation to write"))
	commands.add(SeCommand.new(PROBLEMS_COMMAND, "Show problems", ask.bind(&"show_problems"))
			.with_icon(&"StatusWarning"))
	commands.add(SeCommand.new(CHECK_COMMAND, "Check for problems",
			services.problems.check_now).with_icon(&"Reload")
			.with_tooltip("check that nothing in the story leads nowhere")
			.when(func() -> bool: return not services.problems.is_checking()))
	services.problems.changed.connect(commands.refresh)
	commands.add(SeCommand.new(NEW_COMMAND, "New moment…", ask.bind(&"start_new_moment"))
			.with_icon(&"Add").with_tooltip("make a place to play from, from what you're on"))
	commands.add(SeCommand.new(MAKE_COMMAND, "Make moment", ask.bind(&"make_moment"))
			.with_icon(&"Add").when(_panel_says.bind(&"can_make")))
	commands.add(SeCommand.new(CANCEL_COMMAND, "Cancel", ask.bind(&"cancel_new_moment"))
			.when(_panel_says.bind(&"is_making")))
	commands.add(SeCommand.new(UNDO_COMMAND, "Undo", ask.bind(&"undo_new_moment"))
			.with_icon(&"UndoRedo").with_tooltip("take the new moment away again")
			.when(_panel_says.bind(&"has_made")))
	if ResourceLoader.exists(QUESTS_SECTION):
		var script: GDScript = load(QUESTS_SECTION) as GDScript
		var made: Object = script.new()
		quests = made as Control
		if quests != null and quests.has_method(&"setup"):
			quests.call(&"setup", services)


## The chosen moment, or null.
func current_moment() -> SeCatalogStory.Moment:
	return SeCatalogStory.of(services.catalog).moment(services.workspace.moment)


## The chosen conversation, or null.
func current_talk() -> SeCatalogStory.Talk:
	return SeCatalogStory.of(services.catalog).conversation(services.workspace.conversation)


## The conversation and section Open conversation means: the chosen one, or the
## one the chosen moment runs. ["", ""] for none.
func wanted_conversation() -> PackedStringArray:
	var moment: SeCatalogStory.Moment = current_moment()
	if focus != Focus.CONVERSATION and moment != null:
		return split_run(moment.run)
	var talk: SeCatalogStory.Talk = current_talk()
	if talk != null:
		return PackedStringArray([String(talk.id), String(services.workspace.section)])
	return PackedStringArray(["", ""])


## A moment's [param run] ("file" or "file.section") as its two parts.
static func split_run(run: String) -> PackedStringArray:
	var parts: PackedStringArray = run.split(".", false, 1)
	if parts.is_empty():
		return PackedStringArray(["", ""])
	return PackedStringArray([parts[0], parts[1] if parts.size() > 1 else "start"])


func play_current() -> void:
	var moment: SeCatalogStory.Moment = current_moment()
	if moment != null:
		# As every Play does: it asks about unsaved work, or says why it can't.
		services.player.play(moment.id)


func _notification(what: int) -> void:
	# A section never shown isn't a child of anything, so it's ours to free.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(quests) \
			and quests.get_parent() == null:
		quests.free()


# A question only the panel can answer: no, if it isn't made yet.
func _panel_says(method: StringName) -> bool:
	if panel == null:
		return false
	var yes: bool = panel.call(method)
	return yes


func _has_a_place() -> bool:
	var moment: SeCatalogStory.Moment = current_moment()
	return moment != null and not moment.scene.is_empty()


func _open_current_conversation() -> void:
	var wanted: PackedStringArray = wanted_conversation()
	if not wanted[0].is_empty():
		services.open_conversation(StringName(wanted[0]), StringName(wanted[1]))


func _on_moment_changed(moment: StringName) -> void:
	if moment != &"":
		focus = Focus.MOMENT


func _on_conversation_changed(conversation: StringName, _section: StringName) -> void:
	if conversation != &"":
		focus = Focus.CONVERSATION
