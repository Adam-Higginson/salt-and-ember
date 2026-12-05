@tool
class_name SeDirector
extends RefCounted
## What Direct does to the open location, with none of its controls: making and
## setting shots and marks, looking through a shot, standing someone on a mark,
## previewing a performance, and moves. Every change to the scene goes through
## Godot's undo (see [StageEdits] and [method SeEditor.commit]).

## Which shot is looked through changed, or the game frame was turned on or off.
signal looking_changed
## A preview started or stopped.
signal preview_changed

## Set in [SeMemory] once the game's frame over the view has been hidden. It
## shows otherwise: a tall view holds more than the game's screen does, so
## without it you can't see what a new shot will take in.
const GAME_FRAME_HIDDEN_FLAG: StringName = &"direct.game_frame_hidden"
## How many frames Godot's Preview box may take to appear.
const PREVIEW_FRAMES: int = 10
## Said when something needs your own view while you're looking through a shot.
const STOP_FIRST: String = ("You're looking through a shot. Press Stop looking, or untick Preview at"
		+ " the top left of the view, then move your view and try again.")

var _services: SeServices
var _preview: PerformancePreview
## The node path of the person being previewed, or "", and what they're doing.
var _previewing: String = ""
var _performing: StringName = &""
## The node path of the shot looked through, or "".
var _looking: String = ""
## Whether your view was steered to a marker shot, where it was before, and
## where it was put.
var _steered: bool = false
var _view_before: Transform3D = Transform3D.IDENTITY
var _view_put: Transform3D = Transform3D.IDENTITY


## [param preview] must be in the tree, outside the edited scene.
func _init(services: SeServices, preview: PerformancePreview) -> void:
	_services = services
	_preview = preview
	services.workspace.selection_changed.connect(_on_selection_changed)
	services.workspace.location_changed.connect(_on_location_changed)
	services.workspace.running_changed.connect(_on_running_changed)


## The open location's root, if it is a 3D one.
func root() -> Node3D:
	var found: Node = _services.editor.edited_root()
	if found == null or found.scene_file_path != _services.workspace.location:
		return null
	return found as Node3D


## The node at [param path] from the location's root, or null.
func node_at(path: String) -> Node:
	var found: Node3D = root()
	if found == null or path.is_empty():
		return null
	return found.get_node_or_null(NodePath(path))


## The selected node if it is a [param kind] ([constant WorkspaceThing.SHOT]...).
func selected(kind: StringName) -> Node:
	var thing: WorkspaceThing = _services.workspace.selection
	if thing == null or thing.kind != kind:
		return null
	return node_at(thing.node_path)


## What the player calls [param node]: a shot's title, a person's name.
func title_of(node: Node) -> String:
	var found: Node3D = root()
	if node == null or found == null:
		return ""
	var thing: WorkspaceThing = WorkspaceThing.from_node(node, found)
	if thing.kind == WorkspaceThing.PERSON:
		return SeCatalogStory.of(_services.catalog).person_name(StringName(thing.id))
	return thing.title


# --- Shots

## The shot the shot commands act on: the one selected, else the one looked
## through.
func shot() -> Node3D:
	var found: Node3D = selected(WorkspaceThing.SHOT) as Node3D
	return found if found != null else looking()


## The shot being looked through, or null.
func looking() -> Node3D:
	var found: Node3D = node_at(_looking) as Node3D
	if found is Camera3D:
		# Unticking Godot's Preview by hand stops the look too.
		var box: CheckBox = _services.editor.preview_box()
		if box != null and not box.button_pressed:
			return null
	return found


## Whether something can be made from your view now, saying why not.
func view_free() -> bool:
	return _own_view() != null


## Why [param title] can't name a new shot, or "".
func shot_problem(title: String) -> String:
	var found: Node3D = root()
	if found == null:
		return "Open a 3D location first."
	return StageEdits.title_problem(found, title, WorkspaceThing.SHOTS_GROUP)


## A new shot named [param title] from your view, holding what the game's frame
## holds. Selects it and returns it, or says why not and returns null.
func new_shot(title: String) -> Node3D:
	var camera: Camera3D = _own_view()
	if camera == null or _refuse(shot_problem(title)):
		return null
	var fov: float = GameFrame.fov_in_frame(camera.fov, _services.editor.view_size())
	var change: SceneChange = StageEdits.new_shot(root(), title, camera.global_transform, fov)
	_services.editor.commit_scene(change)
	_services.editor.select_node(change.added)
	_services.say("Added the shot “%s”." % title.strip_edges())
	return change.added as Node3D


## Moves the shot to see what's in the game's frame over your view. A camera
## takes the frame's width of lens too; a marker always has the game's own.
func set_to_view() -> bool:
	var target: Node3D = shot()
	if target == null:
		return not _refuse("Click a shot first.")
	var camera: Camera3D = _own_view()
	if camera == null:
		return false
	var said: String = title_of(target)
	var fov: float = GameFrame.fov_in_frame(camera.fov, _services.editor.view_size())
	_services.editor.commit_scene(StageEdits.set_to_view(target, camera.global_transform, said, fov))
	# The view is the shot's now: Stop looking leaves you in it.
	_steered = false
	if target is Camera3D:
		_services.say("“%s” now sees what's in the game frame." % said)
	else:
		_services.say("“%s” moved here. A marker shot keeps the game's lens: see the monitor." % said)
	return true


## Shows what [param target] sees (the selected shot by default). A camera is
## shown by Godot's Preview; a marker shot steers your view there. The area
## draws the shot's own picture over the view where neither shows it whole.
func look_through(target: Node3D = null) -> void:
	if target == null:
		target = shot()
	var found: Node3D = root()
	if target == null or found == null:
		_refuse("Click a shot first.")
		return
	# First, while the last look is still the one the box would be ending.
	_untick_preview()
	_looking = String(found.get_path_to(target))
	_services.editor.show_main_screen("3D")
	if target is Camera3D:
		_services.editor.select_node(target)
		looking_changed.emit()
		await _tick_preview(target)
	else:
		var camera: Camera3D = _services.editor.view_camera()
		# From one marker shot to another, your own view is still the first.
		if camera != null and not _where_put(camera):
			_view_before = camera.global_transform
		_view_put = ShotPose.of(target).transform
		_steered = camera != null
		_steer(_view_put)
		looking_changed.emit()


## Back to your own view. After a marker shot, only if you haven't moved from
## where it put you.
func stop_looking() -> void:
	# Read first: unticking Preview clears the look.
	var target: Node = node_at(_looking)
	_untick_preview()
	var camera: Camera3D = _services.editor.view_camera()
	if target != null and not target is Camera3D and camera != null and _where_put(camera):
		_steer(_view_before)
		_steered = false
	if _looking.is_empty():
		return
	_looking = ""
	looking_changed.emit()


# --- The game's frame

func game_frame_on() -> bool:
	return not _services.memory.is_set(GAME_FRAME_HIDDEN_FLAG)


## Draws the game's 16:9 frame over the view, or stops.
func toggle_game_frame() -> void:
	_services.memory.set_flag(GAME_FRAME_HIDDEN_FLAG, game_frame_on())
	looking_changed.emit()


# --- Marks

func mark_problem(title: String) -> String:
	var found: Node3D = root()
	if found == null:
		return "Open a 3D location first."
	return StageEdits.title_problem(found, title, WorkspaceThing.MARKS_GROUP)


## A new mark named [param title] where the middle of your view meets the
## location, facing back at you.
func new_mark(title: String) -> Node3D:
	var camera: Camera3D = _own_view()
	if camera == null or _refuse(mark_problem(title)):
		return null
	var view: Transform3D = camera.global_transform
	var hit: Variant = _services.editor.ground_hit(view.origin, -view.basis.z, _people())
	var change: SceneChange = StageEdits.new_mark(root(), title,
			StageEdits.mark_placement(view, hit))
	_services.editor.commit_scene(change)
	_services.editor.select_node(change.added)
	_services.say("Added the mark “%s”." % title.strip_edges())
	return change.added as Node3D


## Moves your view to look at [param mark] (the selected one by default).
func go_to_mark(mark: Node3D = null) -> void:
	if mark == null:
		mark = selected(WorkspaceThing.MARK) as Node3D
	if mark == null:
		_refuse("Click a mark first.")
		return
	stop_looking()
	_services.editor.show_main_screen("3D")
	_steer(StageEdits.mark_view(mark.global_transform))


# --- People

## Stands [param person] on [param mark], as [code]@place[/code] does.
func put_at_mark(person: Node3D, mark: Node3D) -> bool:
	var found: Node3D = root()
	if found == null or person == null or mark == null:
		return not _refuse("Choose who, and which mark.")
	if _refuse(StageEdits.move_problem(person, found)):
		return false
	stop_preview()
	var who: String = title_of(person)
	var where: String = title_of(mark)
	_services.editor.commit_scene(StageEdits.put_at_mark(person as Node3D, mark, who, where))
	var said: String = "%s: now on the mark “%s”." % [who, where]
	if StageEdits.is_player(person):
		said += " Facing as before: a script's @place turns you."
	_services.say(said)
	return true


## Why [param person] can't be stood on a mark, or "".
func move_problem(person: Node) -> String:
	var found: Node3D = root()
	return StageEdits.move_problem(person, found) if found != null else "Open a 3D location first."


## The person being previewed, or null.
func previewing() -> Node:
	return node_at(_previewing)


## What they're previewing, or &"".
func performing() -> StringName:
	return _performing


## Plays [param clip] on [param person] in the view, leaving the scene as it is.
func preview(person: Node, clip: StringName) -> bool:
	stop_preview()
	var found: Node3D = root()
	if found == null or person == null:
		return not _refuse("Choose who first.")
	var figure: Node3D = PerformancePreview.figure_in(person)
	if figure == null or not _preview.show_on(figure, person.get_node_or_null(^"Animator")) \
			or not _preview.play(clip):
		_preview.stop()
		return not _refuse("%s can't be previewed doing that here (their art may be missing)."
				% title_of(person))
	_previewing = String(found.get_path_to(person))
	_performing = clip
	preview_changed.emit()
	return true


func stop_preview() -> void:
	if _previewing.is_empty():
		return
	_preview.stop()
	_previewing = ""
	_performing = &""
	preview_changed.emit()


# --- Timelines

## Opens [param move] of the clips player at [param player_path] in the
## Animation panel.
func open_timeline(player_path: String, move: StringName) -> bool:
	var player: AnimationPlayer = node_at(player_path) as AnimationPlayer
	if player == null or not player.has_animation(move):
		return not _refuse("That timeline isn't here any more.")
	_services.editor.show_animation(player, move)
	# For Home's "Continue": the player may have been selected already.
	_services.note_timeline()
	_services.say("“%s” is open in the Animation panel."
			% WorkspaceNames.words(String(move).get_file()))
	return true


func new_move_problem(title: String) -> String:
	var found: Node3D = root()
	if found == null:
		return "Open a 3D location first."
	return StageEdits.move_title_problem(found, title)


## A new move named [param title], opened in the Animation panel. With a shot
## selected it starts as a push-in on it, else it is empty.
func new_move(title: String) -> bool:
	if _refuse(new_move_problem(title)):
		return false
	var target: Node3D = selected(WorkspaceThing.SHOT) as Node3D
	_services.editor.commit_scene(StageEdits.new_move(root(), title, target))
	var id: StringName = StageEdits.move_id(title)
	for player: SeCatalogDirect.ClipPlayer in SeCatalogDirect.of(_services.catalog) \
			.clip_players(_services.workspace.location):
		for move: SeCatalogDirect.Move in player.moves:
			if move.id == id:
				open_timeline(player.path, id)
				var what: String = "a push-in on “%s”" % title_of(target) if target != null \
						else "empty, ready to key"
				_services.say("Added the move “%s”: %s." % [title.strip_edges(), what])
				return true
	return not _refuse("The move couldn't be added.")


## Stops the preview and the look: the plugin is being turned off.
func shutdown() -> void:
	stop_preview()
	_looking = ""


# Says [param problem] if there is one. Returns whether there was.
func _refuse(problem: String) -> bool:
	if problem.is_empty():
		return false
	_services.say(problem, true)
	return true


# The nodes of everyone in the location.
func _people() -> Array[Node]:
	var found: Array[Node] = []
	for thing: WorkspaceThing in SeCatalogDirect.of(_services.catalog) \
			.people(_services.workspace.location):
		var person: Node = node_at(thing.node_path)
		if person != null:
			found.append(person)
	return found


# Your own view's camera, or null (said) if there isn't one or it's showing a
# shot.
func _own_view() -> Camera3D:
	if root() == null:
		_refuse("Open a 3D location first.")
		return null
	var box: CheckBox = _services.editor.preview_box()
	if box != null and box.visible and box.button_pressed:
		_refuse(STOP_FIRST)
		return null
	var camera: Camera3D = _services.editor.view_camera()
	if camera == null:
		_refuse("The 3D view isn't ready yet.")
	return camera


# Whether [param camera] is still where a marker shot put it.
func _where_put(camera: Camera3D) -> bool:
	return _steered and camera.global_transform.is_equal_approx(_view_put)


func _steer(to: Transform3D) -> void:
	var camera: Camera3D = _services.editor.view_camera()
	if camera != null:
		camera.global_transform = to


# Ticks Godot's Preview for [param camera], which must be selected. The box
# only appears once the selection has been taken in.
func _tick_preview(camera: Node3D) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for frame: int in PREVIEW_FRAMES:
		await tree.process_frame
		# Looking at something else by now.
		if node_at(_looking) != camera:
			return
		var box: CheckBox = _services.editor.preview_box()
		if box != null and box.visible:
			# So unticking it by hand is noticed too.
			if not box.toggled.is_connected(_on_preview_toggled):
				box.toggled.connect(_on_preview_toggled)
			box.button_pressed = true
			looking_changed.emit()
			return
	_services.say("Tick Preview at the top left of the view to look through it.")


func _untick_preview() -> void:
	var box: CheckBox = _services.editor.preview_box()
	if box != null and box.button_pressed:
		box.button_pressed = false


func _on_preview_toggled(on: bool) -> void:
	if not on and node_at(_looking) is Camera3D:
		_looking = ""
		looking_changed.emit()


func _on_selection_changed(thing: WorkspaceThing) -> void:
	var path: String = thing.node_path if thing != null else ""
	if not _previewing.is_empty() and path != _previewing:
		stop_preview()
	if not _looking.is_empty() and path != _looking:
		_looking = ""
		looking_changed.emit()


func _on_location_changed(_path: String) -> void:
	stop_preview()
	# The view you had was another location's.
	_steered = false
	if not _looking.is_empty():
		_looking = ""
		looking_changed.emit()


func _on_running_changed(running: bool) -> void:
	if running:
		stop_preview()
