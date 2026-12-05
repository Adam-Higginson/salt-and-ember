@tool
class_name SeDirectArea
extends SeLazyArea
## Direct: compose what the camera sees. This registers the commands. What is
## shown, and the work behind them, is [code]SeDirectPanel[/code]'s, loaded the
## first time it is wanted (see [SeLazyArea]).

const ORDER: int = 30
const TITLE: String = "Direct"
const ICON: String = "Camera3D"
const ENTRIES: Array[Dictionary] = [{"label": "Compose a shot", "icon": "Camera3D"}]

const NEW_SHOT: StringName = &"direct.new_shot"
const SET_TO_VIEW: StringName = &"direct.set_to_view"
const LOOK_THROUGH: StringName = &"direct.look_through"
const STOP_LOOKING: StringName = &"direct.stop_looking"
const REFRESH_PICTURES: StringName = &"direct.refresh_pictures"
const GAME_FRAME: StringName = &"direct.game_frame"
const NEW_MARK: StringName = &"direct.new_mark"
const GO_TO_MARK: StringName = &"direct.go_to_mark"
const PUT_AT_MARK: StringName = &"direct.put_at_mark"
const PUT_SOMEONE: StringName = &"direct.put_someone_here"
const PREVIEW: StringName = &"direct.preview_performance"
const STOP_PREVIEW: StringName = &"direct.stop_preview"
const OPEN_TIMELINE: StringName = &"direct.open_timeline"
const NEW_MOVE: StringName = &"direct.new_move"
const ADD_AUDIO: StringName = &"direct.add_audio"
const PANEL: String = "res://addons/salt_ember/areas/direct/direct_panel.gd"


func panel_path() -> String:
	return PANEL


func register_commands(commands: SeCommands) -> void:
	_command(commands, NEW_SHOT, "New shot from my view", &"Add",
			"a camera where your view is", _do.bind(&"ask_name", NEW_SHOT),
			_in_location)
	_command(commands, SET_TO_VIEW, "Set to my view", &"Camera3D",
			"move the shot to see what your view sees", _do.bind(&"set_to_view"),
			_has_shot)
	_command(commands, LOOK_THROUGH, "Look through", &"GuiVisibilityVisible",
			"see what the shot sees", _do.bind(&"look_through"), _has_shot)
	_command(commands, STOP_LOOKING, "Stop looking", &"GuiVisibilityHidden",
			"back to your own view", _do.bind(&"stop_looking"), panel_says.bind(&"is_looking"))
	_command(commands, REFRESH_PICTURES, "Refresh pictures", &"Reload",
			"take them again after changing the location", _do.bind(&"refresh_pictures"),
			_in_location)
	_command(commands, GAME_FRAME, "Game frame over the view", &"Viewport",
			"show or hide what the game's 16:9 screen holds", _do.bind(&"toggle_game_frame"),
			_in_location)
	_command(commands, NEW_MARK, "New mark here", &"Add",
			"a spot where the middle of your view is", _do.bind(&"ask_name", NEW_MARK),
			_in_location)
	_command(commands, GO_TO_MARK, "Go there", &"ArrowRight", "move your view to the mark",
			_do.bind(&"go_to_mark"), _is_selected.bind(WorkspaceThing.MARK))
	_command(commands, PUT_AT_MARK, "Put at a mark…", &"Marker3D",
			"stand them on one of the location's marks", _do.bind(&"choose", PUT_AT_MARK),
			_is_selected.bind(WorkspaceThing.PERSON))
	_command(commands, PUT_SOMEONE, "Put someone here…", &"CharacterBody3D",
			"stand someone on this mark", _do.bind(&"choose", PUT_SOMEONE),
			_is_selected.bind(WorkspaceThing.MARK))
	_command(commands, PREVIEW, "Preview a performance…", &"Play",
			"play one on them in the view; the scene isn't changed", _do.bind(&"choose", PREVIEW),
			_is_selected.bind(WorkspaceThing.PERSON))
	_command(commands, STOP_PREVIEW, "Stop preview", &"Stop", "put them back as they were",
			_do.bind(&"stop_preview"), panel_says.bind(&"is_previewing"))
	_command(commands, OPEN_TIMELINE, "Open in timeline", &"Animation",
			"show the move in the Animation panel", _do.bind(&"open_selected_timeline"),
			_has_timeline)
	_command(commands, ADD_AUDIO, "Add music or sound", &"AudioStreamPlayer",
			"on this timeline, in the Audio tab", _do.bind(&"add_audio"),
			_has_timeline)
	_command(commands, NEW_MOVE, "New move", &"Add",
			"motion over time; a push-in if a shot is selected", _do.bind(&"ask_name", NEW_MOVE),
			_in_location)


## The open location's root, if it is a 3D one.
static func location_root(shared: SeServices) -> Node3D:
	var found: Node = shared.editor.edited_root()
	if found == null or found.scene_file_path != shared.workspace.location:
		return null
	return found as Node3D


## The node at [param path] from the location's root, or null.
static func node_in(shared: SeServices, path: String) -> Node:
	var found: Node3D = location_root(shared)
	if found == null or path.is_empty():
		return null
	return found.get_node_or_null(NodePath(path))


## The selected node if it is a [param kind] ([constant WorkspaceThing.SHOT]...).
static func selected_node(shared: SeServices, kind: StringName) -> Node:
	var thing: WorkspaceThing = shared.workspace.selection
	if thing == null or thing.kind != kind:
		return null
	return node_in(shared, thing.node_path)


func _do(method: StringName, with: StringName = &"") -> void:
	if with.is_empty():
		loaded().call(method)
	else:
		loaded().call(method, with)


# What the commands check. Asking mustn't make the panel (see [SeLazyArea]), and
# only a panel already made can be looking through a shot or previewing.
func _in_location() -> bool:
	return location_root(services) != null


func _is_selected(kind: StringName) -> bool:
	return selected_node(services, kind) != null


func _has_shot() -> bool:
	return _is_selected(WorkspaceThing.SHOT) or panel_says(&"is_looking")


func _has_timeline() -> bool:
	if panel != null:
		return panel_says(&"has_timeline")
	if _is_selected(WorkspaceThing.TIMELINE):
		return true
	var shot: Node3D = selected_node(services, WorkspaceThing.SHOT) as Node3D
	return shot != null and not ShotMotion.moves_of(location_root(services), shot).is_empty()


func _command(commands: SeCommands, id: StringName, label: String, icon: StringName,
		tooltip: String, action: Callable, check: Callable) -> void:
	commands.add(SeCommand.new(id, label, action).with_icon(icon).with_tooltip(tooltip)
			.when(check))
