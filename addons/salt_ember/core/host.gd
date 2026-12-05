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
## Loaded only when the Driver is asked for: compiling it isn't free.
const DRIVER: String = "res://addons/salt_ember/core/driver.gd"

var _plugin: EditorPlugin
var _services: SeServices
var _dock: EditorDock
var _view: SeDockView
# The dock each bottom panel is in, by the panel's id.
var _panel_docks: Dictionary[StringName, EditorDock] = {}
var _debugger: SeLinkDebugger
var _script_panel: SeScriptDock
var _script_dock: EditorDock
var _driver: Node


## Starts the workspace for [param plugin], or returns null and touches
## nothing when [param display_name] says there's no screen (CI, the headless
## checks, a command-line export). [param started] is when
## [code]plugin.gd[/code] began loading this script: the start-up time counts
## from there, compiling included.
static func start(plugin: Node, display_name: String, started: int = 0) -> SeHost:
	if not SeGate.should_run(display_name):
		return null
	var host: SeHost = SeHost.new()
	host._open(plugin as EditorPlugin, started if started > 0 else SePerf.start())
	return host


func stop() -> void:
	_services.note_timeline()
	_services.shutdown()
	_disconnect_editor()
	for panel_dock: EditorDock in _panel_docks.values():
		_plugin.remove_dock(panel_dock)
		panel_dock.queue_free()
	_panel_docks.clear()
	_plugin.remove_debugger_plugin(_debugger)
	_debugger = null
	_plugin.remove_dock(_script_dock)
	_script_dock.queue_free()
	_script_dock = null
	_script_panel = null
	_plugin.remove_dock(_dock)
	_dock.queue_free()
	_dock = null
	_view = null
	_services = null
	_plugin = null


## What Godot shows before closing with unsaved work, or "".
func unsaved_status(for_scene: String) -> String:
	var said: String = _services.documents.unsaved_status(for_scene)
	var checkpoint: String = _services.studio.closing_status() if for_scene.is_empty() else ""
	if checkpoint.is_empty():
		return said
	return checkpoint if said.is_empty() else "%s\n%s" % [checkpoint, said]


## Before Godot saves, plays or changes tab: what is still being typed in a
## panel goes in.
func apply_changes() -> void:
	_services.documents.gather()


## Saves our documents when Godot saves everything (Save All, or Play).
func save_all() -> void:
	_services.note_timeline()
	var failed: PackedStringArray = _services.documents.save_all()
	if not failed.is_empty():
		_services.say("Not saved: %s." % ", ".join(failed), true)


## The arguments for a game about to run: the one that says the live link has
## someone to hear it (see [LinkMessages]).
func run_arguments(_scene: String, args: PackedStringArray) -> PackedStringArray:
	if not args.has(LinkMessages.RUN_ARG):
		args.append(LinkMessages.RUN_ARG)
	return args


## Runs the command whose key [param event] is. Returns whether one ran.
func handle_key(event: InputEvent) -> bool:
	return _services.commands.handle_key(event)


func _open(plugin: EditorPlugin, started: int) -> void:
	_plugin = plugin
	var bridge: SeEditor = SeEditor.new()
	SeStyle.scale = bridge.scale()
	_services = SeServices.new(bridge, SeMemory.EditorStore.new())
	_services.areas = SeAreaRegistry.discover()
	_debugger = SeLinkDebugger.new(_services.link)
	_plugin.add_debugger_plugin(_debugger)
	_services.problems.runner = SeProblems.godot_runner(_services.jobs)
	_services.studio.set_up(ProjectSettings.globalize_path("res://"), StudioCommand.git_bash())
	_services.studio.runner = SeStudio.jobs_runner(_services.jobs)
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
	_add_script_panel()
	# Areas may have added panels while the view was being made, or add later.
	for panel: SePanel in _services.panels:
		_dock_panel(panel)
	_services.panel_added.connect(_dock_panel)
	_services.panel_requested.connect(_show_panel)
	_connect_editor()
	_wait_for_the_editor()
	_services.problems.load_kept()
	_opened_current.call_deferred()
	if SeGate.is_on(SeGate.DRIVE_VARIABLE):
		_driver = (load(DRIVER) as GDScript).new(_services, _view)
		_driver.call(&"add_panel", "script", _script_panel)
		_plugin.add_child(_driver)
	SePerf.report("start-up", started)


# The Script panel (#352), in the bottom panel beside Animation. It is made the
# first time it's wanted.
func _add_script_panel() -> void:
	_script_panel = SeScriptDock.new(_services)
	_script_dock = EditorDock.new()
	_script_dock.title = "◆ Script"
	_script_dock.layout_key = "salt_ember_script"
	_script_dock.default_slot = EditorDock.DOCK_SLOT_BOTTOM
	_script_dock.available_layouts = EditorDock.DOCK_LAYOUT_HORIZONTAL \
			| EditorDock.DOCK_LAYOUT_FLOATING
	_script_dock.add_child(_script_panel)
	_script_panel.show_requested.connect(_script_dock.make_visible)
	_plugin.add_dock(_script_dock)


func _connect_editor() -> void:
	_plugin.scene_changed.connect(_on_scene_changed)
	_plugin.scene_saved.connect(_on_scene_saved)
	_plugin.scene_closed.connect(_on_scene_closed)
	_plugin.resource_saved.connect(_on_resource_saved)
	_services.documents.written.connect(_on_document_saved)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(_on_files_changed)
	EditorInterface.get_base_control().theme_changed.connect(_view.apply_theme)
	EditorInterface.get_base_control().theme_changed.connect(_on_theme_changed)
	_plugin.get_undo_redo().history_changed.connect(_on_history_changed)
	_plugin.get_undo_redo().version_changed.connect(_on_history_changed)
	_plugin.get_window().focus_entered.connect(_on_focused)


func _disconnect_editor() -> void:
	_plugin.scene_changed.disconnect(_on_scene_changed)
	_plugin.scene_saved.disconnect(_on_scene_saved)
	_plugin.scene_closed.disconnect(_on_scene_closed)
	_plugin.resource_saved.disconnect(_on_resource_saved)
	_services.documents.written.disconnect(_on_document_saved)
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)
	EditorInterface.get_resource_filesystem().filesystem_changed.disconnect(_on_files_changed)
	EditorInterface.get_base_control().theme_changed.disconnect(_view.apply_theme)
	EditorInterface.get_base_control().theme_changed.disconnect(_on_theme_changed)
	for panel: SePanel in _services.panels:
		if EditorInterface.get_base_control().theme_changed.is_connected(panel.apply_theme):
			EditorInterface.get_base_control().theme_changed.disconnect(panel.apply_theme)
	_plugin.get_undo_redo().history_changed.disconnect(_on_history_changed)
	_plugin.get_undo_redo().version_changed.disconnect(_on_history_changed)
	_plugin.get_window().focus_entered.disconnect(_on_focused)
	if _driver != null:
		_driver.queue_free()
		_driver = null


func _on_theme_changed() -> void:
	_script_panel.apply_theme()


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


# While Godot starts, it scans the files and then reopens the scenes that were
# open, with the dock already clickable. Opening a location in the middle of
# that crashes it, so the services hold one until the first scan's
# sources_changed, which comes after the scenes are back. Turned on in an editor
# that has been running a while, there is nothing to wait for.
func _wait_for_the_editor() -> void:
	var files: EditorFileSystem = EditorInterface.get_resource_filesystem()
	if not SeGate.is_still_opening(files.is_scanning(), Engine.get_process_frames()):
		return
	_services.editor_is_opening()
	files.sources_changed.connect(_on_editor_opened.unbind(1), CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _on_editor_opened() -> void:
	if _services != null:
		_services.editor_has_opened()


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
	_services.studio.read_last_update()
	_services.studio.refresh_if_old()


func _on_scene_changed(root: Node) -> void:
	var started: int = SePerf.start()
	_services.location_opened(root.scene_file_path if root != null else "")
	_view.refresh_saved()
	SePerf.report("scene switch", started)


func _on_scene_saved(_path: String) -> void:
	# The editor clears its unsaved mark after saying the scene is saved.
	_view.refresh_saved.call_deferred()
	_something_saved()


func _on_resource_saved(_resource: Resource) -> void:
	_something_saved()


func _on_document_saved(_document: SeDocument) -> void:
	_something_saved()


func _something_saved() -> void:
	_services.problems.request_soon()
	_services.studio.refresh_soon()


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
	_services.problems.request_soon()


func _on_history_changed() -> void:
	_services.history_changed.emit()
	_view.refresh_saved.call_deferred()
	_services.workspace.note_edit()


func _on_focused() -> void:
	_services.documents.check_disk()
	if _services.problems.check_if_files_changed():
		# A conversation edited outside Godot: its sections may differ too.
		_services.catalog.clear()
	_services.studio.refresh_if_old()
	_view.refresh_saved()
