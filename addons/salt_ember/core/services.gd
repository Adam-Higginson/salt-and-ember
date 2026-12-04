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
var areas: Array[SeAreaRegistry.Info] = []

# A location being opened, and what to select once it is.
var _opening: String = ""
var _to_select: String = ""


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
	link.running_changed.connect(workspace.set_running)
	link.running_changed.connect(commands.refresh.unbind(1))
	save_first.asked.connect(commands.refresh.unbind(2))
	save_first.settled.connect(commands.refresh)
	memory.attach(workspace)
	workspace.changed.connect(commands.refresh)
	documents.changed.connect(commands.refresh)


## Shows [param text] in the dock's status line.
func say(text: String, bad: bool = false) -> void:
	status_message.emit(text, bad)


func show_area(id: StringName) -> void:
	area_requested.emit(id)


## Opens the location at [param path] in the 3D view, and selects the part at
## [param select_path] (from its root) if there is one.
func open_location(path: String, select_path: String = "") -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		say("That location isn't there any more.", true)
		return false
	editor.show_main_screen("3D")
	if editor.edited_scene_path() == path:
		_select(select_path)
		return true
	_opening = path
	_to_select = select_path
	editor.open_scene(path)
	return true


## [code]plugin.gd[/code] says the scene at [param path] is now the one being
## edited.
func location_opened(path: String) -> void:
	workspace.set_location(path)
	catalog.location_changed(path)
	if path == _opening:
		_opening = ""
		_select(_to_select)


## Stops background work: the plugin is being turned off.
func shutdown() -> void:
	jobs.shutdown()


func _select(node_path: String) -> void:
	var root: Node = editor.edited_root()
	if node_path.is_empty() or root == null:
		return
	var node: Node = root.get_node_or_null(NodePath(node_path))
	if node != null:
		editor.select_node(node)
