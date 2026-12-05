@tool
class_name SePlayArea
extends SeArea
## Play (#350): start the game at any moment; stop, replay or restart it; take a
## picture; choose where it runs; see what's playing and what went wrong; and
## free F7 and F8 for the game.

const ORDER: int = 60
const TITLE: String = "Play"
const ICON: String = "Play"
const ENTRIES: Array[Dictionary] = [{"label": "Play from a moment", "icon": "Play"}]

const CHOOSE: StringName = &"play.choose"
const PLAY: StringName = &"play.play"
const STOP: StringName = &"play.stop"
const REPLAY: StringName = &"play.replay"
const RESTART: StringName = &"play.restart"
const PICTURE: StringName = &"play.picture"
const INSIDE: StringName = &"play.inside"
const MOVE_KEYS: StringName = &"play.f7_f8"
const KEYS_BACK: StringName = &"play.keys_back"
const SHOW_HIDDEN: StringName = &"play.show_hidden"

## The keys that always work. Restart and Replay take F7 and F8 once Godot's
## own are moved off them.
const PLAY_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_P
const STOP_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_X
const REPLAY_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_R
const RESTART_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_T
const PICTURE_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_C

## How often the clocks in Now playing move, while a game runs and it shows.
const TICK_SECONDS: float = 0.5
## The most problems of one run listed.
const PROBLEMS_SHOWN: int = 20

var _keys: SeEngineKeys
var _window: SeGameWindow
## Whether known noise is listed too.
var _show_hidden: bool = false
var _picture_path: String = ""
var _picture_error: String = ""
var _documents: Dictionary[String, DlgDocument] = {}
var _document_times: Dictionary[String, int] = {}

var _choose: SeCommandButton
var _about: Label
var _cannot: SeNotice
var _grid: SeButtonGrid
var _replay_button: SeCommandButton
var _restart_button: SeCommandButton
var _inside_note: Label
var _idle: SeNotice
var _broken: SeNotice
var _facts: VBoxContainer
var _picture_fact: SeFact
var _problems: VBoxContainer
var _keys_box: VBoxContainer
var _picker: SePicker
var _timer: Timer


func register_commands(commands: SeCommands) -> void:
	_keys = SeEngineKeys.new(services.editor)
	_window = SeGameWindow.new(services.editor)
	commands.add(SeCommand.new(CHOOSE, "Choose a moment…", _open_picker)
			.with_icon(&"Search").with_tooltip("pick the moment to start from"))
	commands.add(SeCommand.new(PLAY, "Play", _play).with_icon(&"Play")
			.with_tooltip("start the game at the chosen moment").with_keys(PLAY_KEY)
			.when(_can_play))
	commands.add(SeCommand.new(STOP, "Stop", services.player.stop).with_icon(&"Stop")
			.with_tooltip("close the running game").with_keys(STOP_KEY)
			.when(services.player.is_running))
	commands.add(SeCommand.new(REPLAY, "Replay this part", _replay).with_icon(&"Reload")
			.with_tooltip("play the last cutscene or conversation again, with your edits")
			.with_keys(REPLAY_KEY).when(_is_game_listening))
	commands.add(SeCommand.new(RESTART, "Restart the moment", _restart).with_icon(&"RotateLeft")
			.with_tooltip("load the location again and start the moment from clean")
			.with_keys(RESTART_KEY).when(_is_game_listening))
	commands.add(SeCommand.new(PICTURE, "Picture", _take_picture).with_icon(&"Camera2D")
			.with_tooltip("save a picture of what the game shows").with_keys(PICTURE_KEY)
			.when(_is_game_listening))
	commands.add(SeCommand.new(INSIDE, "Game inside Godot", _toggle_inside)
			.with_tooltip("play in Godot's Game tab, or in a window of its own")
			.when(_can_choose_window))
	commands.add(SeCommand.new(MOVE_KEYS, "Use F7 and F8 for Restart and Replay", _move_keys)
			.with_tooltip("moves Godot's Pause and Stop to Shift+F7 and Shift+F8, for every project")
			.when(_keys_are_taken))
	commands.add(SeCommand.new(KEYS_BACK, "Put Godot's keys back", _put_keys_back)
			.with_tooltip("Pause on F7 and Stop on F8 again, for every project")
			.when(_keys.are_ours))
	commands.add(SeCommand.new(SHOW_HIDDEN, "Show known messages", _toggle_hidden)
			.with_tooltip("list the messages that don't matter too"))
	_update_keys()
	services.link.running_changed.connect(_on_game_changed.unbind(1))
	services.link.broken_changed.connect(_on_game_changed.unbind(1))
	services.link.moment_changed.connect(_on_game_changed.unbind(1))
	services.link.now_changed.connect(_on_now_changed)
	services.link.problems_changed.connect(_on_problems_changed)
	services.link.picture_taken.connect(_on_picture_taken)


## The moment Play starts: the one chosen, else the one last chosen, else the
## first for the open location, else the first there is. Null if there are none.
func chosen() -> SeCatalogStory.Moment:
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	var found: SeCatalogStory.Moment = story.moment(services.workspace.moment)
	if found == null:
		found = story.moment(StringName(services.memory.text(SeMemory.MOMENT)))
	if found == null and not services.workspace.location.is_empty():
		for each: SeCatalogStory.Moment in story.moments():
			if services.player.scene_of(each.id) == services.workspace.location:
				return each
	if found == null and not story.moments().is_empty():
		found = story.moments()[0]
	return found


## The moment picker.
func picker() -> SePicker:
	return _picker


func _build() -> void:
	add_child(SeSectionHeader.new("Start from"))
	_choose = SeCommandButton.new(services.commands, CHOOSE, services.editor)
	_choose.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_choose.clip_text = true
	_choose.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_choose)
	_about = _small()
	_cannot = SeNotice.new()
	add_child(_cannot)
	_replay_button = SeCommandButton.new(services.commands, REPLAY, services.editor)
	_restart_button = SeCommandButton.new(services.commands, RESTART, services.editor)
	var buttons: Array[Control] = [
		SeCommandButton.new(services.commands, PLAY, services.editor, true),
		SeCommandButton.new(services.commands, STOP, services.editor),
		_replay_button,
		_restart_button,
		SeCommandButton.new(services.commands, PICTURE, services.editor),
		SeToggle.new(services.commands, INSIDE, _window.is_inside),
	]
	_grid = SeButtonGrid.new(buttons)
	add_child(_grid)
	_inside_note = _small()
	_picture_fact = SeFact.new()
	_picture_fact.visible = false
	add_child(_picture_fact)

	add_child(SeSectionHeader.new("Now playing"))
	_broken = SeNotice.new(
			"The game stopped on an error. The Debugger panel at the bottom says where.",
			services.editor.icon(&"StatusError"),
			SeCommandButton.new(services.commands, STOP, services.editor))
	add_child(_broken)
	# Not the ember one: Play above is already the main action here.
	_idle = SeNotice.new("Nothing is running. Press Play to start the moment.",
			services.editor.icon(&"Info"),
			SeCommandButton.new(services.commands, PLAY, services.editor))
	add_child(_idle)
	_facts = _column()

	add_child(SeSectionHeader.new("This run"))
	_problems = _column()

	add_child(SeSectionHeader.new("F7 and F8"))
	_keys_box = _column()

	_picker = SePicker.new()
	_picker.picked.connect(_on_picked)
	add_child(_picker)
	_timer = Timer.new()
	_timer.wait_time = TICK_SECONDS
	_timer.timeout.connect(_on_tick)
	add_child(_timer)


func _refresh() -> void:
	_update_keys()
	_show_chosen()
	_show_now()
	_show_picture()
	_show_problems()
	_show_keys()
	services.commands.refresh()


func _notification(what: int) -> void:
	# Godot calls SeArea's own too: no super() needed.
	if what == NOTIFICATION_VISIBILITY_CHANGED and _timer != null:
		_set_ticking()


func _small() -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = &"SeSmall"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label


func _column() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	add_child(column)
	return column


# The chosen moment, what it will do, and why it can't if it can't.
func _show_chosen() -> void:
	var moment: SeCatalogStory.Moment = chosen()
	if moment == null:
		_choose.text = "Choose a moment…"
		_about.visible = false
		_cannot.visible = true
		_cannot.set_content("There are no moments yet. A moment is a starting point you can "
				+ "play from.", services.editor.icon(&"Info"))
		return
	_choose.text = "%s  ▾" % moment.title
	var scene: String = services.player.scene_of(moment.id)
	var parts: PackedStringArray = PackedStringArray()
	var place: String = ""
	if not scene.is_empty():
		place = SeCatalogPlaces.of(services.catalog).name_of(scene)
		parts.append("In %s" % place)
	var run: String = ""
	if not moment.run.is_empty():
		run = _run_title(moment.run)
		parts.append("starts with “%s”" % run)
	# Not said twice: the workshop's chapter is the place's own name.
	if not moment.chapter.is_empty() and moment.chapter != place and moment.chapter != run:
		parts.append(moment.chapter)
	_about.text = " · ".join(parts)
	_about.tooltip_text = moment.note
	_about.mouse_filter = Control.MOUSE_FILTER_PASS
	_about.visible = not parts.is_empty()
	var reason: String = services.player.why_not(moment.id)
	_cannot.visible = not reason.is_empty()
	if not reason.is_empty():
		var fix: Button = SeCommandButton.new(services.commands, CHOOSE, services.editor)
		if moment.scene.is_empty():
			fix = SeCommandButton.new(services.commands, SeDockView.LOCATION_COMMAND,
					services.editor)
		_cannot.set_content(reason, services.editor.icon(&"StatusWarning"), fix)
	var inside_reason: String = _window.why_not()
	_inside_note.text = inside_reason
	_inside_note.visible = not inside_reason.is_empty()


func _run_title(run: String) -> String:
	var talk: SeCatalogStory.Talk = SeCatalogStory.of(services.catalog) \
			.conversation(StringName(run.get_slice(".", 0)))
	var title: String = talk.title if talk != null else WorkspaceNames.words(run.get_slice(".", 0))
	if run.contains("."):
		title += " (%s)" % WorkspaceNames.words(run.get_slice(".", 1))
	return title


# What is playing, kept up to date in place: it changes several times a second.
func _show_now() -> void:
	var link: SeLink = services.link
	var starting: bool = not link.running and services.editor.is_playing()
	_broken.visible = link.running and link.broken
	_idle.visible = not link.running and not starting
	var wanted: Array[Dictionary] = []
	if starting:
		wanted.append(_row("Starting the game…", &"Time"))
	elif link.running and not link.broken:
		_describe(wanted)
	_set_facts(wanted)
	_set_ticking()


static func _row(text: String, icon: StringName, secondary: String = "",
		tone: SeFact.Tone = SeFact.Tone.PLAIN, progress: float = -1.0) -> Dictionary:
	return {"text": text, "icon": icon, "secondary": secondary, "tone": tone,
			"progress": progress}


func _describe(into: Array[Dictionary]) -> void:
	var link: SeLink = services.link
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	var moment: SeCatalogStory.Moment = story.moment(link.moment)
	var title: String = moment.title if moment != null else "The game is running"
	var since: float = (Time.get_ticks_msec() - link.moment_msec) / 1000.0
	into.append(_row(title, &"Play", "Started %s ago" % WorkspaceNowPlaying.clock(since),
			SeFact.Tone.GOOD))
	var now: Dictionary = link.now
	var conversation: StringName = StringName(str(now.get("conversation", "")))
	if conversation != &"":
		_describe_talk(into, now, conversation)
	var shot: String = str(now.get("shot", ""))
	if not shot.is_empty():
		into.append(_row("Shot · %s" % WorkspaceNames.words(shot.get_file()), &"Camera3D"))
	var clips: Array = now.get("clips", [])
	for clip: Dictionary in clips:
		into.append(_row("Move · %s" % WorkspaceNowPlaying.move_text(clip), &"Animation", "",
				SeFact.Tone.PLAIN, WorkspaceNowPlaying.move_progress(clip)))
	var music: Dictionary = now.get("music", {})
	if not music.is_empty():
		var passed: float = (Time.get_ticks_msec() - link.now_msec) / 1000.0
		into.append(_row("Music · %s" % WorkspaceNowPlaying.music_text(music, passed),
				&"AudioStreamPlayer"))
	var sounds: Array = now.get("sounds", [])
	if not sounds.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for sound: Variant in sounds:
			names.append(WorkspaceNames.words(str(sound)))
		into.append(_row("Sound · %s" % ", ".join(names), &"AudioStreamPlayer"))
	if now.get("waiting", false) == true:
		into.append(_row("Waiting for you: press E or Space in the game", &"StatusWarning", "",
				SeFact.Tone.NOTICE))
	if not WorkspaceNowPlaying.is_anything(now):
		into.append(_row("Nothing is playing: the game is yours.", &"Info"))


func _describe_talk(into: Array[Dictionary], now: Dictionary, conversation: StringName) -> void:
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	var talk: SeCatalogStory.Talk = story.conversation(conversation)
	var title: String = talk.title if talk != null else WorkspaceNames.words(String(conversation))
	var section: StringName = StringName(str(now.get("section", "")))
	var number: int = now.get("line", 0)
	var position: Dictionary = {}
	if talk != null:
		position = WorkspaceNowPlaying.position_in(_document(talk.path), section, number)
	var speaker: StringName = StringName(str(now.get("speaker", "")))
	var said_by: String = story.person_name(speaker) if speaker != &"" else ""
	var line: String = WorkspaceNowPlaying.line_text(position, said_by, str(now.get("text", "")))
	var where: String = title
	if section != &"" and section != &"start":
		where += " · %s" % WorkspaceNames.words(String(section))
	into.append(_row(line if not line.is_empty() else where, &"Script",
			where if not line.is_empty() else ""))


# The dialogue file at [param path], read again only when it changes.
func _document(path: String) -> DlgDocument:
	var modified: int = FileAccess.get_modified_time(path)
	if not _documents.has(path) or _document_times.get(path, 0) != modified:
		_documents[path] = DlgDocument.load_file(path)
		_document_times[path] = modified
	return _documents[path]


# Updates the rows in place; makes or hides rows as the list changes length.
func _set_facts(rows: Array[Dictionary]) -> void:
	while _facts.get_child_count() < rows.size():
		_facts.add_child(SeFact.new())
	for index: int in _facts.get_child_count():
		var fact: SeFact = _facts.get_child(index) as SeFact
		fact.visible = index < rows.size()
		if not fact.visible:
			continue
		var row: Dictionary = rows[index]
		var icon: StringName = row["icon"]
		var tone: SeFact.Tone = row["tone"]
		var progress: float = row["progress"]
		fact.set_content(str(row["text"]), services.editor.icon(icon), str(row["secondary"]),
				tone, progress)
	_facts.visible = not rows.is_empty()


func _show_picture() -> void:
	_picture_fact.visible = not _picture_path.is_empty()
	if not _picture_fact.visible:
		return
	if not _picture_error.is_empty():
		_picture_fact.set_content("The picture wasn't saved. %s" % _picture_error,
				services.editor.icon(&"StatusError"), "", SeFact.Tone.BAD)
		_picture_fact.set_action(null)
		return
	_picture_fact.set_content("Picture saved", services.editor.icon(&"Camera2D"),
			_picture_path.get_file())
	var show: Button = Button.new()
	show.text = "Show it"
	show.theme_type_variation = &"SeButton"
	show.tooltip_text = _picture_path
	show.pressed.connect(services.editor.show_in_file_manager.bind(_picture_path))
	_picture_fact.set_action(show)


func _show_problems() -> void:
	for child: Node in _problems.get_children():
		_problems.remove_child(child)
		child.queue_free()
	var listed: Array[Dictionary] = []
	var hidden: int = 0
	# Restarting the moment loads the scene again and says the same things.
	var said: Dictionary[String, bool] = {}
	for problem: Dictionary in services.link.problems:
		var line: String = "%s|%s" % [
				WorkspaceRunProblems.plain(problem), WorkspaceRunProblems.place(problem)]
		if said.has(line):
			continue
		said[line] = true
		var noise: bool = WorkspaceRunProblems.is_noise(problem)
		if noise:
			hidden += 1
		if not noise or _show_hidden:
			listed.append(problem)
	if listed.is_empty():
		var quiet: SeFact = SeFact.new()
		if services.link.started_msec == 0:
			quiet.set_content("Nothing has run yet.", services.editor.icon(&"Info"))
		else:
			quiet.set_content("No problems in this run", services.editor.icon(&"StatusSuccess"),
					"", SeFact.Tone.GOOD)
		_problems.add_child(quiet)
	for index: int in mini(listed.size(), PROBLEMS_SHOWN):
		_problems.add_child(_problem_row(listed[index]))
	if listed.size() > PROBLEMS_SHOWN:
		var more: SeFact = SeFact.new()
		more.set_content("And %d more: the Debugger panel has them all."
				% (listed.size() - PROBLEMS_SHOWN))
		_problems.add_child(more)
	if hidden > 0:
		var told: SeFact = SeFact.new()
		told.set_content("%d known message%s hidden" % [hidden, "" if hidden == 1 else "s"]
				if not _show_hidden else "%d known messages shown" % hidden)
		var toggle: SeCommandButton = SeCommandButton.new(services.commands, SHOW_HIDDEN,
				services.editor, false, "Hide" if _show_hidden else "Show")
		told.set_action(toggle)
		_problems.add_child(told)


func _problem_row(problem: Dictionary) -> SeFact:
	var fact: SeFact = SeFact.new()
	var warning: bool = WorkspaceRunProblems.is_warning(problem)
	# A known message, once asked for, says why it doesn't matter.
	var why: String = WorkspaceRunProblems.why_noise(problem)
	fact.set_content(WorkspaceRunProblems.plain(problem),
			services.editor.icon(&"StatusWarning" if warning else &"StatusError"),
			why if not why.is_empty() else WorkspaceRunProblems.place(problem),
			SeFact.Tone.PLAIN)
	fact.tooltip_text = str(problem.get("text", ""))
	fact.mouse_filter = Control.MOUSE_FILTER_PASS
	if WorkspaceRunProblems.opens_a_script(problem):
		var open: Button = Button.new()
		open.text = "Open"
		open.theme_type_variation = &"SeButton"
		open.tooltip_text = "Open the script at that line"
		var line: int = problem.get("line", 0)
		open.pressed.connect(services.editor.edit_script_at.bind(str(problem["file"]), line))
		fact.set_action(open)
	return fact


func _show_keys() -> void:
	for child: Node in _keys_box.get_children():
		_keys_box.remove_child(child)
		child.queue_free()
	if _keys.are_free():
		var said: String = "F7 restarts the moment and F8 replays this part, here and in the game."
		var back: Button = null
		if _keys.are_ours():
			said += " Godot's Pause and Stop are on Shift+F7 and Shift+F8 (for every project)."
			back = _wrapping(SeCommandButton.new(services.commands, KEYS_BACK, services.editor))
		_keys_box.add_child(SeNotice.new(said, services.editor.icon(&"StatusSuccess"), back))
		return
	_keys_box.add_child(SeNotice.new("Godot uses F7 to pause and F8 to stop, so pressing F8 "
			+ "closes the game. This moves Godot's two keys to Shift+F7 and Shift+F8, for every "
			+ "project, from the next game you start.", services.editor.icon(&"StatusWarning"),
			_wrapping(SeCommandButton.new(services.commands, MOVE_KEYS, services.editor))))


# A button is as wide as its words unless told to wrap them, and these are long
# enough to push the whole dock wider.
static func _wrapping(button: Button) -> Button:
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


# Restart and Replay are F7 and F8 only while Godot isn't using them.
func _update_keys() -> void:
	var free: bool = _keys.are_free()
	var restart: SeCommand = services.commands.find(RESTART)
	var replay: SeCommand = services.commands.find(REPLAY)
	restart.keys = KEY_F7 if free else RESTART_KEY
	replay.keys = KEY_F8 if free else REPLAY_KEY
	if _restart_button != null:
		_restart_button.tooltip_text = restart.hint()
		_replay_button.tooltip_text = replay.hint()


func _can_play() -> bool:
	var moment: SeCatalogStory.Moment = chosen()
	return moment != null and services.player.why_not(moment.id).is_empty() \
			and not services.save_first.is_asking()


func _is_game_listening() -> bool:
	return services.link.running and not services.link.broken


func _can_choose_window() -> bool:
	return _window.why_not().is_empty()


func _keys_are_taken() -> bool:
	return services.editor.has_shortcut(SeEngineKeys.STOP) and not _keys.are_free()


func _play() -> void:
	var moment: SeCatalogStory.Moment = chosen()
	if moment == null:
		return
	_picture_path = ""
	services.player.play(moment.id)
	_on_game_changed()


func _replay() -> void:
	services.player.replay()


func _restart() -> void:
	services.player.restart()


func _take_picture() -> void:
	var path: String = services.player.picture()
	if not path.is_empty():
		services.say("Taking a picture…")


func _toggle_inside() -> void:
	var inside: bool = not _window.is_inside()
	if _window.set_inside(inside):
		services.say("The next game opens %s."
				% ("inside Godot" if inside else "in its own window"))
	else:
		services.say("Couldn't change it. Open the Game tab and tick or untick "
				+ "'Embed Game on Next Play' in its menu.", true)
	# The tick box shows what Godot says, however it was asked.
	services.commands.refresh()


func _move_keys() -> void:
	_keys.move()
	_after_keys_changed("F7 now restarts the moment and F8 replays this part, from the next "
			+ "game you start.")


func _put_keys_back() -> void:
	_keys.restore()
	_after_keys_changed("Godot's Pause is back on F7 and Stop on F8.")


func _after_keys_changed(said: String) -> void:
	_update_keys()
	services.commands.refresh()
	if is_built():
		_show_keys()
	services.say(said)


func _toggle_hidden() -> void:
	_show_hidden = not _show_hidden
	if is_built():
		_show_problems()


func _open_picker() -> void:
	if not is_built():
		services.show_area(&"play")
	if _picker == null:
		return
	var items: Array[SePickerItem] = []
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	var chapters: PackedStringArray = story.chapters()
	chapters.append("")
	for chapter: String in chapters:
		for moment: SeCatalogStory.Moment in story.moments():
			if moment.chapter == chapter:
				items.append(SePickerItem.new(String(moment.id), _under_heading(moment),
						chapter if not chapter.is_empty() else "Other", String(moment.id)))
	_picker.set_items(items)
	if _choose.is_visible_in_tree():
		_picker.open_under(_choose)


# "Home: the opening" under the heading HOME is just "The opening": at half
# screen the chooser has no room to say it twice.
static func _under_heading(moment: SeCatalogStory.Moment) -> String:
	var rest: String = moment.title.trim_prefix(moment.chapter + ": ")
	if moment.chapter.is_empty() or rest == moment.title or rest.is_empty():
		return moment.title
	return rest[0].to_upper() + rest.substr(1)


func _on_picked(id: String) -> void:
	services.workspace.set_moment(StringName(id))
	_show_chosen()
	services.commands.refresh()


func _on_game_changed() -> void:
	services.commands.refresh()
	if is_built() and is_visible_in_tree():
		_show_now()
		_show_problems()


func _on_now_changed() -> void:
	if is_built() and is_visible_in_tree():
		_show_now()
	else:
		mark_stale()


func _on_problems_changed() -> void:
	# A message the dock caused (nothing to replay, no such moment) is feedback
	# to a button just pressed, so it is said at once too.
	if not services.link.problems.is_empty():
		var latest: Dictionary = services.link.problems[-1]
		if str(latest.get("kind", "")) == "workspace":
			services.say(str(latest.get("text", "")), true)
	if is_built() and is_visible_in_tree():
		_show_problems()
	else:
		mark_stale()


func _on_picture_taken(path: String, error: String) -> void:
	_picture_path = path
	_picture_error = error
	if error.is_empty():
		services.say("Picture saved in your Pictures, in the “%s” folder."
				% path.get_base_dir().get_file())
	else:
		services.say("The picture wasn't saved. %s" % error, true)
	if is_built() and is_visible_in_tree():
		_show_picture()
	else:
		mark_stale()


func _on_tick() -> void:
	if services.link.running and is_visible_in_tree():
		_show_now()


# The clocks only move while a game runs and the area is on screen.
func _set_ticking() -> void:
	if _timer == null:
		return
	var wanted: bool = is_visible_in_tree() and services.player.is_running()
	if wanted and _timer.is_stopped() and _timer.is_inside_tree():
		_timer.start()
	elif not wanted and not _timer.is_stopped():
		_timer.stop()
