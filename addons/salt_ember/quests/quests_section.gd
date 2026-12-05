@tool
extends VBoxContainer
## The Quests part of the Story area. Story makes one of these, calls
## [method setup] when the plugin starts and [method refresh] each time it fills
## itself. [method setup] only adds the quest commands and the Quest panel's
## place: the quest desk, the rows and the panel are loaded the first time one
## is wanted, so editor start-up doesn't pay for them. So nothing here may name
## those classes. The editing is in the Quest panel along the bottom.

const DESK: String = "res://addons/salt_ember/quests/quest_desk.gd"
const LIST: String = "res://addons/salt_ember/quests/quest_list.gd"
const PANEL_VIEW: String = "res://addons/salt_ember/quests/quest_panel.gd"
## The Quest panel's id: [code]SeQuestDesk.PANEL[/code], said again here.
const PANEL: StringName = &"quest"

var _services: SeServices
var _desk: RefCounted = null
var _list: VBoxContainer = null


func setup(services: SeServices) -> void:
	var started: int = SePerf.start()
	_services = services
	_add_commands(services.commands)
	services.add_panel(PANEL, "Quest", _make_panel)
	services.point_wanted.connect(_on_point_wanted)
	SePerf.report("quests setup", started)


## The desk the section and the panel work on, made now if it isn't yet.
func desk() -> RefCounted:
	if _desk == null:
		var started: int = SePerf.start()
		var script: GDScript = load(DESK) as GDScript
		_desk = script.new(_services)
		_desk.connect(&"changed", _on_changed)
		SePerf.report("quests desk load", started)
	return _desk


func has_desk() -> bool:
	return _desk != null


func refresh() -> void:
	if _services == null:
		return
	if _list == null:
		var script: GDScript = load(LIST) as GDScript
		_list = script.new(_services, desk())
		add_child(_list)
	_list.call(&"refresh")


# Methods, not lambdas: a lambda holds on to what it captures, and a command
# would then keep the desk and the services alive for ever.
func _add_commands(commands: SeCommands) -> void:
	commands.add(SeCommand.new(&"quest.new", "New quest", _ask.bind(&"quest_name"))
			.with_icon(&"Add"))
	commands.add(SeCommand.new(&"quest.open", "Open quest", _do.bind(&"open_panel"))
			.with_icon(&"Edit").when(_says.bind(&"has_quest")))
	commands.add(SeCommand.new(&"quest.save", "Save quest", _do.bind(&"save_and_say"))
			.with_icon(&"Save").when(_says.bind(&"can_save")))
	commands.add(SeCommand.new(&"quest.play_stage", "Play this stage",
			_do.bind(&"play_chosen_stage")).with_icon(&"Play")
			.with_tooltip("start the game here, saving first")
			.when(_says.bind(&"can_play_stage")))
	commands.add(SeCommand.new(&"quest.add_stage", "Add stage", _ask.bind(&"stage_name"))
			.with_icon(&"Add").when(_says.bind(&"has_quest")))
	commands.add(SeCommand.new(&"quest.add_check", "Add check", _ask.bind(&"check"))
			.with_icon(&"Add").when(_says.bind(&"can_add_check")))
	commands.add(SeCommand.new(&"quest.add_action", "Add action", _ask.bind(&"action"))
			.with_icon(&"Add").when(_says.bind(&"has_quest")))
	commands.add(SeCommand.new(&"quest.new_point", "New interaction point",
			_do.bind(&"new_point_and_show")).with_icon(&"Add")
			.with_tooltip("on the part selected in the location")
			.when(_says.bind(&"has_location")))
	commands.add(SeCommand.new(&"quest.show_point", "Show in scene", _do.bind(&"show_point"))
			.with_icon(&"Search").when(_says.bind(&"can_show_point")))


func _do(method: StringName) -> void:
	desk().call(method)


# The Quest panel asks for a name or a choice.
func _ask(what: StringName) -> void:
	desk().call(&"ask", what)


# A command's condition is only asked once something offers or runs it.
func _says(method: StringName) -> bool:
	var yes: bool = desk().call(method)
	return yes


# A problem with an interaction point was opened. A desk already made hears this
# itself; one made now has missed it.
func _on_point_wanted(path: String) -> void:
	if _desk == null:
		desk().call(&"on_point_wanted", path)


func _make_panel() -> Control:
	var script: GDScript = load(PANEL_VIEW) as GDScript
	var made: Control = script.new(desk())
	return made


func _on_changed() -> void:
	if _list != null and is_visible_in_tree():
		refresh.call_deferred()
