@tool
class_name SeHost
extends RefCounted
## The running workspace: the shared services, the dock and the editor wiring.
## [code]plugin.gd[/code] only starts and stops it and passes on what Godot asks
## the plugin itself. [method start] is the one way in, and it refuses to start
## without a screen, so tests can prove a headless run does nothing.

const SHOW_COMMAND: StringName = &"dock.show"
const SHOW_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_E
## Set in [SeMemory] once the dock has been brought to the front the first time.
const INTRODUCED: StringName = &"introduced"

var _plugin: EditorPlugin
var _services: SeServices
var _dock: EditorDock
var _view: SeDockView
# The dock each bottom panel is in, by the panel's id.
var _panel_docks: Dictionary[StringName, EditorDock] = {}


## Starts the workspace for [param plugin], or returns null and touches
## nothing when [param display_name] says there's no screen (CI, the headless
## checks, a command-line export).
static func start(plugin: Node, display_name: String) -> SeHost:
	if not SeGate.should_run(display_name):
		return null
	var host: SeHost = SeHost.new()
	host._open(plugin as EditorPlugin)
	return host


func stop() -> void:
	_services.shutdown()
	_disconnect_editor()
	for panel_dock: EditorDock in _panel_docks.values():
		_plugin.remove_dock(panel_dock)
		panel_dock.queue_free()
	_panel_docks.clear()
	_plugin.remove_dock(_dock)
	_dock.queue_free()
	_dock = null
	_view = null
	_services = null
	_plugin = null


## What Godot shows before closing with unsaved work, or "".
func unsaved_status(for_scene: String) -> String:
	return _services.documents.unsaved_status(for_scene)


## Saves our documents when Godot saves everything (Save All, or Play).
func save_all() -> void:
	var failed: PackedStringArray = _services.documents.save_all()
	if not failed.is_empty():
		_services.say("Not saved: %s." % ", ".join(failed), true)


## Runs the command whose key [param event] is. Returns whether one ran.
func handle_key(event: InputEvent) -> bool:
	return _services.commands.handle_key(event)


func _open(plugin: EditorPlugin) -> void:
	var started: int = SePerf.start()
	_plugin = plugin
	var bridge: SeEditor = SeEditor.new()
	SeStyle.scale = bridge.scale()
	_services = SeServices.new(bridge, SeMemory.EditorStore.new())
	_services.areas = SeAreaRegistry.discover()
	_services.commands.add(SeCommand.new(SHOW_COMMAND, "Show Salt & Ember", _show_dock)
			.with_keys(SHOW_KEY))
	_view = SeDockView.new(_services)
	# Asking for an area (Alt+Shift+1 to 7) also brings a hidden dock forward.
	_services.area_requested.connect(_show_dock.unbind(1))
	_dock = EditorDock.new()
	_dock.title = "Salt & Ember"
	_dock.layout_key = "salt_ember"
	_dock.icon_name = &"Favorites"
	# The slot Godot AI's panel is in, so ours is a tab beside it.
	_dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_BL
	_dock.available_layouts = EditorDock.DOCK_LAYOUT_VERTICAL | EditorDock.DOCK_LAYOUT_FLOATING
	_dock.add_child(_view)
	_plugin.add_dock(_dock)
	# Areas may have added panels while the view was being made, or add later.
	for panel: SePanel in _services.panels:
		_dock_panel(panel)
	_services.panel_added.connect(_dock_panel)
	_services.panel_requested.connect(_show_panel)
	_connect_editor()
	_opened_current.call_deferred()
	if SeGate.is_on(SeGate.DRIVE_VARIABLE):
		_plugin.add_child(SeDriver.new(_services, _view))
	SePerf.report("start-up", started)


func _connect_editor() -> void:
	_plugin.scene_changed.connect(_on_scene_changed)
	_plugin.scene_saved.connect(_on_scene_saved)
	_plugin.scene_closed.connect(_on_scene_closed)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(_on_files_changed)
	EditorInterface.get_base_control().theme_changed.connect(_view.apply_theme)
	_plugin.get_undo_redo().history_changed.connect(_on_history_changed)
	_plugin.get_undo_redo().version_changed.connect(_on_history_changed)
	_plugin.get_window().focus_entered.connect(_on_focused)


func _disconnect_editor() -> void:
	_plugin.scene_changed.disconnect(_on_scene_changed)
	_plugin.scene_saved.disconnect(_on_scene_saved)
	_plugin.scene_closed.disconnect(_on_scene_closed)
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)
	EditorInterface.get_resource_filesystem().filesystem_changed.disconnect(_on_files_changed)
	EditorInterface.get_base_control().theme_changed.disconnect(_view.apply_theme)
	for panel: SePanel in _services.panels:
		if EditorInterface.get_base_control().theme_changed.is_connected(panel.apply_theme):
			EditorInterface.get_base_control().theme_changed.disconnect(panel.apply_theme)
	_plugin.get_undo_redo().history_changed.disconnect(_on_history_changed)
	_plugin.get_undo_redo().version_changed.disconnect(_on_history_changed)
	_plugin.get_window().focus_entered.disconnect(_on_focused)
	for child: Node in _plugin.get_children():
		if child is SeDriver:
			child.queue_free()


func _show_dock() -> void:
	_dock.make_visible()


func _dock_panel(panel: SePanel) -> void:
	var made: EditorDock = EditorDock.new()
	# Marked as ours, as the other bottom panels are.
	made.title = "◆ %s" % panel.title
	made.layout_key = "salt_ember_%s" % panel.id
	made.default_slot = EditorDock.DOCK_SLOT_BOTTOM
	made.available_layouts = EditorDock.DOCK_LAYOUT_HORIZONTAL | EditorDock.DOCK_LAYOUT_FLOATING
	made.add_child(panel)
	_plugin.add_dock(made)
	_panel_docks[panel.id] = made
	EditorInterface.get_base_control().theme_changed.connect(panel.apply_theme)


func _show_panel(id: StringName) -> void:
	if _panel_docks.has(id):
		_panel_docks[id].make_visible()


# Once the editor has finished building: what is open, and (the very first
# time) bring the dock forward so it isn't missed behind another tab.
func _opened_current() -> void:
	if _services == null:
		return
	_services.location_opened(_services.editor.edited_scene_path())
	if not _services.memory.is_set(INTRODUCED):
		_services.memory.set_flag(INTRODUCED, true)
		_dock.make_visible()
	_view.refresh_saved()


func _on_scene_changed(root: Node) -> void:
	var started: int = SePerf.start()
	_services.location_opened(root.scene_file_path if root != null else "")
	_view.refresh_saved()
	SePerf.report("scene switch", started)


func _on_scene_saved(_path: String) -> void:
	# The editor clears its unsaved mark after saying the scene is saved.
	_view.refresh_saved.call_deferred()


func _on_scene_closed(_path: String) -> void:
	_view.refresh_saved.call_deferred()


func _on_selection_changed() -> void:
	var root: Node = _services.editor.edited_root()
	var nodes: Array[Node] = _services.editor.selected_nodes()
	var thing: WorkspaceThing = null
	# While Godot is changing scenes its selection can be reported before the
	# new location is: that one belongs to neither, so it's left.
	if root != null and nodes.size() == 1 \
			and root.scene_file_path == _services.workspace.location:
		thing = WorkspaceThing.from_node(nodes[0], root)
	_services.workspace.set_selection(thing)


func _on_files_changed() -> void:
	_services.catalog.clear()
	_services.documents.check_disk()


func _on_history_changed() -> void:
	_services.history_changed.emit()
	_view.refresh_saved.call_deferred()


func _on_focused() -> void:
	_services.documents.check_disk()
	_view.refresh_saved()
