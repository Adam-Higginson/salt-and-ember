@tool
class_name SeServices
extends RefCounted
## One of each shared service, owned by [code]plugin.gd[/code] and handed to
## every area. The editor is behind [member editor], so tests can build these
## without it.

## Something asks for the area [param id] to be shown.
signal area_requested(id: StringName)
## Something to say on the status line.
signal status_message(text: String, bad: bool)
## A panel for the bottom of the editor was added.
signal panel_added(panel: SePanel)
## Something asks for the panel [param id] to be brought into view.
signal panel_requested(id: StringName)
## The editor's undo history moved: something in a scene or a resource was
## changed, undone or redone.
signal history_changed
## A conversation is wanted at [param line] (0 for none): the Script panel
## shows it. [member wanted_line] keeps it for a panel built later.
signal conversation_wanted(id: StringName, section: StringName, line: int)
## The dock has just looked again at what is saved.
signal saved_state_checked
## An interaction point at [param path] of the location being opened has
## something wrong: the Quest panel shows it.
signal point_wanted(path: String)

## The Script panel's own command for showing itself.
const SCRIPT_COMMAND: StringName = &"script.open"

var editor: SeEditor
var workspace: SeWorkspace
var memory: SeMemory
var catalog: SeCatalog
var documents: SeDocuments
var commands: SeCommands
var jobs: SeJobs
## The live link to the running game, and the one way to start and stop it.
var link: SeLink
var player: SePlayer
## "Save all and continue" before Play, Checkpoint or Update.
var save_first: SeSaveFirst
## The story check.
var problems: SeProblems
var wanted_line: int = 0
## The user's workspace: checkpoints, the backup and updates.
var studio: SeStudio
## The cast of characters and their art: the World area's Cast page (#422).
var cast: SeCast
var areas: Array[SeAreaRegistry.Info] = []
## The panels along the bottom of the editor.
var panels: Array[SePanel] = []

# A location being opened, and what to select or show once it is.
var _opening: String = ""
var _to_select: String = ""
var _move_to_show: StringName = &""
var _move_title: String = ""
# While Godot is still opening, the last location asked for waits here: opening
# one while Godot is still reopening its own scenes crashes it. A Callable
# would keep this object alive, so it's kept as its parts.
var _editor_opening: bool = false
var _held: PackedStringArray = PackedStringArray()


func _init(bridge: SeEditor, store: SeMemory.Store = null) -> void:
	editor = bridge
	workspace = SeWorkspace.new()
	memory = SeMemory.new(store)
	catalog = SeCatalog.new(bridge)
	documents = SeDocuments.new()
	commands = SeCommands.new()
	jobs = SeJobs.new()
	link = SeLink.new()
	save_first = SeSaveFirst.new(bridge, documents, catalog, say)
	player = SePlayer.new(bridge, link, save_first, workspace, catalog, say)
	studio = SeStudio.new(bridge, save_first, memory, say)
	cast = SeCast.new()
	cast.use_jobs(jobs)
	cast.told.connect(say)
	studio.changed.connect(commands.refresh)
	link.running_changed.connect(workspace.set_running)
	link.running_changed.connect(commands.refresh.unbind(1))
	save_first.asked.connect(commands.refresh.unbind(2))
	save_first.settled.connect(commands.refresh)
	problems = SeProblems.new()
	memory.attach(workspace)
	workspace.selection_changed.connect(note_timeline.unbind(1))
	workspace.changed.connect(commands.refresh)
	documents.changed.connect(commands.refresh)


## Shows [param text] in the dock's status line.
func say(text: String, bad: bool = false) -> void:
	status_message.emit(text, bad)


func show_area(id: StringName) -> void:
	area_requested.emit(id)


## Adds a panel along the bottom of the editor. [param make] returns its
## content, and runs the first time the panel is seen. Asking again for an id
## already added returns that panel.
func add_panel(id: StringName, title: String, make: Callable) -> SePanel:
	var found: SePanel = panel(id)
	if found != null:
		return found
	var made: SePanel = SePanel.new(id, title, make, editor)
	panels.append(made)
	panel_added.emit(made)
	return made


## The panel [param id], or null.
func panel(id: StringName) -> SePanel:
	for each: SePanel in panels:
		if each.id == id:
			return each
	return null


## Brings the panel [param id] into view, with its content made.
func show_panel(id: StringName) -> void:
	var found: SePanel = panel(id)
	if found == null:
		return
	found.content()
	panel_requested.emit(id)


## Says that Godot hasn't finished opening: locations asked for wait until
## [method editor_has_opened].
func editor_is_opening() -> void:
	_editor_opening = true
	memory.holding = true


## Godot has reopened its scenes, so a location that was waiting can open.
func editor_has_opened() -> void:
	_editor_opening = false
	# It puts each scene's selection back a moment after opening it.
	editor.when_settled(memory.release)
	if _held.is_empty():
		return
	var held: PackedStringArray = _held
	_held = PackedStringArray()
	say("Godot is ready.")
	_go(held[0], held[1], StringName(held[2]), held[3])


## Opens the location at [param path] in the 3D view, and selects the part at
## [param select_path] (from its root) if there is one.
func open_location(path: String, select_path: String = "") -> bool:
	return _go(path, select_path, &"", "")


## Remembers the move in the Animation panel, if an AnimationPlayer is what's
## selected. Godot says nothing when a move is chosen there, so this is asked
## again before saving and closing.
func note_timeline() -> void:
	var root: Node = editor.edited_root()
	var nodes: Array[Node] = editor.selected_nodes()
	# While Godot changes scenes, its selection can be the other scene's.
	if root == null or nodes.size() != 1 or editor.edited_scene_path() != workspace.location:
		return
	var player: AnimationPlayer = nodes[0] as AnimationPlayer
	if player != null and not player.assigned_animation.is_empty():
		memory.remember_timeline(String(root.get_path_to(player)),
				String(player.assigned_animation))


## Opens the location at [param path] and shows [param move], a move of the
## player at [param player_path], in the Animation panel. [param title] is
## the move's name as it is said.
func show_timeline(path: String, player_path: String, move: StringName, title: String) -> bool:
	return _go(path, player_path, move, title)


## Opens the conversation [param id] at [param section], and at [param line] if
## it's more than 0: in the Script panel, or in Notepad if there is none.
func open_conversation(id: StringName, section: StringName = &"start", line: int = 0) -> bool:
	var path: String = "%s/%s.dlg" % [ProblemWords.DIALOGUE, id]
	if id.is_empty() or not FileAccess.file_exists(path):
		say("That conversation isn't there any more.", true)
		return false
	workspace.set_conversation(id, section)
	wanted_line = line
	conversation_wanted.emit(id, section, line)
	if commands.find(SCRIPT_COMMAND) != null:
		commands.run(SCRIPT_COMMAND)
	elif editor.open_text_file(path):
		say("Opened in Notepad%s. Save it there; the check runs again when you come back."
				% (" (line %d)" % line if line > 0 else ""))
	return true


## Takes the user to where [param said] says a problem is.
func open_problem(said: ProblemWords.Said) -> bool:
	match said.target:
		ProblemWords.Target.CONVERSATION:
			return open_conversation(said.conversation, said.section, said.line)
		ProblemWords.Target.SCENE:
			return open_location(said.path, said.node)
		ProblemWords.Target.POINT:
			if not open_location(said.path, said.node):
				return false
			point_wanted.emit(said.node)
			return true
		ProblemWords.Target.SCRIPT:
			return editor.edit_script(said.path)
		ProblemWords.Target.RESOURCE:
			return editor.edit_resource(said.path)
		ProblemWords.Target.TEXT_FILE:
			if editor.open_text_file(said.path):
				say("Opened in Notepad.")
				return true
	say("There's nothing to open for that one.", true)
	return false


## [code]plugin.gd[/code] says the scene at [param path] is now the one being
## edited.
func location_opened(path: String) -> void:
	workspace.set_location(path)
	catalog.location_changed(path)
	if path == _opening:
		_opening = ""
		editor.when_settled(_select_in.bind(path, _to_select))


## Stops background work: the plugin is being turned off.
func shutdown() -> void:
	jobs.shutdown()
	# A panel no dock took in (as in tests) would be left over.
	for each: SePanel in panels.duplicate():
		if each.get_parent() == null:
			panels.erase(each)
			each.free()


func _go(path: String, select_path: String, move: StringName, title: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		say("That location isn't there any more.", true)
		return false
	if _editor_opening:
		_held = PackedStringArray([path, select_path, move, title])
		say("Godot is still opening. It will go there as soon as it's ready.")
		return true
	editor.show_main_screen("3D")
	_move_to_show = move
	_move_title = title
	if editor.edited_scene_path() == path:
		_opening = ""
		_select(select_path)
		return true
	_opening = path
	_to_select = select_path
	editor.open_scene(path)
	return true


# After a change of scene: unless the user has gone elsewhere meanwhile.
func _select_in(path: String, node_path: String) -> void:
	if editor.edited_scene_path() == path:
		_select(node_path)


func _select(node_path: String) -> void:
	var move: StringName = _move_to_show
	_move_to_show = &""
	var root: Node = editor.edited_root()
	if node_path.is_empty() or root == null:
		return
	var node: Node = root.get_node_or_null(NodePath(node_path))
	if node == null:
		return
	if move != &"" and node is AnimationPlayer:
		editor.show_animation(node as AnimationPlayer, move)
		# The player may have been selected already, so nothing else would say.
		note_timeline()
		say("Showing the move “%s” in the Animation panel." % _move_title)
	else:
		editor.select_node(node)
