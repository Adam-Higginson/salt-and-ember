@tool
class_name SeHomeArea
extends SeLazyArea
## Home: where you left off, the story at a glance and what you can do. This
## registers Continue; what is shown is [code]SeHomePanel[/code]'s, loaded the
## first time Home is seen (see [SeLazyArea]).

const ORDER: int = 10
const TITLE: String = "Home"
const ICON: String = "Favorites"

const CONTINUE_COMMAND: StringName = &"home.continue"
const PANEL: String = "res://addons/salt_ember/areas/home/home_panel.gd"


## The area [param id] if there is one, other than Home itself, or null.
static func area_info(shared: SeServices, id: StringName) -> SeAreaRegistry.Info:
	for info: SeAreaRegistry.Info in shared.areas:
		if info.id == id and id != SeDockView.HOME:
			return info
	return null


# A move can be "library/move": only the move's own name is said.
static func move_words(move: String) -> String:
	return WorkspaceNames.words(move.get_file())


func panel_path() -> String:
	return PANEL


func register_commands(commands: SeCommands) -> void:
	commands.add(SeCommand.new(CONTINUE_COMMAND, "Continue", _continue)
			.with_icon(&"ArrowRight").with_tooltip("go back to where you left off")
			.when(services.memory.has_a_place))


func _continue() -> void:
	var memory: SeMemory = services.memory
	# Read it all first: opening the location records the new place.
	var location: String = memory.text(SeMemory.LOCATION)
	var selected: String = memory.selection()
	var move: String = memory.timeline()
	var moment: String = memory.text(SeMemory.MOMENT)
	var conversation: String = memory.text(SeMemory.CONVERSATION)
	var section: String = memory.text(SeMemory.SECTION)
	var last_area: String = memory.text(SeMemory.AREA)
	if not move.is_empty():
		if not services.show_timeline(location, selected, StringName(move), move_words(move)):
			return
	elif not location.is_empty() and not services.open_location(location, selected):
		return
	if not moment.is_empty():
		services.workspace.set_moment(StringName(moment))
	if not conversation.is_empty():
		services.workspace.set_conversation(
				StringName(conversation), StringName(section if not section.is_empty() else "start"))
	if area_info(services, StringName(last_area)) != null:
		services.show_area(StringName(last_area))
	# The Script panel, if there is one, shows the conversation you were in. Not
	# in Notepad: Continue shouldn't open another program. And not over the
	# Animation panel, if you left on a timeline: they share the bottom.
	if move.is_empty() and not conversation.is_empty() \
			and services.commands.find(SeServices.SCRIPT_COMMAND) != null:
		services.open_conversation(StringName(conversation),
				StringName(section if not section.is_empty() else "start"))
	services.say("Back where you left off.")
