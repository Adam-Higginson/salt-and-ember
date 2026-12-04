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

var editor: SeEditor
var workspace: SeWorkspace
var memory: SeMemory
var catalog: SeCatalog
var documents: SeDocuments
var commands: SeCommands
var jobs: SeJobs
var areas: Array[SeAreaRegistry.Info] = []
## The panels along the bottom of the editor.
var panels: Array[SePanel] = []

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
	memory.attach(workspace)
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
	# A panel no dock took in (as in tests) would be left over.
	for each: SePanel in panels.duplicate():
		if each.get_parent() == null:
			panels.erase(each)
			each.free()


func _select(node_path: String) -> void:
	var root: Node = editor.edited_root()
	if node_path.is_empty() or root == null:
		return
	var node: Node = root.get_node_or_null(NodePath(node_path))
	if node != null:
		editor.select_node(node)
