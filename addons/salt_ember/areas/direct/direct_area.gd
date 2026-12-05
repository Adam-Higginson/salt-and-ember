@tool
class_name SeDirectArea
extends SeArea
## Direct: compose what the camera sees. The selection card says what is
## selected and what can be done with it; below are the monitor, the location's
## shots as pictures, and its marks, people and timelines. What it does is in
## [SeDirector].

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

## The card's least height, so the lists below don't jump as it changes.
const CARD_HEIGHT: int = 104
## How many places the card says something is used before "and more".
const MOST_USES: int = 3

var _director: SeDirector
var _pictures: SeShotPictures
var _overlay: SeFrameOverlay
var _prompt: SeNamePrompt
var _picker: SePicker
## What the picker is choosing: PUT_AT_MARK, PUT_SOMEONE or PREVIEW.
var _picking: StringName = &""
## The node path the choice is about: who to put, or the mark to put them on.
var _picking_for: String = ""
## What the prompt is naming: NEW_SHOT, NEW_MARK or NEW_MOVE.
var _naming: StringName = &""
## The tiles on screen, by picture name.
var _tiles: Dictionary[String, SePictureTile] = {}
## The shot last shown in the monitor: it stays while something else is selected.
var _monitored: String = ""
## Whether you've moved your view since looking through a marker shot.
var _view_moved: bool = false

var _nothing: SeNotice
var _body: VBoxContainer
var _card: SeCard
var _monitor: SeMonitor
var _grid: GridContainer
var _no_shots: SeNotice
var _marks: VBoxContainer
var _people: VBoxContainer
var _timelines: VBoxContainer
var _footer: HFlowContainer


func register_commands(commands: SeCommands) -> void:
	var preview: PerformancePreview = PerformancePreview.new()
	add_child(preview)
	_director = SeDirector.new(services, preview)
	_pictures = SeShotPictures.new()
	_pictures.wanted = _wants_pictures
	_pictures.taken.connect(_on_picture_taken)
	add_child(_pictures)
	_prompt = SeNamePrompt.new()
	_prompt.named.connect(_on_named)
	add_child(_prompt)
	_picker = SePicker.new()
	_picker.picked.connect(_on_picked)
	add_child(_picker)

	_command(commands, NEW_SHOT, "New shot from my view", &"Add",
			"a camera where your view is", _ask.bind(NEW_SHOT), _in_location)
	_command(commands, SET_TO_VIEW, "Set to my view", &"Camera3D",
			"move the shot to see what your view sees", _director.set_to_view, _has_shot)
	_command(commands, LOOK_THROUGH, "Look through", &"GuiVisibilityVisible",
			"see what the shot sees", func() -> void: _director.look_through(), _has_shot)
	_command(commands, STOP_LOOKING, "Stop looking", &"GuiVisibilityHidden",
			"back to your own view", _director.stop_looking, _is_looking)
	_command(commands, REFRESH_PICTURES, "Refresh pictures", &"Reload",
			"take them again after changing the location", _refresh_pictures, _in_location)
	_command(commands, GAME_FRAME, "Game frame over the view", &"Viewport",
			"show or hide what the game's 16:9 screen holds", _director.toggle_game_frame,
			_in_location)
	_command(commands, NEW_MARK, "New mark here", &"Add",
			"a spot where the middle of your view is", _ask.bind(NEW_MARK), _in_location)
	_command(commands, GO_TO_MARK, "Go there", &"ArrowRight", "move your view to the mark",
			func() -> void: _director.go_to_mark(), _has.bind(WorkspaceThing.MARK))
	_command(commands, PUT_AT_MARK, "Put at a mark…", &"Marker3D",
			"stand them on one of the location's marks", _choose.bind(PUT_AT_MARK),
			_has.bind(WorkspaceThing.PERSON))
	_command(commands, PUT_SOMEONE, "Put someone here…", &"CharacterBody3D",
			"stand someone on this mark", _choose.bind(PUT_SOMEONE),
			_has.bind(WorkspaceThing.MARK))
	_command(commands, PREVIEW, "Preview a performance…", &"Play",
			"play one on them in the view; the scene isn't changed", _choose.bind(PREVIEW),
			_has.bind(WorkspaceThing.PERSON))
	_command(commands, STOP_PREVIEW, "Stop preview", &"Stop", "put them back as they were",
			_director.stop_preview, _is_previewing)
	_command(commands, OPEN_TIMELINE, "Open in timeline", &"Animation",
			"show the move in the Animation panel", _open_selected_timeline, _has_timeline)
	_command(commands, ADD_AUDIO, "Add music or sound", &"AudioStreamPlayer",
			"on this timeline, in the Audio tab", _add_audio, _has_timeline)
	_command(commands, NEW_MOVE, "New move", &"Add",
			"motion over time; a push-in if a shot is selected", _ask.bind(NEW_MOVE),
			_in_location)

	_director.looking_changed.connect(func() -> void: _view_moved = false)
	_director.looking_changed.connect(_on_director_changed)
	_director.preview_changed.connect(_on_director_changed)
	services.workspace.location_changed.connect(_update_overlay.unbind(1))
	services.workspace.selection_changed.connect(_update_overlay.unbind(1))
	services.workspace.running_changed.connect(_update_overlay.unbind(1))
	services.workspace.edited.connect(_on_scene_edited)
	services.workspace.location_changed.connect(func(_path: String) -> void: _monitored = "")


## What it does to the location, for the tests.
func director() -> SeDirector:
	return _director


func _build() -> void:
	_nothing = SeNotice.new()
	add_child(_nothing)
	_body = _box(SeStyle.SPACE_S)
	add_child(_body)
	_card = SeCard.new()
	_card.custom_minimum_size.y = SeStyle.px(CARD_HEIGHT)
	_body.add_child(_card)
	_monitor = SeMonitor.new(services, "This shot")
	_body.add_child(_monitor)

	_body.add_child(SeSectionHeader.new("Shots here", _header_button(REFRESH_PICTURES, "")))
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS))
	_grid.add_theme_constant_override(&"v_separation", SeStyle.px(SeStyle.SPACE_XS))
	_body.add_child(_grid)
	_no_shots = SeNotice.new("This location has no shots yet.",
			services.editor.icon(&"Camera3D"),
			SeCommandButton.new(services.commands, NEW_SHOT, services.editor, true))
	_body.add_child(_no_shots)

	_body.add_child(SeSectionHeader.new("Marks here", _header_button(NEW_MARK, "New mark here")))
	_marks = _box(2)
	_body.add_child(_marks)
	_body.add_child(SeSectionHeader.new("People here"))
	_people = _box(2)
	_body.add_child(_people)
	_body.add_child(SeSectionHeader.new("Timelines here", _header_button(NEW_MOVE, "New move")))
	_timelines = _box(2)
	_body.add_child(_timelines)
	_footer = HFlowContainer.new()
	_body.add_child(_footer)


func _refresh() -> void:
	var root: Node3D = _director.root()
	_body.visible = root != null
	_nothing.visible = root == null
	if root == null:
		var said: String = "Open a location to direct it."
		if not services.workspace.location.is_empty():
			said = "This location isn't 3D, so there's nothing to direct here."
		_nothing.set_content(said, services.editor.icon(&"Camera3D"), SeCommandButton.new(
				services.commands, SeDockView.LOCATION_COMMAND, services.editor, true))
		_update_overlay()
		return
	_refresh_card()
	_refresh_monitor()
	_refresh_shots(root)
	_refresh_marks(root)
	_refresh_people(root)
	_refresh_timelines()
	_clear(_footer)
	_footer.add_child(SeCommandButton.new(services.commands, GAME_FRAME, services.editor, false,
			"Hide game frame" if _director.game_frame_on() else "Show game frame"))
	_update_overlay()
	services.commands.refresh()
	_pictures.take_waiting()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _director != null:
			_director.shutdown()
		if is_instance_valid(_overlay):
			_overlay.queue_free()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and _director != null:
		# The game's frame is only over the view while Direct is on screen.
		_update_overlay.call_deferred()


# --- The card

# What the card is about: the selection, else the shot looked through.
func _subject() -> WorkspaceThing:
	var thing: WorkspaceThing = services.workspace.selection
	if thing != null and thing.kind != WorkspaceThing.PART \
			and _director.node_at(thing.node_path) != null:
		return thing
	var looked: Node3D = _director.looking()
	return WorkspaceThing.from_node(looked, _director.root()) if looked != null else null


func _refresh_card() -> void:
	var thing: WorkspaceThing = _subject()
	var others: Array[Button] = []
	if thing == null:
		_card.set_content("Direct", "Nothing selected",
				"Click a shot below, or select a mark, person or timeline in the view.")
		_card.set_actions(_button(NEW_SHOT, true))
		return
	var node: Node = _director.node_at(thing.node_path)
	var title: String = _director.title_of(node)
	match thing.kind:
		WorkspaceThing.SHOT:
			var looking: bool = _director.looking() == node
			_card.set_content("Looking through" if looking else "Selected · shot", title,
					_shot_facts(thing, node as Node3D))
			others.append(_button(SET_TO_VIEW))
			if _moves_of(node as Node3D).is_empty():
				others.append(_button(NEW_MOVE, false, "New push-in"))
			else:
				others.append(_button(OPEN_TIMELINE))
			_card.set_actions(_button(STOP_LOOKING if looking else LOOK_THROUGH, true), others)
		WorkspaceThing.MARK:
			_card.set_content("Selected · mark", title, _mark_facts(thing, node as Node3D))
			others.append(_button(PUT_SOMEONE))
			_card.set_actions(_button(GO_TO_MARK, true), others)
		WorkspaceThing.PERSON:
			var doing: bool = _director.previewing() == node
			_card.set_content("Selected · person", title, _person_facts(node as Node3D))
			if doing:
				others.append(_button(PREVIEW, false, "Another…"))
			if _director.move_problem(node).is_empty():
				others.append(_button(PUT_AT_MARK))
			_card.set_actions(_button(STOP_PREVIEW if doing else PREVIEW, true), others)
		WorkspaceThing.TIMELINE:
			_card.set_content("Selected · timeline", title, _timeline_facts(thing))
			_card.set_actions(_button(OPEN_TIMELINE, true), [_button(ADD_AUDIO)])


func _shot_facts(thing: WorkspaceThing, shot: Node3D) -> String:
	var facts: PackedStringArray = PackedStringArray()
	for move: ShotMotion.Moving in _moves_of(shot):
		facts.append("Moves in [b]%s[/b] (%.1f s)" % [
				WorkspaceNames.words(String(move.animation).get_file()), move.length])
	facts.append_array(_used_in(ScriptUses.SHOT_CUES, thing.id))
	if _used_in(ScriptUses.SHOT_CUES, thing.id).is_empty():
		facts.append("Not used in a conversation yet.")
	return "\n".join(facts)


func _mark_facts(thing: WorkspaceThing, mark: Node3D) -> String:
	var facts: PackedStringArray = PackedStringArray()
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(services.catalog).moments():
		if moment.scene == services.workspace.location and moment.spawn == mark.name:
			facts.append("[b]%s[/b] starts you here" % moment.title)
	facts.append_array(_used_in(ScriptUses.MARK_CUES, thing.id))
	if facts.is_empty():
		facts.append("Not used by a conversation or moment yet.")
	return "\n".join(facts)


func _person_facts(person: Node3D) -> String:
	if _director.previewing() == person:
		return "Doing [b]%s[/b], as a preview: the scene isn't changed." \
				% WorkspaceNames.performance(_director.performing())
	var stuck: String = _director.move_problem(person)
	if not stuck.is_empty():
		return stuck
	var mark: String = _mark_under(person)
	return "On the mark [b]%s[/b]" % mark if not mark.is_empty() else "Not on a mark."


func _timeline_facts(thing: WorkspaceThing) -> String:
	var facts: PackedStringArray = PackedStringArray()
	for player: SeCatalogDirect.ClipPlayer in SeCatalogDirect.of(services.catalog) \
			.clip_players(services.workspace.location):
		if player.path != thing.node_path:
			continue
		for move: SeCatalogDirect.Move in player.moves:
			facts.append("[b]%s[/b] · %.1f s" % [move.title, move.length])
	return "\n".join(facts) if not facts.is_empty() else "No moves yet."


# "Used in Workshop, line 4", for up to a few places.
func _used_in(cues: Dictionary[StringName, int], id: String) -> PackedStringArray:
	var uses: Array[ScriptUses.Use] = SeCatalogDirect.of(services.catalog) \
			.uses(services.workspace.location, cues, id)
	var said: PackedStringArray = PackedStringArray()
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	for index: int in mini(uses.size(), MOST_USES):
		var talk: SeCatalogStory.Talk = story.conversation(uses[index].conversation)
		var name: String = talk.title if talk != null else String(uses[index].conversation)
		said.append("Used in [b]%s[/b], line %d" % [name, uses[index].line])
	if uses.size() > MOST_USES:
		said.append("and %d more places" % (uses.size() - MOST_USES))
	return said


# --- The monitor and the lists

func _refresh_monitor() -> void:
	var thing: WorkspaceThing = _subject()
	if thing != null and thing.kind == WorkspaceThing.SHOT:
		_monitored = thing.id
	if _monitored.is_empty():
		_monitor.clear_line_shot("Click a shot to see it here.")
	else:
		_monitor.show_line_shot(services.workspace.location, _monitored)


func _refresh_shots(root: Node3D) -> void:
	_clear(_grid)
	_tiles.clear()
	var shots: Array[WorkspaceThing] = SeCatalogDirect.of(services.catalog) \
			.shots(services.workspace.location)
	var subject: WorkspaceThing = _subject()
	for thing: WorkspaceThing in shots:
		var node: Node3D = root.get_node_or_null(NodePath(thing.node_path)) as Node3D
		if node == null or ShotPose.of(node) == null:
			continue
		var tile: SePictureTile = SePictureTile.new(thing.title,
				services.editor.icon(&"Camera3D"))
		tile.selected = subject != null and subject.node_path == thing.node_path
		tile.pressed.connect(_select.bind(thing.node_path))
		tile.activated.connect(_look_at.bind(thing.node_path))
		_grid.add_child(tile)
		var picture: String = SeShotPictures.name_of(
				services.workspace.location, thing.node_path, node)
		_tiles[picture] = tile
		tile.set_picture(_pictures.picture(picture, node))
	_no_shots.visible = _grid.get_child_count() == 0
	_grid.visible = not _no_shots.visible
	if _grid.visible:
		var add: SeCommandButton = SeCommandButton.new(services.commands, NEW_SHOT,
				services.editor, false, "New shot from my view")
		add.theme_type_variation = &"SeTileNew"
		add.custom_minimum_size.y = SeStyle.px(SePictureTile.HEIGHT)
		add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		_grid.add_child(add)


func _refresh_marks(root: Node3D) -> void:
	_clear(_marks)
	var subject: WorkspaceThing = _subject()
	for thing: WorkspaceThing in SeCatalogDirect.of(services.catalog) \
			.marks(services.workspace.location):
		var row: SeListRow = SeListRow.new(thing.title, "", services.editor.icon(&"Marker3D"))
		row.selected = subject != null and subject.node_path == thing.node_path
		row.chosen.connect(_select.bind(thing.node_path))
		row.activated.connect(_go_to.bind(thing.node_path))
		row.add_action(services.editor.icon(&"ArrowRight"), "Go there",
				_go_to.bind(thing.node_path))
		_marks.add_child(row)
	if _marks.get_child_count() == 0 and root != null:
		_marks.add_child(SeNotice.new("No marks here yet.", services.editor.icon(&"Marker3D"),
				SeCommandButton.new(services.commands, NEW_MARK, services.editor)))


func _refresh_people(root: Node3D) -> void:
	_clear(_people)
	var subject: WorkspaceThing = _subject()
	for thing: WorkspaceThing in SeCatalogDirect.of(services.catalog) \
			.people(services.workspace.location):
		var node: Node3D = root.get_node_or_null(NodePath(thing.node_path)) as Node3D
		if node == null:
			continue
		var doing: bool = _director.previewing() == node
		var state: String = ""
		if doing:
			state = WorkspaceNames.performance(_director.performing())
		elif thing.id == "lantern":
			state = "by your shoulder"
		elif _director.move_problem(node).is_empty():
			state = _mark_under(node)
		var row: SeListRow = SeListRow.new(thing.title, state,
				services.editor.icon(&"CharacterBody3D"))
		row.selected = subject != null and subject.node_path == thing.node_path
		row.chosen.connect(_select.bind(thing.node_path))
		row.activated.connect(_choose_for.bind(PREVIEW, thing.node_path, row))
		if doing:
			row.add_action(services.editor.icon(&"Stop"), "Stop preview", _director.stop_preview)
		else:
			row.add_action(services.editor.icon(&"Play"), "Preview a performance",
					_choose_for.bind(PREVIEW, thing.node_path, row))
		_people.add_child(row)
	if _people.get_child_count() == 0:
		var world: Button = null
		if services.commands.find(&"area.world") != null:
			world = SeCommandButton.new(services.commands, &"area.world", services.editor)
		_people.add_child(SeNotice.new("Nobody is in this location.",
				services.editor.icon(&"CharacterBody3D"), world))


func _refresh_timelines() -> void:
	_clear(_timelines)
	for player: SeCatalogDirect.ClipPlayer in SeCatalogDirect.of(services.catalog) \
			.clip_players(services.workspace.location):
		for move: SeCatalogDirect.Move in player.moves:
			var row: SeListRow = SeListRow.new(move.title,
					"%.1f s%s" % [move.length, ", loops" if move.loops else ""],
					services.editor.icon(&"Animation"))
			row.activated.connect(_director.open_timeline.bind(player.path, move.id))
			row.add_action(services.editor.icon(&"Animation"), "Open in timeline",
					_director.open_timeline.bind(player.path, move.id))
			_timelines.add_child(row)
	if _timelines.get_child_count() == 0:
		_timelines.add_child(SeNotice.new("No timelines here yet.",
				services.editor.icon(&"Animation"),
				SeCommandButton.new(services.commands, NEW_MOVE, services.editor)))


# --- Doing things

func _select(node_path: String) -> void:
	var node: Node = _director.node_at(node_path)
	if node != null:
		services.editor.select_node(node)


func _look_at(node_path: String) -> void:
	var shot: Node3D = _director.node_at(node_path) as Node3D
	if shot != null:
		_director.look_through(shot)


func _go_to(node_path: String) -> void:
	var mark: Node3D = _director.node_at(node_path) as Node3D
	if mark != null:
		_select(node_path)
		_director.go_to_mark(mark)


# The commands that need a name or a choice bring Direct forward first, so
# there is something to put the popup under.
func _ask(what: StringName) -> void:
	services.show_area(&"direct")
	# Rather than ask for a name that would only be refused.
	if what != NEW_MOVE and not _director.view_free():
		return
	_naming = what
	match what:
		NEW_SHOT:
			_prompt.ask(_anchor(), "Name the new shot", "Add shot", _director.shot_problem,
					"Low and wide")
		NEW_MARK:
			_prompt.ask(_anchor(), "Name the new mark", "Add mark", _director.mark_problem,
					"By the door")
		NEW_MOVE:
			_prompt.ask(_anchor(), "Name the new move", "Add move",
					_director.new_move_problem, "Slow push-in")


func _on_named(title: String) -> void:
	match _naming:
		NEW_SHOT:
			_director.new_shot(title)
		NEW_MARK:
			_director.new_mark(title)
		NEW_MOVE:
			_director.new_move(title)


func _choose(what: StringName) -> void:
	services.show_area(&"direct")
	var thing: WorkspaceThing = _subject()
	if thing != null:
		_choose_for(what, thing.node_path, _anchor())


func _choose_for(what: StringName, node_path: String, anchor: Control) -> void:
	var location: String = services.workspace.location
	var direct: SeCatalogDirect = SeCatalogDirect.of(services.catalog)
	var items: Array[SePickerItem] = []
	_picking = what
	_picking_for = node_path
	match what:
		PUT_AT_MARK:
			for mark: WorkspaceThing in direct.marks(location):
				items.append(SePickerItem.new(mark.node_path, mark.title, "", mark.id))
			_picker.set_items(items)
		PUT_SOMEONE:
			for person: WorkspaceThing in direct.people(location):
				if _director.move_problem(_director.node_at(person.node_path)).is_empty():
					items.append(SePickerItem.new(person.node_path, person.title, "", person.id))
			if items.is_empty():
				services.say("Nobody here can be put on a mark.", true)
				return
			_picker.set_items(items)
		PREVIEW:
			var person: Node = _director.node_at(node_path)
			if person == null:
				return
			var who: StringName = StringName(WorkspaceThing.from_node(person,
					_director.root()).id)
			for each: SeCatalogDirect.PersonPerformance in direct.performances(location, who):
				items.append(SePickerItem.new(String(each.id), each.title, "", String(each.id)))
			if items.is_empty():
				services.say("%s has nothing to preview here (their art may be missing)."
						% _director.title_of(person), true)
				return
			_picker.set_items(items, _preview_for, services.editor.icon(&"Play"))
	if anchor != null and anchor.is_visible_in_tree():
		_picker.open_under(anchor)


func _preview_for(clip: String) -> void:
	var person: Node = _director.node_at(_picking_for)
	if person != null:
		_director.preview(person, StringName(clip))


func _on_picked(id: String) -> void:
	match _picking:
		PUT_AT_MARK:
			_director.put_at_mark(_director.node_at(_picking_for) as Node3D,
					_director.node_at(id) as Node3D)
		PUT_SOMEONE:
			_director.put_at_mark(_director.node_at(id) as Node3D,
					_director.node_at(_picking_for) as Node3D)
		PREVIEW:
			# Selected first, as selecting someone else would stop it.
			_select(_picking_for)
			_preview_for(id)


func _open_selected_timeline() -> void:
	var thing: WorkspaceThing = _subject()
	if thing == null:
		return
	if thing.kind == WorkspaceThing.TIMELINE:
		var player: AnimationPlayer = _director.node_at(thing.node_path) as AnimationPlayer
		# The one last open in the Animation panel, else the first.
		if player.has_animation(player.assigned_animation):
			_director.open_timeline(thing.node_path, StringName(player.assigned_animation))
			return
		for animation: String in player.get_animation_list():
			if animation.get_file() != "RESET":
				_director.open_timeline(thing.node_path, StringName(animation))
				return
		return
	var moves: Array[ShotMotion.Moving] = _moves_of(_director.node_at(thing.node_path) as Node3D)
	if not moves.is_empty():
		_director.open_timeline(
				String(_director.root().get_path_to(moves[0].player)), moves[0].animation)


# The Audio tab does the adding, to whatever the Animation panel shows.
func _add_audio() -> void:
	_open_selected_timeline()
	services.commands.run(SeAudioArea.SHOW_ON_TIMELINE)


func _refresh_pictures() -> void:
	var location: String = services.workspace.location
	for thing: WorkspaceThing in SeCatalogDirect.of(services.catalog).shots(location):
		var shot: Node3D = _director.node_at(thing.node_path) as Node3D
		if shot != null and ShotPose.of(shot) != null:
			_pictures.retake(SeShotPictures.name_of(location, thing.node_path, shot), shot)
	if is_built():
		_monitor.refresh()


func _on_picture_taken(name: String, picture: Texture2D) -> void:
	var tile: SePictureTile = _tiles.get(name)
	if is_instance_valid(tile):
		tile.set_picture(picture)


func _wants_pictures() -> bool:
	return is_visible_in_tree() and not services.workspace.running


# --- The frame over the view

func _update_overlay() -> void:
	var looking: Node3D = _director.looking()
	var framing: bool = _director.game_frame_on() and is_visible_in_tree()
	var wanted: bool = _director.root() != null and not services.workspace.running \
			and (looking != null or framing)
	if not is_instance_valid(_overlay):
		if not wanted:
			return
		_overlay = SeFrameOverlay.new()
		if not services.editor.add_over_view(_overlay):
			_overlay.free()
			return
		_overlay.view_moved.connect(_on_view_moved)
	_overlay.visible = wanted
	if not wanted:
		_overlay.clear_shot()
		return
	if looking == null:
		_overlay.clear_shot()
		_overlay.say("Game frame 16:9", "A new shot from your view holds what's inside.", true)
		return
	var badge: String = "Looking through: %s · game frame 16:9" % _director.title_of(looking)
	if looking is Camera3D:
		# Godot's Preview draws the frame itself, unless the view crops it.
		_overlay.say(badge, "Tick Pilot to fly the shot, or Stop looking to move your own view.",
				false)
		_overlay.show_shot(looking, true)
	elif _view_moved:
		_overlay.clear_shot()
		_overlay.say("Moving: %s" % _director.title_of(looking),
				"“Set to my view” moves the shot here; the monitor shows what it sees.", false)
	else:
		_overlay.say(badge, "Move your view, then “Set to my view” in the dock.", false)
		_overlay.show_shot(looking, false, services.editor.view_camera())


func _on_view_moved() -> void:
	_view_moved = true
	_update_overlay()


func _on_director_changed() -> void:
	services.commands.refresh()
	_update_overlay()
	mark_stale()


func _on_scene_edited() -> void:
	services.commands.refresh()
	_update_overlay()
	mark_stale()


# --- What the commands check

func _in_location() -> bool:
	return _director.root() != null


func _has_shot() -> bool:
	return _director.shot() != null


func _is_looking() -> bool:
	return _director.looking() != null


func _is_previewing() -> bool:
	return _director.previewing() != null


func _has(kind: StringName) -> bool:
	return _director.selected(kind) != null


func _has_timeline() -> bool:
	if _director.selected(WorkspaceThing.TIMELINE) != null:
		return true
	return not _moves_of(_director.shot()).is_empty()


# --- Small helpers

func _moves_of(shot: Node3D) -> Array[ShotMotion.Moving]:
	var none: Array[ShotMotion.Moving] = []
	if shot == null or _director.root() == null:
		return none
	return ShotMotion.moves_of(_director.root(), shot)


# The title of the mark [param person] stands on, or "".
func _mark_under(person: Node3D) -> String:
	for mark: WorkspaceThing in SeCatalogDirect.of(services.catalog) \
			.marks(services.workspace.location):
		var node: Node3D = _director.node_at(mark.node_path) as Node3D
		if node != null and node.global_position.distance_to(person.global_position) < 0.1:
			return mark.title
	return ""


# Where a popup goes: under the button just pressed, else under the card.
func _anchor() -> Control:
	if not is_inside_tree():
		return null
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		return focused
	return _card


func _command(commands: SeCommands, id: StringName, label: String, icon: StringName,
		tooltip: String, action: Callable, check: Callable) -> void:
	commands.add(SeCommand.new(id, label, action).with_icon(icon).with_tooltip(tooltip)
			.when(check))


func _button(id: StringName, primary: bool = false, label: String = "") -> Button:
	return SeCommandButton.new(services.commands, id, services.editor, primary, label)


# A section header's action: quieter than a card's.
func _header_button(id: StringName, label: String) -> Button:
	var button: Button = _button(id, false, label)
	button.theme_type_variation = &"SeFlat"
	if label.is_empty():
		# An icon on its own: its name is in the tooltip.
		button.text = ""
	return button


static func _box(separation: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", SeStyle.px(separation))
	return box


static func _clear(list: Node) -> void:
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
