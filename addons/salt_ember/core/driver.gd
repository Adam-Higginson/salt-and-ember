@tool
class_name SeDriver
extends Node
## Lets a script work the real dock, for testing it (godot-ai can't click it).
## It runs only in an editor started with [code]SALT_EMBER_DRIVE=1[/code]
## ([code]tools/godot_ai/open_editor.sh --drive[/code]). Requests are JSON
## files in its inbox; each is answered in the outbox under the same name with
## [code]ok[/code], [code]error[/code] and the dock's visible [code]state[/code].
## [code]tools/workspace/drive.sh[/code] sends one and waits.
##
## Requests, by [code]do[/code]:
## state; show (bring the dock forward); area {id}; command {id};
## press {label}; row {title, action?}; type {text}; choose {id} (in whichever
## picker or chooser is up, else the location one); name {text, placeholder?}
## (types into an area's name prompt or a name row on screen, and accepts);
## tile {title, action?: activate} (a picture grid's tile); search {text} (the
## grid's search); drag {title, warp?} (a tile, with the mouse, into the 3D
## view: Godot takes the drop only where the real pointer is, so warp borrows it);
## open {scene}; select {node}; window {width, height, x?};
## key {keys, target?: editor | picker}, a real key press such as
## "Alt+Shift+E" or "Ctrl+Z" put through Godot's own input handling;
## screenshot {path, target: editor | dock | picker | popup | a panel's id};
## panel {id} (brings a bottom panel up; press, row and state see it too);
## nudge {node} (moves it a little, undoably) and undo, to try the unsaved
## state. Neither saves anything. focus does what coming back to the editor
## does (files changed outside are noticed).
##
## A panel outside the dock registers with [method add_panel]: it is reported
## under [code]panels[/code], takes [code]panel {id, act, ...}[/code] requests in
## its own [code]se_drive[/code], and its id is a screenshot target
## ([code]<id>_popup[/code] for the popup it has open).

const FOLDER: String = "res://.godot/salt_ember/drive"
const POLL_SECONDS: float = 0.2

var _services: SeServices
var _view: SeDockView
var _folder: String
var _busy: bool = false
var _panels: Dictionary[String, Control] = {}


func _init(services: SeServices, view: SeDockView, folder: String = FOLDER) -> void:
	_services = services
	_view = view
	_folder = folder
	name = "SaltEmberDriver"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_folder.path_join("inbox"))
	DirAccess.make_dir_recursive_absolute(_folder.path_join("outbox"))
	var timer: Timer = Timer.new()
	timer.wait_time = POLL_SECONDS
	timer.autostart = true
	timer.timeout.connect(_poll)
	add_child(timer)


## Also works [param panel], known as [param id]. It has [code]se_report()[/code],
## [code]se_drive(request) -> String[/code] and
## [code]se_popup() -> Window[/code].
func add_panel(id: String, panel: Control) -> void:
	_panels[id] = panel


## Types [param text] into whatever has the keyboard in [param window].
static func type_text(window: Window, text: String) -> void:
	for letter: String in text:
		for pressed: bool in [true, false]:
			var event: InputEventKey = InputEventKey.new()
			event.unicode = letter.unicode_at(0)
			event.keycode = OS.find_keycode_from_string(letter.to_upper())
			event.pressed = pressed
			window.push_input(event)


## Does one request and says what can be seen afterwards.
func answer(request: Dictionary) -> Dictionary:
	var error: String = await _do(request)
	# Let deferred refreshes happen before looking.
	if is_inside_tree():
		await get_tree().process_frame
		await get_tree().process_frame
	var panels: Dictionary = {}
	for id: String in _panels:
		panels[id] = _panels[id].call(&"se_report")
	for panel: SePanel in _services.panels:
		if panel.is_visible_in_tree():
			panels[String(panel.id)] = {"items": panel.report(),
					"size": [roundi(panel.size.x), roundi(panel.size.y)]}
	return {"ok": error.is_empty(), "error": error, "state": _view.report(),
			"panels": panels, "timings": SePerf.timings(), "screen": _screen()}


func _poll() -> void:
	if _busy:
		return
	var inbox: String = _folder.path_join("inbox")
	for file: String in DirAccess.get_files_at(inbox):
		if not file.ends_with(".json"):
			continue
		_busy = true
		var path: String = inbox.path_join(file)
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		DirAccess.remove_absolute(path)
		var reply: Dictionary = {"ok": false, "error": "That isn't a JSON object."}
		if parsed is Dictionary:
			var request: Dictionary = parsed
			reply = await answer(request)
		_write(_folder.path_join("outbox").path_join(file), reply)
		_busy = false
		return


# Written whole and then renamed, so the script never reads half an answer.
func _write(path: String, reply: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(reply, "\t"))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)


# Returns what went wrong, or "".
func _do(request: Dictionary) -> String:
	var what: String = str(request.get("do", ""))
	match what:
		"state":
			return ""
		"focus":
			get_window().focus_entered.emit()
		"show":
			_services.commands.run(&"dock.show")
		"area":
			var id: StringName = StringName(str(request.get("id", "")))
			if not _view.area_ids().has(id):
				return "No area %s." % id
			_services.show_area(id)
		"command":
			var command: StringName = StringName(str(request.get("id", "")))
			if not _services.commands.run(command):
				return "The command %s didn't run (unknown, or not possible now)." % command
		"press":
			return _press(str(request.get("label", "")))
		"name":
			return _name(str(request.get("text", "")), str(request.get("placeholder", "")))
		"row":
			return _row(str(request.get("title", "")), str(request.get("action", "")))
		"type":
			_picker().search(str(request.get("text", "")))
		"choose":
			if not _picker().choose(str(request.get("id", ""))):
				return "The picker isn't showing that."
		"tile":
			return _tile(str(request.get("title", "")), str(request.get("action", "")))
		"search":
			var browser: SeBrowser = _browser()
			if browser == null:
				return "No picture grid on screen."
			browser.search(str(request.get("text", "")))
		"drag":
			var warp: bool = request.get("warp", false) == true
			return await _drag(str(request.get("title", "")), warp)
		"open":
			if not _services.open_location(str(request.get("scene", ""))):
				return "Couldn't open that."
		"select":
			var root: Node = _services.editor.edited_root()
			var node: Node = null
			if root != null:
				node = root.get_node_or_null(NodePath(str(request.get("node", ""))))
			if node == null:
				return "No such node in the open scene."
			_services.editor.select_node(node)
		"key":
			return _key(str(request.get("keys", "")), str(request.get("target", "editor")))
		"nudge", "undo":
			return _change(what, str(request.get("node", "")))
		"window":
			var window: Window = get_window()
			var width: int = request.get("width", window.size.x)
			var height: int = request.get("height", window.size.y)
			var left: int = request.get("x", window.position.x)
			window.mode = Window.MODE_WINDOWED
			window.size = Vector2i(width, height)
			window.position = Vector2i(left, window.position.y)
		"screenshot":
			return await _screenshot(str(request.get("path", "")),
					str(request.get("target", "editor")))
		"panel":
			var id: String = str(request.get("id", ""))
			if _panels.has(id):
				var said: Variant = await _panels[id].call(&"se_drive", request)
				return str(said)
			if _services.panel(StringName(id)) == null:
				return "No panel %s." % id
			_services.show_panel(StringName(id))
		_:
			return "Unknown request: %s." % what
	return ""


# The name prompt that is up, or null.
func _open_prompt() -> SeNamePrompt:
	for root: Node in _roots():
		for node: Node in root.find_children("*", "PopupPanel", true, false):
			var prompt: SeNamePrompt = node as SeNamePrompt
			if prompt != null and prompt.visible:
				return prompt
	return null


func _press(label: String) -> String:
	for root: Node in _roots():
		for node: Node in root.find_children("*", "Button", true, false):
			var button: Button = node as Button
			if button.text == label and button.is_visible_in_tree():
				if button.disabled:
					return "%s is greyed out." % label
				button.pressed.emit()
				return ""
	return "No button %s on screen." % label


# The picker that is up: a panel's, else the dock's.
func _picker() -> SePicker:
	for panel: SePanel in _services.panels:
		var found: SePicker = panel.open_picker()
		if found != null:
			return found
	return _view.open_picker()


# Where the driver looks for controls: the dock, then the panels on screen.
func _roots() -> Array[Node]:
	var found: Array[Node] = [_view]
	for panel: SePanel in _services.panels:
		if panel.is_visible_in_tree():
			found.append(panel)
	return found


# Types a new thing's name into the open prompt, or else a name row on
# screen, and gives it.
func _name(text: String, placeholder: String) -> String:
	var prompt: SeNamePrompt = _open_prompt()
	if prompt != null:
		prompt.write(text)
		if not prompt.accept():
			return "That name won't do: %s" % prompt.se_report()["problem"]
		return ""
	for root: Node in _roots():
		for node: Node in root.find_children("*", "HBoxContainer", true, false):
			var row: SeNameRow = node as SeNameRow
			if row == null or not row.is_visible_in_tree():
				continue
			if not placeholder.is_empty() and row.placeholder() != placeholder:
				continue
			row.type(text)
			row.submit()
			return ""
	return "No name field on screen."


func _row(title: String, action: String) -> String:
	var places: Array[Node] = [_view.area(_view.current_area())]
	places.append_array(_roots().slice(1))
	var candidates: Array[Node] = []
	for place: Node in places:
		candidates.append_array(place.find_children("*", "PanelContainer", true, false))
	for node: Node in candidates:
		var row: SeListRow = node as SeListRow
		if row == null or row.title() != title or not row.is_visible_in_tree():
			continue
		if action.is_empty():
			row.activated.emit()
			return ""
		for button: Node in row.find_children("*", "Button", true, false):
			if (button as Button).tooltip_text == action:
				(button as Button).pressed.emit()
				return ""
		return "The row %s has no %s." % [title, action]
	return "No row %s on screen." % title


# The chooser that's open, or the location one.
func _browser() -> SeBrowser:
	for node: Node in _view.find_children("*", "VBoxContainer", true, false):
		var browser: SeBrowser = node as SeBrowser
		if browser != null and browser.is_visible_in_tree():
			return browser
	return null


func _tile(title: String, action: String) -> String:
	var browser: SeBrowser = _browser()
	if browser == null:
		return "No picture grid on screen."
	var found: bool = browser.activate(title) if action == "activate" else browser.select(title)
	return "" if found else "No tile %s in the grid." % title


# A drag with the mouse, from a tile to the middle of the first 3D view. Godot
# finds what takes a drop from the real pointer, not from pushed events, so
# with [param warp] the pointer is borrowed for the drag and put back, and the
# editor is kept above other windows for that moment.
func _drag(title: String, warp: bool) -> String:
	var browser: SeBrowser = _browser()
	if browser == null or not browser.select(title):
		return "No tile %s in the grid." % title
	await get_tree().process_frame
	var from: Vector2 = browser.tile_centre(title)
	var view: Control = EditorInterface.get_editor_viewport_3d(0).get_parent() as Control
	if view == null or not view.is_visible_in_tree():
		return "The 3D view isn't on screen."
	var to: Vector2 = view.get_global_rect().get_center()
	var window: Window = get_window()
	var home: Vector2i = DisplayServer.mouse_get_position()
	if warp:
		await get_tree().create_timer(0.6).timeout
		if (DisplayServer.mouse_get_position() != home
				or DisplayServer.mouse_get_button_state() != 0):
			return "The mouse is in use: try again."
	var on_top: bool = window.always_on_top
	if warp:
		window.always_on_top = true
		await get_tree().process_frame
		window.warp_mouse(to)
		await get_tree().process_frame
	var problem: String = await _drag_over(window, from, to)
	if warp:
		window.warp_mouse(Vector2(home - window.position))
		window.always_on_top = on_top
	return problem


func _drag_over(window: Window, from: Vector2, to: Vector2) -> String:
	window.push_input(_click(from, true))
	var last: Vector2 = from
	for step: int in range(1, 9):
		var at: Vector2 = from.lerp(to, step / 8.0)
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = at - last
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		window.push_input(motion)
		last = at
		await get_tree().process_frame
	if not window.gui_is_dragging():
		window.push_input(_click(to, false))
		return "No drag started at %s." % from
	window.push_input(_click(to, false))
	await get_tree().process_frame
	if window.gui_is_drag_successful():
		return ""
	var pointer: Vector2i = DisplayServer.mouse_get_position()
	return "Nothing took the drop at %s (pointer %s, editor window under it: %s)." % [
		to, pointer - window.position,
		DisplayServer.get_window_at_screen_position(pointer) == window.get_window_id()]


func _click(at: Vector2, pressed: bool) -> InputEventMouseButton:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.position = at
	click.global_position = at
	click.button_index = MOUSE_BUTTON_LEFT
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	click.pressed = pressed
	return click


# Which main screen is up, what's selected, and whether the dock shows.
func _screen() -> Dictionary:
	var selected: PackedStringArray = PackedStringArray()
	var root: Node = _services.editor.edited_root()
	for node: Node in _services.editor.selected_nodes():
		if root != null:
			selected.append(String(root.get_path_to(node)))
	return {"scene": _services.editor.edited_scene_path(), "selected": selected,
			"dock_on_screen": _view.is_visible_in_tree()}


# Pushes a key press and release through a window's input, as a keyboard does.
func _key(keys: String, target: String) -> String:
	var code: int = OS.find_keycode_from_string(keys)
	if code == KEY_NONE:
		return "No such key: %s." % keys
	var window: Window = get_window()
	if target == "picker":
		window = _picker()
		if not window.visible:
			return "The picker isn't open."
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = (code & KEY_CODE_MASK) as Key
		event.ctrl_pressed = code & KEY_MASK_CTRL != 0
		event.alt_pressed = code & KEY_MASK_ALT != 0
		event.shift_pressed = code & KEY_MASK_SHIFT != 0
		event.pressed = pressed
		window.push_input(event)
	return ""


# An undoable move of a node, or an undo of the open scene: never saved.
func _change(what: String, node_path: String) -> String:
	var root: Node = _services.editor.edited_root()
	if root == null:
		return "No scene is open."
	var undo: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	if what == "undo":
		var history: UndoRedo = undo.get_history_undo_redo(undo.get_object_history_id(root))
		return "" if history.undo() else "Nothing to undo."
	var node: Node3D = root.get_node_or_null(NodePath(node_path)) as Node3D
	if node == null:
		return "No such 3D node in the open scene."
	undo.create_action("Salt & Ember driver: nudge")
	undo.add_do_property(node, &"position", node.position + Vector3(0.5, 0.0, 0.0))
	undo.add_undo_property(node, &"position", node.position)
	undo.commit_action()
	return ""


func _screenshot(path: String, target: String) -> String:
	if path.is_empty():
		return "Where to? Give a path."
	var window: Window = get_window()
	var panel: SePanel = _services.panel(StringName(target))
	if panel != null:
		if not panel.is_visible_in_tree():
			return "The %s panel isn't on screen." % panel.title
		# It may be floating, in a window of its own.
		window = panel.get_window()
	if target == "picker":
		window = _picker()
		if not window.visible:
			return "The picker isn't open."
	elif target == "popup":
		# Whatever an area has open: a name prompt or a chooser.
		window = _open_prompt()
		if window == null:
			window = _picker()
		if not window.visible:
			return "Nothing is open."
	elif target.ends_with("_popup") and _panels.has(target.trim_suffix("_popup")):
		var popup: Variant = _panels[target.trim_suffix("_popup")].call(&"se_popup")
		if not popup is Window:
			return "No popup is open."
		window = popup
	# The editor only draws when something changes: ask for a fresh frame.
	EditorInterface.get_base_control().queue_redraw()
	await RenderingServer.frame_post_draw
	var image: Image = window.get_texture().get_image()
	if image == null:
		return "Nothing has been drawn."
	if target == "dock":
		if not _view.is_visible_in_tree():
			return "The dock isn't on screen."
		image = image.get_region(Rect2i(_view.get_global_rect()))
	elif panel != null:
		image = image.get_region(Rect2i(panel.get_global_rect()))
	elif _panels.has(target):
		if not _panels[target].is_visible_in_tree():
			return "The %s panel isn't on screen." % target
		image = image.get_region(Rect2i(_panels[target].get_global_rect()))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if image.save_png(path) != OK:
		return "Couldn't save %s." % path
	return ""
